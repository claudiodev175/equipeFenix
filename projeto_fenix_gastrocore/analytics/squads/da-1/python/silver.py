#!/usr/bin/env python
"""Fenix GastroCore - Sprint 2 | Adaptador seguro PostgreSQL -> Silver.

Uso:
    python silver.py                 # valida, sem gravar (DRY-RUN)
    python silver.py --apply         # grava as cinco tabelas em transacao unica
"""
from __future__ import annotations

import argparse
import csv
import math
import os
import sys
import tempfile
from collections import Counter
from datetime import date
from decimal import Decimal, InvalidOperation
from pathlib import Path
import importlib.util

import pandas as pd
import psycopg
from psycopg import sql
from psycopg.rows import dict_row

ROOT = Path(__file__).resolve().parents[4]
PIPELINE_FILE = ROOT / "pipeline" / "silver_pipeline.py"
MANIFEST = ROOT / "data" / "quality_reports" / "manifesto_integridade_bronze.csv"

TABLES = {
    "gastrocore_consumo_cmv.csv": ("consumo_cmv", "gastrocore_consumo_cmv_silver", 20),
    "gastrocore_desperdicio_rdc216.csv": ("desperdicio_rdc216", "gastrocore_desperdicio_rdc216_silver", 30),
    "gastrocore_filiais_pe.csv": ("filiais_pe", "gastrocore_filiais_pe_silver", 5),
    "gastrocore_processamento_proteinas.csv": ("processamento_proteinas", "gastrocore_processamento_proteinas_silver", 18),
    "gastrocore_requisicoes_compras.csv": ("requisicoes_compras", "gastrocore_requisicoes_compras_silver", 18),
}
EXPECTED_TOTAL = 91
NULL_TOKENS = {"", "null", "none", "nan", "n/a", "na", "nat"}


def load_env():
    env_file = ROOT / ".env"
    if env_file.is_file():
        for line in env_file.read_text(encoding="utf-8").splitlines():
            line = line.strip()
            if not line or line.startswith("#") or "=" not in line:
                continue
            key, value = line.split("=", 1)
            os.environ.setdefault(key.strip(), value.strip().strip('"').strip("'"))


def get_connection():
    load_env()
    return psycopg.connect(
        host=os.getenv("POSTGRES_HOST", "localhost"),
        port=os.getenv("POSTGRES_PORT", "5432"),
        dbname=os.getenv("POSTGRES_DB", "gastrocore"),
        user=os.getenv("POSTGRES_USER", "gastrocore"),
        password=os.getenv("POSTGRES_PASSWORD", "gastrocore_local_only"),
        row_factory=dict_row,
    )


def load_pipeline():
    if not PIPELINE_FILE.is_file():
        raise FileNotFoundError(f"Pipeline original nao encontrado: {PIPELINE_FILE}")
    spec = importlib.util.spec_from_file_location("silver_pipeline", PIPELINE_FILE)
    if spec is None or spec.loader is None:
        raise RuntimeError("Nao foi possivel carregar silver_pipeline.py.")
    module = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = module
    spec.loader.exec_module(module)
    return module


def canonical(value):
    """Normaliza somente NULL/blank para comparacao entre CSV e coluna TEXT."""
    if value is None or pd.isna(value):
        return ""
    return str(value)


def row_counter(rows, columns):
    return Counter(tuple(canonical(row.get(col)) for col in columns) for row in rows)


def read_csv_source(path):
    frame = pd.read_csv(path, dtype="string", keep_default_na=False, encoding="utf-8-sig")
    return frame, list(frame.columns)


def read_bronze(conn, table):
    query = sql.SQL("SELECT * FROM {}.{}").format(
        sql.Identifier("bronze"), sql.Identifier(table)
    )
    with conn.cursor() as cur:
        cur.execute(query)
        rows = cur.fetchall()
        columns = [item.name for item in cur.description]
    data_columns = [c for c in columns if c not in ("_loaded_at", "_source_file")]
    if not rows:
        raise RuntimeError(f"bronze.{table} esta vazia.")
    return [{c: row[c] for c in data_columns} for row in rows], data_columns


