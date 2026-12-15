"""Fenix GastroCore | DA-1 | Segunda via: compara o indicadores_silver.py com as views do analytics.

Somente leitura (SELECT). Conexao igual ao silver.py: POSTGRES_HOST/PORT/DB/USER/PASSWORD
ou os valores padrao do projeto. Saida: uma linha por indicador e codigo 0 se todas as
diferencas forem menores que a tolerancia; 1 caso contrario.

Uso:
    python conferir_python_sql.py --python <pasta de saida do indicadores_silver.py>
"""
import argparse
import os
import sys
from pathlib import Path

import pandas as pd
import psycopg

TOL = 1e-6
# indicador: (csv do Python, view SQL, coluna-chave, colunas numericas comparadas)
PARES = {
    "IND-01": ("ind01_sobra_limpa_g_pax", "vw_ind01_sobra_limpa", "id_filial",
               ["turnos", "pax", "peso_kg", "custo_reais", "g_por_pax", "reais_por_1000_pax"]),
    "IND-02": ("ind02_resto_ingesta_g_pax", "vw_ind02_resto_ingesta", "id_filial",
               ["turnos", "turnos_acima_35g", "pax", "peso_kg", "g_por_pax"]),
    "IND-03": ("ind03_custo_desperdicio_tipo", "vw_ind03_custo_desperdicio", "tipo_descarte",
               ["registros", "peso_kg", "custo_reais", "participacao_custo_pct"]),
    "IND-04": ("ind04_abc_desvio_cmv", "vw_ind04_abc_desvio_cmv", "nome_insumo",
               ["desvio_cmv_reais", "acumulado_pct"]),
    "IND-05": ("ind05_iafc", "vw_ind05_iafc", "categoria_insumo",
               ["qtd_prevista_kg", "custo_rendimento_reais", "desvio_cmv_reais", "iafc_ponderado_pct"]),
    "IND-06": ("ind06_perda_proteina_excedente", "vw_ind06_perda_proteina", "unidade_codigo",
               ["registros", "registros_acima", "peso_bruto_kg", "perda_total_kg",
                "perda_permitida_kg", "excedente_kg", "excedente_sobre_perda_pct"]),
}


def conectar():
    return psycopg.connect(
        host=os.getenv("POSTGRES_HOST", "localhost"), port=os.getenv("POSTGRES_PORT", "5432"),
        dbname=os.getenv("POSTGRES_DB", "gastrocore"), user=os.getenv("POSTGRES_USER", "gastrocore"),
        password=os.getenv("POSTGRES_PASSWORD", "gastrocore_local_only"))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--python", required=True)
    pasta = Path(ap.parse_args().python)
    falhas = 0
    with conectar() as conn:
        for ind, (arq, view, chave, cols) in PARES.items():
            py = pd.read_csv(pasta / f"{arq}.csv", dtype={chave: str})
            with conn.cursor() as cur:
                cur.execute(f"SELECT * FROM analytics.{view}")
                sq = pd.DataFrame(cur.fetchall(), columns=[d.name for d in cur.description])
            sq[chave] = sq[chave].fillna("GLOBAL").astype(str)
            if ind == "IND-04":  # a classe tambem precisa bater
                cols_cls = py.set_index(chave)["classe"].sort_index().equals(
                    sq.set_index(chave)["classe"].sort_index())
            else:
                cols_cls = True
            m = py.merge(sq, on=chave, suffixes=("_py", "_sql"), how="outer", indicator=True)
            linhas_ok = (m["_merge"] == "both").all() and len(py) == len(sq)
            dif = max(float((m[f"{c}_py"].astype(float) - m[f"{c}_sql"].astype(float)).abs().max())
                      for c in cols)
            ok = linhas_ok and cols_cls and dif < TOL
            falhas += not ok
            print(f"{ind}: linhas py={len(py)} sql={len(sq)} | maior diferenca={dif:.2e} | "
                  f"{'OK' if ok else 'DIVERGENTE'}")
    print("RESULTADO:", "APROVADO" if falhas == 0 else f"{falhas} indicador(es) divergente(s)")
    sys.exit(1 if falhas else 0)


if __name__ == "__main__":
    main()