def compare_source_to_bronze(source_path, db_rows, db_columns, table):
    source_df, source_columns = read_csv_source(source_path)
    if source_columns != db_columns:
        raise RuntimeError(
            f"Cabecalhos/ordem divergentes em {table}.\n"
            f"CSV: {source_columns}\nBronze: {db_columns}"
        )
    source_rows = source_df.to_dict(orient="records")
    if row_counter(source_rows, source_columns) != row_counter(db_rows, db_columns):
        raise RuntimeError(
            f"Conteudo CSV x Bronze divergente em {table}; carga cancelada."
        )
    return len(source_rows)


def write_bronze_temp_csv(path, rows, columns):
    # Ordenacao deterministica para a reproducibilidade da transformacao.
    ordered = sorted(
        rows,
        key=lambda row: tuple(canonical(row.get(col)) for col in columns)
    )
    with path.open("w", newline="", encoding="utf-8-sig") as handle:
        writer = csv.DictWriter(handle, fieldnames=columns, extrasaction="raise")
        writer.writeheader()
        for row in ordered:
            writer.writerow({c: canonical(row.get(c)) for c in columns})


def postgres_type(column, config):
    if column in config["date"]:
        return "DATE"
    if column in config["integer"] or column in (
        "indicador_temperatura_zero", "indicador_temperatura_abaixo_60"
    ):
        return "BIGINT"
    if column in config["numeric"] or column == "diferenca_limite_perda_pp":
        return "DOUBLE PRECISION"
    return "TEXT"


def expected_type(pg_type):
    normalized = pg_type.lower()
    if normalized == "date":
        return "date"
    if normalized in ("bigint", "int8"):
        return "bigint"
    if normalized in ("double precision", "float8"):
        return "double precision"
    if normalized == "text":
        return "text"
    return normalized


def inspect_existing_table(conn, table):
    with conn.cursor() as cur:
        cur.execute(
            """
            SELECT column_name, data_type, ordinal_position
            FROM information_schema.columns
            WHERE table_schema = 'silver' AND table_name = %s
            ORDER BY ordinal_position
            """,
            (table,),
        )
        return [(r["column_name"], r["data_type"]) for r in cur.fetchall()]


def validate_existing_table(conn, table, columns, config):
    existing = inspect_existing_table(conn, table)
    if not existing:
        return False
    expected = [(c, expected_type(postgres_type(c, config))) for c in columns]
    actual = [(c, expected_type(t)) for c, t in existing]
    if actual != expected:
        raise RuntimeError(
            f"Estrutura incompativel em silver.{table}.\n"
            f"Esperado: {expected}\nEncontrado: {actual}\n"
            "Nenhuma tabela foi truncada ou alterada."
        )
    return True


def convert_value(value, pg_type, column):
    if value is None or pd.isna(value):
        return None
    text = str(value).strip()
    if text.casefold() in NULL_TOKENS:
        return None
    kind = expected_type(pg_type)
    if kind == "text":
        return text
    if kind == "date":
        try:
            return date.fromisoformat(text)
        except ValueError as exc:
            raise ValueError(f"Data invalida em {column}: {text}") from exc
    if kind == "bigint":
        try:
            number = Decimal(text)
        except InvalidOperation as exc:
            raise ValueError(f"Inteiro invalido em {column}: {text}") from exc
        if not number.is_finite() or number != number.to_integral_value():
            raise ValueError(f"Inteiro invalido em {column}: {text}")
        return int(number)
    if kind == "double precision":
        try:
            number = Decimal(text)
            result = float(number)
        except (InvalidOperation, OverflowError, ValueError) as exc:
            raise ValueError(f"Numero invalido em {column}: {text}") from exc
        if not number.is_finite() or not math.isfinite(result):
            raise ValueError(f"Numero nao finito/fora de faixa em {column}: {text}")
        return result
    raise ValueError(f"Tipo PostgreSQL nao suportado: {pg_type} ({column})")


def prepare_dataset(pipeline, filename, silver_table, bronze_rows, temp_dir):
    bronze_table, _, expected_count = TABLES[filename]
    source_path = ROOT / filename
    if not source_path.is_file():
        raise FileNotFoundError(f"CSV original nao encontrado: {source_path}")
    if len(bronze_rows) != expected_count:
        raise RuntimeError(
            f"Contagem inesperada em bronze.{bronze_table}: "
            f"{len(bronze_rows)}; esperado {expected_count}."
        )
    _, columns = read_csv_source(source_path)
    temp_csv = temp_dir / filename
    write_bronze_temp_csv(temp_csv, bronze_rows, columns)
    output_dir = temp_dir / "silver"
    result = pipeline.audit_and_transform(temp_csv, output_dir)
    silver_csv = output_dir / f"{Path(filename).stem}_silver.csv"
    if not silver_csv.is_file():
        raise RuntimeError(f"Arquivo Silver temporario nao gerado: {silver_csv}")
    frame = pd.read_csv(silver_csv, dtype="string", keep_default_na=False, encoding="utf-8-sig")
    if len(frame) != expected_count:
        raise RuntimeError(
            f"Quantidade preparada diferente da origem em {silver_table}: "
            f"{len(frame)} x {expected_count}. Carga bloqueada."
        )
    config = pipeline.FILES[filename]
    columns_out = list(frame.columns)
    required = set(config["date"] + config["integer"] + config["numeric"])
    missing = sorted(required - set(columns_out))
    if missing:
        raise RuntimeError(f"Colunas esperadas ausentes em {silver_table}: {missing}")
    converted = []
    for row in frame.itertuples(index=False, name=None):
        converted.append(tuple(
            convert_value(value, postgres_type(col, config), col)
            for col, value in zip(columns_out, row)
        ))
    return {
        "table": silver_table,
        "columns": columns_out,
        "types": [postgres_type(c, config) for c in columns_out],
        "rows": converted,
        "bronze_count": len(bronze_rows),
        "silver_count": len(converted),
        "result": result,
        "config": config,
    }


def main():
    parser = argparse.ArgumentParser(description="Adaptador PostgreSQL da camada Silver.")
    parser.add_argument(
        "--apply", action="store_true",
        help="Efetiva a carga. Sem esta opcao, executa somente DRY-RUN."
    )
    args = parser.parse_args()
    mode = "APPLY" if args.apply else "DRY-RUN"
    print(f"\nFENIX GASTROCORE - SILVER POSTGRESQL | {mode}")
    print("=" * 64)

    pipeline = load_pipeline()
    integrity = pipeline.validate_bronze_manifest(ROOT, MANIFEST)
    if integrity.get("arquivos_integros") != 5:
        raise RuntimeError("Integridade SHA-256 nao confirmou 5/5 arquivos.")
    print(f"[OK] Integridade SHA-256: {integrity['arquivos_integros']}/5")

    with tempfile.TemporaryDirectory(prefix="fenix_silver_") as temp:
        temp_dir = Path(temp)
        prepared = []
        total_bronze = 0
        total_silver = 0

        with get_connection() as conn:
            if not args.apply:
                # A conexao fica explicitamente em transacao somente leitura.
                with conn.transaction():
                    conn.execute("SET TRANSACTION READ ONLY")
                    for filename, (bronze_table, silver_table, expected_count) in TABLES.items():
                        db_rows, db_columns = read_bronze(conn, bronze_table)
                        compared = compare_source_to_bronze(
                            ROOT / filename, db_rows, db_columns, bronze_table
                        )
                        if compared != expected_count:
                            raise RuntimeError(
                                f"Contagem CSV inesperada em {filename}: {compared}; "
                                f"esperado {expected_count}."
                            )
                        print(f"[OK] CSV x Bronze {bronze_table}: {compared} registros")
                        item = prepare_dataset(
                            pipeline, filename, silver_table, db_rows, temp_dir
                        )
                        exists = validate_existing_table(
                            conn, silver_table, item["columns"], item["config"]
                        )
                        item["exists"] = exists
                        prepared.append(item)
                        total_bronze += item["bronze_count"]
                        total_silver += item["silver_count"]
                        print(
                            f"[OK] {silver_table}: Bronze {item['bronze_count']} | "
                            f"Silver preparado {item['silver_count']} | "
                            f"Tabela existente compativel: {'SIM' if exists else 'NAO - sera criada no APPLY'}"
                        )
            else:
                # Revalida tudo dentro de uma transacao unica antes de qualquer TRUNCATE.
                with conn.transaction():
                    for filename, (bronze_table, silver_table, expected_count) in TABLES.items():
                        db_rows, db_columns = read_bronze(conn, bronze_table)
                        compared = compare_source_to_bronze(
                            ROOT / filename, db_rows, db_columns, bronze_table
                        )
                        if compared != expected_count:
                            raise RuntimeError(
                                f"Contagem CSV inesperada em {filename}: {compared}; "
                                f"esperado {expected_count}."
                            )
                        item = prepare_dataset(
                            pipeline, filename, silver_table, db_rows, temp_dir
                        )
                        item["exists"] = validate_existing_table(
                            conn, silver_table, item["columns"], item["config"]
                        )
                        prepared.append(item)
                        total_bronze += item["bronze_count"]
                        total_silver += item["silver_count"]

                    if total_bronze != EXPECTED_TOTAL or total_silver != EXPECTED_TOTAL:
                        raise RuntimeError(
                            f"Total inesperado: Bronze {total_bronze}, Silver {total_silver}."
                        )

                    with conn.cursor() as cur:
                        for item in prepared:
                            table = item["table"]
                            cols = item["columns"]
                            defs = [
                                sql.SQL("{} {}").format(sql.Identifier(c), sql.SQL(t))
                                for c, t in zip(cols, item["types"])
                            ]
                            cur.execute(
                                sql.SQL("CREATE TABLE IF NOT EXISTS silver.{} ({})").format(
                                    sql.Identifier(table), sql.SQL(", ").join(defs)
                                )
                            )
                            # Revalidar apos CREATE IF NOT EXISTS, antes de truncar.
                            validate_existing_table(conn, table, cols, item["config"])
                            cur.execute(
                                sql.SQL("TRUNCATE TABLE silver.{}").format(
                                    sql.Identifier(table)
                                )
                            )
                            if item["rows"]:
                                insert = sql.SQL("INSERT INTO silver.{} ({}) VALUES ({})").format(
                                    sql.Identifier(table),
                                    sql.SQL(", ").join(map(sql.Identifier, cols)),
                                    sql.SQL(", ").join(sql.Placeholder() for _ in cols),
                                )
                                cur.executemany(insert, item["rows"])
                            cur.execute(
                                sql.SQL("SELECT COUNT(*) AS n FROM silver.{}").format(
                                    sql.Identifier(table)
                                )
                            )
                            inserted = cur.fetchone()["n"]
                            if inserted != item["silver_count"]:
                                raise RuntimeError(
                                    f"Contagem pos-carga divergente em {table}: "
                                    f"{inserted} x {item['silver_count']}."
                                )
                            print(
                                f"[OK] silver.{table}: {inserted} registros conferidos"
                            )

        if total_bronze != EXPECTED_TOTAL or total_silver != EXPECTED_TOTAL:
            raise RuntimeError(
                f"Total esperado {EXPECTED_TOTAL}; Bronze={total_bronze}; Silver={total_silver}."
            )

        print("\n" + "=" * 64)
        print(f"Integridade SHA-256: {integrity['arquivos_integros']}/5")
        print("Correspondencia CSV x Bronze PostgreSQL: 5/5")
        print(f"Registros Bronze: {total_bronze}")
        print(f"Registros preparados Silver: {total_silver}")
        print(f"Datasets processados: {len(prepared)}/5")
        print("Compatibilidade estrutural: APROVADA")
        if args.apply:
            print("Alteracoes no banco: CARGA EFETIVADA (transacao confirmada)")
        else:
            print("Alteracoes no banco: NENHUMA (DRY-RUN)")
            print("\nVALIDACAO APROVADA. A carga ainda NAO foi executada.")


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"\nERRO - PROCESSAMENTO INTERROMPIDO: {exc}", file=sys.stderr)
        raise SystemExit(1)
