#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
GastroCore - Data Quality Gate (Sprint 1 - Diagnóstico & Data Quality)

Valida os CSVs gastrocore_*_silver.csv e gera relatório de inconsistências.

REGRAS OBRIGATÓRIAS DO SPRINT
  PB>=PL        peso bruto >= peso pós-descongelamento >= peso limpo
  FC>=1         fator de correção >= 1
  VENCIDO       insumos/lotes com validade < hoje
  RUPTURA       current_stock <= min_stock   (proxy quando não há min_stock)
  CHAVE_ORFA    chaves estrangeiras sem registro pai  (meta: ZERO)

REGRAS ADICIONAIS (qualidade geral + foco no PAX)
  estrutura, nulos, duplicados, tipos, faixas, datas futuras, domínios,
  padronização, colunas calculadas recomputadas (CMV, perda, FC, balanço de
  massa, valor total), coerência de status, PAX (inválido, > capacidade,
  inconsistente, risco de dupla contagem) e cobertura entre tabelas.

USO
  python data_quality_gate.py --data-dir aponti/data
  python data_quality_gate.py --data-dir aponti/data --schema-sql schema.sql --strict

SAÍDAS (--out, padrão ./dq_report)
  inconsistencias.csv | relatorio.md | dicionario_dados.csv

CÓDIGO DE SAÍDA: 0 = gate aprovado | 1 = reprovado (ERROR/CONFIG; com --strict, WARNING também)
"""
import argparse
import re
import sys
import unicodedata
from datetime import date
from pathlib import Path

import numpy as np
import pandas as pd

TOL = 0.011  # tolerância para colunas calculadas arredondadas em 2 casas

# severidade, descrição, regra obrigatória do sprint?
RULES = {
    "PB>=PL": ("ERROR", "Peso bruto >= peso pós-descongelamento >= peso limpo", True),
    "FC>=1": ("ERROR", "Fator de correção >= 1", True),
    "VENCIDO": ("WARNING", "Insumo/lote com validade anterior a hoje", True),
    "RUPTURA": ("WARNING", "Ruptura de estoque (current_stock <= min_stock ou proxy)", True),
    "CHAVE_ORFA": ("ERROR", "Chave estrangeira sem registro pai", True),
    "ESTRUTURA": ("ERROR", "Colunas esperadas presentes / arquivo não vazio", False),
    "SEM_PK": ("WARNING", "Tabela sem coluna identificadora (PK)", False),
    "NULO_OBRIGATORIO": ("ERROR", "Valor nulo em coluna obrigatória", False),
    "DUPLICADO": ("ERROR", "Chave primária ou chave natural duplicada", False),
    "TIPO_INVALIDO": ("ERROR", "Valor não numérico/data onde se espera número/data", False),
    "FORA_FAIXA": ("ERROR", "Valor fora da faixa plausível (negativo, zero indevido, % > 100...)", False),
    "DATA_FUTURA": ("ERROR", "Data posterior a hoje", False),
    "DOMINIO_INVALIDO": ("ERROR", "Valor fora do domínio de categorias esperado", False),
    "PADRONIZACAO": ("WARNING", "Grafias diferentes para o mesmo valor (turno, unidade de medida)", False),
    "FORMATO_INVALIDO": ("WARNING", "Formato de código/identificador fora do padrão", False),
    "CALCULO_INCONSISTENTE": ("ERROR", "Coluna derivada diverge do valor recalculado", False),
    "BALANCO_MASSA": ("ERROR", "Balanço de massa (bruto, perdas, limpo) não fecha", False),
    "STATUS_INCONSISTENTE": ("ERROR", "Status/flag diverge das colunas numéricas que o geram", False),
    "ABC_INCONSISTENTE": ("WARNING", "Classe ABC sobreposta (faixas de CMV orçado não monotônicas)", False),
    "DENORMALIZACAO_DIVERGENTE": ("ERROR", "Nome denormalizado difere da tabela de origem", False),
    "SENTINELA_ZERO": ("WARNING", "Zero usado como 'não medido' / custo não valorado", False),
    "PAX_INVALIDO": ("ERROR", "PAX nulo, <= 0 ou não inteiro", False),
    "PAX_INCONSISTENTE": ("ERROR", "PAX diferente entre linhas do mesmo (data, filial, turno)", False),
    "PAX_ACIMA_CAPACIDADE": ("ERROR", "PAX do dia acima da capacidade da filial", False),
    "PAX_DUPLA_CONTAGEM": ("INFO", "PAX repetido por linha: somar a coluna superconta", False),
    "COBERTURA_PAX": ("INFO", "Consumo (data, filial) sem PAX correspondente em desperdício", False),
    "JANELA_TEMPORAL": ("INFO", "Período coberto por tabela e sobreposição entre tabelas", False),
    "DESVIO_CMV_ALTO": ("INFO", "Desvio de CMV acima do limite de alerta", False),
}

# ====================================================================
# ESPECIFICAÇÃO DAS TABELAS  (nome = arquivo sem 'gastrocore_' e sem '_silver')
# ====================================================================
SPEC = {
    "filiais_pe": dict(
        cols="id_filial codigo_unidade nome_unidade regiao cidade uf tipo_operacao capacidade_refeicoes_dia "
             "meta_cmv_percentual responsavel_tecnica status_operacional".split(),
        pk=["id_filial"], nat=[["codigo_unidade"]],
        num=["id_filial", "capacidade_refeicoes_dia", "meta_cmv_percentual"],
        pos=["capacidade_refeicoes_dia"], ranges={"meta_cmv_percentual": (0, 100)},
        dates=[], domains={"uf": ["PE"]}),
    "consumo_cmv": dict(
        cols="id_consumo data_competencia id_filial nome_filial categoria_insumo nome_insumo qtd_prevista_kg "
             "qtd_real_kg custo_unitario_kg cmv_orcado_reais cmv_realizado_reais desvio_cmv_reais "
             "desvio_cmv_percentual classificacao_abc fator_correcao_teorico fator_correcao_real "
             "motivo_desvio".split(),
        pk=["id_consumo"], nat=[["data_competencia", "id_filial", "nome_insumo"]],
        num="id_consumo id_filial qtd_prevista_kg qtd_real_kg custo_unitario_kg cmv_orcado_reais "
            "cmv_realizado_reais desvio_cmv_reais desvio_cmv_percentual fator_correcao_teorico "
            "fator_correcao_real".split(),
        pos="qtd_prevista_kg qtd_real_kg custo_unitario_kg cmv_orcado_reais cmv_realizado_reais".split(),
        dates=["data_competencia"], domains={"classificacao_abc": ["Curva A", "Curva B", "Curva C"]}),
    "desperdicio_rdc216": dict(
        cols="id_registro data_registro id_filial nome_filial turno tipo_descarte peso_kg custo_estimado_reais "
             "refeicoes_produzidas_pax resto_ingesta_por_pax_gramas temp_afericao_celsius status_sanitario "
             "motivo_declarado indicador_temperatura_zero indicador_temperatura_abaixo_60 "
             "status_validacao_temperatura".split(),
        pk=["id_registro"], nat=[["data_registro", "id_filial", "turno", "tipo_descarte"]],
        num="id_registro id_filial peso_kg custo_estimado_reais refeicoes_produzidas_pax "
            "resto_ingesta_por_pax_gramas temp_afericao_celsius indicador_temperatura_zero "
            "indicador_temperatura_abaixo_60".split(),
        pos=["peso_kg", "refeicoes_produzidas_pax"],
        nonneg=["custo_estimado_reais", "resto_ingesta_por_pax_gramas"],
        ranges={"temp_afericao_celsius": (0, 120)},
        dates=["data_registro"], turno="turno",
        domains={
            "tipo_descarte": ["Sobra Limpa (Nao Distribuida)", "Resto Ingesta (Descarte Prato)",
                              "Perda em Pre-Preparo (Aparas)"],
            "status_sanitario": ["Conforme RDC 216", "Descarte Obrigatorio", "Apara Organica",
                                 "Risco Termico (<60C)"],
            "status_validacao_temperatura": ["SEM_ALERTA_NA_REGRA_APLICADA", "ZERO_PENDENTE_INTERPRETACAO",
                                             "NAO_APLICAVEL", "ABAIXO_60C_REVISAR"],
            "indicador_temperatura_zero": ["0", "1"], "indicador_temperatura_abaixo_60": ["0", "1"]}),
    "processamento_proteinas": dict(
        cols="data_processamento unidade_codigo turno tipo_proteina nome_proteina peso_bruto_kg "
             "peso_pos_descong_kg apara_kg rejeito_kg peso_limpo_kg perda_total_kg perda_pct "
             "fator_correcao_real limite_perda_pct status_perda comparacao_limite_perda "
             "diferenca_limite_perda_pp".split(),
        pk=None, nat=[["data_processamento", "unidade_codigo", "turno", "nome_proteina"]],
        num="peso_bruto_kg peso_pos_descong_kg apara_kg rejeito_kg peso_limpo_kg perda_total_kg perda_pct "
            "fator_correcao_real limite_perda_pct diferenca_limite_perda_pp".split(),
        pos=["peso_bruto_kg", "peso_limpo_kg"],
        nonneg=["peso_pos_descong_kg", "apara_kg", "rejeito_kg", "perda_total_kg"],
        ranges={"perda_pct": (0, 100), "limite_perda_pct": (0, 100)},
        dates=["data_processamento"], turno="turno",
        domains={
            "tipo_proteina": ["AVES", "BOVINA", "SUINA", "PESCADOS", "EMBUTIDOS", "MIUDOS"],
            "status_perda": ["DENTRO_DA_META", "ACIMA_DO_LIMITE", "CRITICO_DESCONGELAMENTO"],
            "comparacao_limite_perda": ["ABAIXO_DO_LIMITE", "NO_LIMITE", "ACIMA_DO_LIMITE"]}),
    "requisicoes_compras": dict(
        cols="tipo_movimento data_solicitacao unidade_codigo turno categoria_item nome_item unidade_medida "
             "saldo_estoque qtd_solicitada qtd_entregue qtd_pendente valor_unit_estimado "
             "valor_total_estimado".split(),
        pk=None, nat=[["tipo_movimento", "data_solicitacao", "unidade_codigo", "turno", "nome_item"]],
        num="saldo_estoque qtd_solicitada qtd_entregue qtd_pendente valor_unit_estimado "
            "valor_total_estimado".split(),
        pos=["qtd_solicitada", "valor_unit_estimado"],
        nonneg=["saldo_estoque", "qtd_entregue", "qtd_pendente", "valor_total_estimado"],
        dates=["data_solicitacao"], turno="turno",
        domains={"tipo_movimento": ["requisicao_estoque", "transferencia_unidade", "solicitacao_compra"]}),
}

TURNOS_VALIDOS = {"almoco", "jantar", "ceia", "geral"}          # minúsculo, sem acento
SINONIMOS_UNIDADE = {"UNI": "UN", "UND": "UN", "UNID": "UN"}      # variantes de 'unidade'

# Chaves estrangeiras (filha, coluna filha, pai, coluna pai). Se houver schema.sql, as FKs dele são somadas.
FKS = [
    ("consumo_cmv", "id_filial", "filiais_pe", "id_filial"),
    ("desperdicio_rdc216", "id_filial", "filiais_pe", "id_filial"),
    ("processamento_proteinas", "unidade_codigo", "filiais_pe", "codigo_unidade"),
    ("requisicoes_compras", "unidade_codigo", "filiais_pe", "codigo_unidade"),
]
# PB>=PL: (tabela, PB, peso pós-descongelamento ou None, PL)
PB_PL = [("processamento_proteinas", "peso_bruto_kg", "peso_pos_descong_kg", "peso_limpo_kg")]
FC_COLS = [("processamento_proteinas", "fator_correcao_real"),
           ("consumo_cmv", "fator_correcao_teorico"), ("consumo_cmv", "fator_correcao_real")]
DESVIO_CMV_LIMITE_PCT = 10.0

ISSUES, APPLIED, NA_REASON, COL_RULES = [], {}, {}, {}


# ====================================================================
# utilidades
# ====================================================================
def issue(rule, table, col, line, value, detail, sev=None):
    ISSUES.append({"regra": rule, "severidade": sev or RULES[rule][0], "tabela": table, "coluna": col,
                   "linha_csv": line, "valor": value, "detalhe": detail})


def ran(rule, table, cols=()):
    APPLIED.setdefault(rule, set()).add(table)
    for c in ([cols] if isinstance(cols, str) else cols):
        COL_RULES.setdefault((table, c), set()).add(rule)


def N(df, col):
    """Série numérica (aceita vírgula decimal); inválidos viram NaN."""
    s = df[col].astype("string").str.replace(",", ".", regex=False)
    return pd.to_numeric(s, errors="coerce").astype("float64")


def flag(rule, table, df, mask, col, detail, sev=None):
    mask = pd.Series(np.asarray(mask), index=df.index).fillna(False).astype(bool)
    for i in df.index[mask]:
        issue(rule, table, col, int(i) + 2, df.at[i, col], detail(i) if callable(detail) else detail, sev)


def norm(s):
    return unicodedata.normalize("NFKD", str(s)).encode("ascii", "ignore").decode().lower().strip()


def load_tables(data_dir):
    tables = {}
    for p in sorted(Path(data_dir).glob("*.csv")):
        name = re.sub(r"_(silver|bronze|gold)$", "", p.stem.removeprefix("gastrocore_"))
        for enc in ("utf-8-sig", "latin-1"):
            try:
                tables[name] = pd.read_csv(p, dtype=str, keep_default_na=False, na_values=[""],
                                           sep=None, engine="python", encoding=enc)
                break
            except UnicodeDecodeError:
                continue
    return tables


def parse_schema_sql(path):
    """Tabelas e FKs (inline REFERENCES e FOREIGN KEY) do schema.sql."""
    sql = re.sub(r"--.*", "", Path(path).read_text(encoding="utf-8"))
    create = re.compile(r"CREATE\s+TABLE\s+(?:IF\s+NOT\s+EXISTS\s+)?[`\"\[]?(?:\w+\.)?(\w+)[`\"\]]?\s*\((.*?)\)\s*;",
                        re.I | re.S)
    fk_t = re.compile(r"FOREIGN\s+KEY\s*\(\s*[`\"]?(\w+)[`\"]?\s*\)\s*REFERENCES\s+[`\"]?(?:\w+\.)?(\w+)[`\"]?"
                      r"\s*\(\s*[`\"]?(\w+)[`\"]?\s*\)", re.I)
    fk_i = re.compile(r"^\s*[`\"]?(\w+)[`\"]?\s+.*?REFERENCES\s+[`\"]?(?:\w+\.)?(\w+)[`\"]?\s*\(\s*[`\"]?(\w+)"
                      r"[`\"]?\s*\)", re.I)
    names, fks = [], []
    for m in create.finditer(sql):
        table = m.group(1)
        names.append(table)
        for line in m.group(2).split("\n"):
            a = fk_t.search(line)
            if a:
                fks.append((table, a.group(1), a.group(2), a.group(3)))
            elif not re.match(r"\s*(CONSTRAINT|PRIMARY|UNIQUE|CHECK)", line, re.I):
                b = fk_i.match(line)
                if b:
                    fks.append((table, b.group(1), b.group(2), b.group(3)))
    return names, fks


# ====================================================================
# 1. ESTRUTURA E QUALIDADE GERAL
# ====================================================================
def check_structure(tables, today):
    for t, df in tables.items():
        spec = SPEC.get(t)
        if spec is None:
            issue("ESTRUTURA", t, "", None, "", "CSV sem especificação em SPEC (apenas perfilado no dicionário)",
                  "INFO")
            continue
        ran("ESTRUTURA", t)
        if df.empty:
            issue("ESTRUTURA", t, "", None, "", "arquivo sem linhas")
            continue
        miss = [c for c in spec["cols"] if c not in df.columns]
        extra = [c for c in df.columns if c not in spec["cols"]]
        if miss:
            issue("ESTRUTURA", t, ",".join(miss), None, "", f"colunas esperadas ausentes: {miss}")
        if extra:
            issue("ESTRUTURA", t, ",".join(extra), None, "", f"colunas não previstas em SPEC: {extra}", "WARNING")
        cols = [c for c in spec["cols"] if c in df.columns]

        ran("SEM_PK", t)
        if not spec["pk"]:
            issue("SEM_PK", t, "", None, "", "tabela sem coluna identificadora; use a chave natural "
                  f"{spec['nat'][0]} para deduplicar/juntar")

        for c in cols:
            ran("NULO_OBRIGATORIO", t, c)
            flag("NULO_OBRIGATORIO", t, df, df[c].isna(), c, "valor nulo/vazio")

        if spec["pk"] and all(c in df for c in spec["pk"]):
            ran("DUPLICADO", t, spec["pk"])
            dup = df.duplicated(spec["pk"], keep=False) & df[spec["pk"]].notna().all(axis=1)
            flag("DUPLICADO", t, df, dup, spec["pk"][0], f"PK {spec['pk']} duplicada")
        for nat in spec["nat"]:
            if all(c in df for c in nat) and not (spec["pk"] and nat == spec["pk"]):
                ran("DUPLICADO", t, nat)
                flag("DUPLICADO", t, df, df.duplicated(nat, keep=False), nat[0], f"chave natural {nat} duplicada")

        for c in [c for c in spec["num"] if c in df]:
            ran("TIPO_INVALIDO", t, c)
            flag("TIPO_INVALIDO", t, df, df[c].notna() & N(df, c).isna(), c,
                 lambda i, c=c: f"'{df.at[i, c]}' não é numérico")
        for c in [c for c in spec.get("pos", []) if c in df]:
            ran("FORA_FAIXA", t, c)
            flag("FORA_FAIXA", t, df, N(df, c) <= 0, c, "deve ser > 0")
        for c in [c for c in spec.get("nonneg", []) if c in df]:
            ran("FORA_FAIXA", t, c)
            flag("FORA_FAIXA", t, df, N(df, c) < 0, c, "não pode ser negativo")
        for c, (lo, hi) in spec.get("ranges", {}).items():
            if c in df:
                ran("FORA_FAIXA", t, c)
                v = N(df, c)
                flag("FORA_FAIXA", t, df, (v < lo) | (v > hi), c, f"fora da faixa [{lo}, {hi}]")

        for c in [c for c in spec["dates"] if c in df]:
            dt = pd.to_datetime(df[c], format="%Y-%m-%d", errors="coerce")
            ran("TIPO_INVALIDO", t, c)
            flag("TIPO_INVALIDO", t, df, df[c].notna() & dt.isna(), c,
                 lambda i, c=c: f"'{df.at[i, c]}' não é data AAAA-MM-DD")
            ran("DATA_FUTURA", t, c)
            flag("DATA_FUTURA", t, df, dt > pd.Timestamp(today), c, f"data posterior a hoje ({today})")

        for c, allowed in spec.get("domains", {}).items():
            if c in df:
                ran("DOMINIO_INVALIDO", t, c)
                flag("DOMINIO_INVALIDO", t, df, df[c].notna() & ~df[c].isin(allowed), c,
                     lambda i, c=c, a=allowed: f"'{df.at[i, c]}' fora do domínio {a}")

        if "turno" in spec and spec["turno"] in df:
            c = spec["turno"]
            ran("DOMINIO_INVALIDO", t, c)
            flag("DOMINIO_INVALIDO", t, df, df[c].notna() & ~df[c].map(norm).isin(TURNOS_VALIDOS), c,
                 f"turno fora de {sorted(TURNOS_VALIDOS)}")
            ran("PADRONIZACAO", t, c)
            raws = sorted(v for v in df[c].dropna().unique() if v != norm(v))
            if raws:
                issue("PADRONIZACAO", t, c, None, ",".join(raws),
                      f"turno grafado {raws}; padrão das demais tabelas = minúsculo sem acento "
                      f"({sorted(TURNOS_VALIDOS)}). Joins por turno falham sem normalizar.")

        if "unidade_medida" in df:
            ran("PADRONIZACAO", t, "unidade_medida")
            raw = df["unidade_medida"].dropna().str.upper()
            variantes = set(raw[raw.isin(list(SINONIMOS_UNIDADE) + ["UN"])])
            if len(variantes) > 1:
                flag("PADRONIZACAO", t, df, df["unidade_medida"].str.upper().isin(list(SINONIMOS_UNIDADE)),
                     "unidade_medida",
                     lambda i: f"'{df.at[i, 'unidade_medida']}' coexiste com outras grafias de 'unidade' "
                               f"{sorted(variantes)}; padronizar para 'UN'")


# ====================================================================
# 2. REGRAS OBRIGATÓRIAS DO SPRINT
# ====================================================================
def check_pb_pl(tables):
    for t, pb, pos, pl in PB_PL:
        df = tables.get(t)
        if df is None or not all(c in df for c in (pb, pl)):
            continue
        ran("PB>=PL", t, [pb, pl] + ([pos] if pos else []))
        b, l = N(df, pb), N(df, pl)
        flag("PB>=PL", t, df, b < l, pb, lambda i: f"PB={df.at[i, pb]} < PL={df.at[i, pl]}")
        if pos and pos in df:
            p = N(df, pos)
            flag("PB>=PL", t, df, p > b, pos, lambda i: f"pós-descong.={df.at[i, pos]} > PB={df.at[i, pb]}")
            flag("PB>=PL", t, df, l > p, pl, lambda i: f"PL={df.at[i, pl]} > pós-descong.={df.at[i, pos]}")


def check_fc(tables):
    for t, c in FC_COLS:
        df = tables.get(t)
        if df is not None and c in df:
            ran("FC>=1", t, c)
            flag("FC>=1", t, df, N(df, c) < 1, c, lambda i, c=c, d=df: f"FC={d.at[i, c]} < 1")


def check_expired(tables, today):
    found = False
    for t, df in tables.items():
        for c in [c for c in df.columns if re.search(r"validade|vencimento|expir", c, re.I)]:
            found = True
            ran("VENCIDO", t, c)
            qty = next((q for q in df.columns if re.fullmatch(r"quantidade|quantity|qtd|qty|saldo\w*", q, re.I)), None)
            dt = pd.to_datetime(df[c], errors="coerce")
            mask = dt < pd.Timestamp(today)
            if qty:
                mask &= N(df, qty) > 0
            flag("VENCIDO", t, df, mask, c, lambda i, c=c, d=df: f"validade {d.at[i, c]} < hoje ({today})")
    if not found:
        NA_REASON["VENCIDO"] = ("nenhum CSV tem coluna de validade/vencimento/lote. A regra só pode ser testada "
                                "nas tabelas de lote/insumo do schema.sql (sem CSV neste conjunto).")


def check_rupture(tables):
    found = False
    for t, df in tables.items():
        cur = next((c for c in df.columns if re.fullmatch(r"current_stock|estoque_atual|saldo_atual", c, re.I)), None)
        mn = next((c for c in df.columns if re.fullmatch(r"min_stock|estoque_minimo", c, re.I)), None)
        if cur and mn:
            found = True
            ran("RUPTURA", t, [cur, mn])
            flag("RUPTURA", t, df, N(df, cur) <= N(df, mn), cur,
                 lambda i, d=df, cur=cur, mn=mn: f"{cur}={d.at[i, cur]} <= {mn}={d.at[i, mn]}")
    df = tables.get("requisicoes_compras")
    if not found and df is not None and {"saldo_estoque", "qtd_pendente", "tipo_movimento"} <= set(df.columns):
        ran("RUPTURA", "requisicoes_compras", ["saldo_estoque", "qtd_pendente"])
        flag("RUPTURA", "requisicoes_compras", df, N(df, "saldo_estoque") <= 0, "saldo_estoque",
             "PROXY: saldo_estoque <= 0")
        parcial = (N(df, "qtd_pendente") > 0) & df["tipo_movimento"].isin(["requisicao_estoque", "transferencia_unidade"])
        flag("RUPTURA", "requisicoes_compras", df, parcial, "qtd_pendente",
             lambda i: f"PROXY: {df.at[i, 'tipo_movimento']} de '{df.at[i, 'nome_item']}' entregue parcialmente "
                       f"(pendente={df.at[i, 'qtd_pendente']} {df.at[i, 'unidade_medida']})")
        NA_REASON["RUPTURA_NOTA"] = ("os CSVs não têm min_stock; aplicado PROXY em requisicoes_compras "
                                     "(saldo_estoque <= 0 ou requisição/transferência com qtd_pendente > 0). "
                                     "A regra current_stock <= min_stock exata depende da tabela de insumos do schema.sql.")
    elif not found:
        NA_REASON["RUPTURA"] = "sem colunas de estoque atual/mínimo nos CSVs."


def check_orphans(tables, fks):
    checked, skipped = [], []
    for child, ccol, parent, pcol in fks:
        if child not in tables or parent not in tables:
            skipped.append(f"{child}.{ccol} -> {parent}.{pcol}")
            continue
        cdf, pdf = tables[child], tables[parent]
        if ccol not in cdf or pcol not in pdf:
            issue("CHAVE_ORFA", child, ccol, None, "", f"coluna inexistente na FK {child}.{ccol} -> {parent}.{pcol}",
                  "CONFIG")
            continue
        ran("CHAVE_ORFA", child, ccol)
        checked.append(f"{child}.{ccol} -> {parent}.{pcol}")
        valid = set(pdf[pcol].dropna())
        flag("CHAVE_ORFA", child, cdf, cdf[ccol].notna() & ~cdf[ccol].isin(valid), ccol,
             lambda i, c=child, cc=ccol, p=parent, pc=pcol, d=cdf: f"{c}.{cc}='{d.at[i, cc]}' não existe em {p}.{pc}")
    return checked, skipped


# ====================================================================
# 3. COERÊNCIA: colunas calculadas e status recomputados
# ====================================================================
def calc(rule, t, df, target, expected, formula, tol=TOL):
    ran(rule, t, target)
    expected = pd.Series(np.asarray(expected, dtype="float64"), index=df.index)
    flag(rule, t, df, (N(df, target) - expected).abs() > tol, target,
         lambda i: f"{target}={df.at[i, target]} ≠ {formula} (esperado {expected[i]:.2f})")


def check_calculos(tables, today):
    df = tables.get("processamento_proteinas")
    need = "peso_bruto_kg peso_pos_descong_kg apara_kg rejeito_kg peso_limpo_kg perda_total_kg perda_pct " \
           "fator_correcao_real limite_perda_pct status_perda comparacao_limite_perda diferenca_limite_perda_pp".split()
    if df is not None and set(need) <= set(df.columns):
        t = "processamento_proteinas"
        pb, pos, ap, rj, pl = (N(df, c) for c in ("peso_bruto_kg", "peso_pos_descong_kg", "apara_kg", "rejeito_kg",
                                                  "peso_limpo_kg"))
        perda, pct, lim = N(df, "perda_total_kg"), N(df, "perda_pct"), N(df, "limite_perda_pct")
        calc("BALANCO_MASSA", t, df, "perda_total_kg", pb - pl, "PB - PL")
        calc("BALANCO_MASSA", t, df, "perda_total_kg", (pb - pos) + ap + rj, "(PB - pós-descong.) + apara + rejeito")
        calc("BALANCO_MASSA", t, df, "peso_limpo_kg", pos - ap - rj, "pós-descong. - apara - rejeito")
        calc("CALCULO_INCONSISTENTE", t, df, "perda_pct", perda / pb * 100, "perda_total / PB * 100")
        calc("CALCULO_INCONSISTENTE", t, df, "fator_correcao_real", pb / pl, "PB / PL")
        calc("CALCULO_INCONSISTENTE", t, df, "diferenca_limite_perda_pp", pct - lim, "perda_pct - limite_perda_pct")
        acima, no_lim = ((pct - lim) > 0.005).to_numpy(), ((pct - lim).abs() <= 0.005).to_numpy()
        exp_cmp = np.select([acima, no_lim], ["ACIMA_DO_LIMITE", "NO_LIMITE"], "ABAIXO_DO_LIMITE")
        ran("STATUS_INCONSISTENTE", t, ["comparacao_limite_perda", "status_perda"])
        flag("STATUS_INCONSISTENTE", t, df, df["comparacao_limite_perda"].to_numpy() != exp_cmp,
             "comparacao_limite_perda",
             lambda i: f"'{df.at[i, 'comparacao_limite_perda']}' mas perda_pct={df.at[i, 'perda_pct']} "
                       f"vs limite={df.at[i, 'limite_perda_pct']}")
        bad_status = np.where(acima, df["status_perda"].to_numpy() == "DENTRO_DA_META",
                              df["status_perda"].to_numpy() != "DENTRO_DA_META")
        flag("STATUS_INCONSISTENTE", t, df, bad_status, "status_perda",
             lambda i: f"status_perda='{df.at[i, 'status_perda']}' incompatível com perda_pct vs limite")

    df = tables.get("consumo_cmv")
    need = "qtd_prevista_kg qtd_real_kg custo_unitario_kg cmv_orcado_reais cmv_realizado_reais desvio_cmv_reais " \
           "desvio_cmv_percentual classificacao_abc".split()
    if df is not None and set(need) <= set(df.columns):
        t = "consumo_cmv"
        prev, real, cu = N(df, "qtd_prevista_kg"), N(df, "qtd_real_kg"), N(df, "custo_unitario_kg")
        orc, rea = N(df, "cmv_orcado_reais"), N(df, "cmv_realizado_reais")
        calc("CALCULO_INCONSISTENTE", t, df, "cmv_orcado_reais", prev * cu, "qtd_prevista * custo_unitario")
        calc("CALCULO_INCONSISTENTE", t, df, "cmv_realizado_reais", real * cu, "qtd_real * custo_unitario")
        calc("CALCULO_INCONSISTENTE", t, df, "desvio_cmv_reais", rea - orc, "realizado - orçado")
        calc("CALCULO_INCONSISTENTE", t, df, "desvio_cmv_percentual", (rea - orc) / orc * 100, "desvio / orçado * 100")
        ran("DESVIO_CMV_ALTO", t, "desvio_cmv_percentual")
        flag("DESVIO_CMV_ALTO", t, df, N(df, "desvio_cmv_percentual") > DESVIO_CMV_LIMITE_PCT, "desvio_cmv_percentual",
             lambda i: f"{df.at[i, 'nome_insumo']} (filial {df.at[i, 'id_filial']}): desvio "
                       f"{df.at[i, 'desvio_cmv_percentual']}% > {DESVIO_CMV_LIMITE_PCT}%")
        ran("ABC_INCONSISTENTE", t, ["classificacao_abc", "cmv_orcado_reais"])
        by = {k: orc[df["classificacao_abc"] == f"Curva {k}"] for k in "ABC"}
        for hi, lo in (("A", "B"), ("B", "C")):
            if len(by[hi]) and len(by[lo]):
                mn_hi, mx_lo = by[hi].min(), by[lo].max()
                if mn_hi < mx_lo:
                    bad = ((df["classificacao_abc"] == f"Curva {hi}") & (orc < mx_lo)) | \
                          ((df["classificacao_abc"] == f"Curva {lo}") & (orc > mn_hi))
                    flag("ABC_INCONSISTENTE", t, df, bad, "classificacao_abc",
                         f"faixas de CMV orçado de Curva {hi} e Curva {lo} se sobrepõem")

    df = tables.get("requisicoes_compras")
    need = "qtd_solicitada qtd_entregue qtd_pendente valor_unit_estimado valor_total_estimado".split()
    if df is not None and set(need) <= set(df.columns):
        t = "requisicoes_compras"
        sol, ent = N(df, "qtd_solicitada"), N(df, "qtd_entregue")
        calc("CALCULO_INCONSISTENTE", t, df, "qtd_pendente", sol - ent, "solicitada - entregue")
        calc("CALCULO_INCONSISTENTE", t, df, "valor_total_estimado", sol * N(df, "valor_unit_estimado"),
             "qtd_solicitada * valor_unit_estimado")
        ran("FORA_FAIXA", t, "qtd_entregue")
        flag("FORA_FAIXA", t, df, ent > sol, "qtd_entregue", "entregue > solicitada")

    df = tables.get("desperdicio_rdc216")
    need = "peso_kg custo_estimado_reais refeicoes_produzidas_pax resto_ingesta_por_pax_gramas tipo_descarte " \
           "temp_afericao_celsius status_sanitario indicador_temperatura_zero indicador_temperatura_abaixo_60 " \
           "status_validacao_temperatura".split()
    if df is not None and set(need) <= set(df.columns):
        t = "desperdicio_rdc216"
        peso, pax, temp = N(df, "peso_kg"), N(df, "refeicoes_produzidas_pax"), N(df, "temp_afericao_celsius")
        resto = df["tipo_descarte"].str.startswith("Resto Ingesta", na=False)
        sobra = df["tipo_descarte"].str.startswith("Sobra Limpa", na=False)
        calc("CALCULO_INCONSISTENTE", t, df, "resto_ingesta_por_pax_gramas",
             np.where(resto, peso * 1000 / pax, 0.0),
             "peso_kg*1000 / PAX (só Resto Ingesta; 0 nos demais)")
        zero = temp == 0
        abaixo = sobra & (temp > 0) & (temp < 60)
        for col, exp, desc in (("indicador_temperatura_zero", zero, "temp == 0"),
                               ("indicador_temperatura_abaixo_60", abaixo, "Sobra Limpa com 0 < temp < 60")):
            ran("STATUS_INCONSISTENTE", t, col)
            flag("STATUS_INCONSISTENTE", t, df, N(df, col) != exp.astype(int), col,
                 lambda i, col=col, desc=desc: f"{col}={df.at[i, col]} diverge de ({desc})")
        exp_status = np.select([zero.to_numpy(), abaixo.to_numpy(), sobra.to_numpy()],
                               ["ZERO_PENDENTE_INTERPRETACAO", "ABAIXO_60C_REVISAR",
                                "SEM_ALERTA_NA_REGRA_APLICADA"], "NAO_APLICAVEL")
        ran("STATUS_INCONSISTENTE", t, ["status_validacao_temperatura", "status_sanitario"])
        flag("STATUS_INCONSISTENTE", t, df, df["status_validacao_temperatura"].to_numpy() != exp_status,
             "status_validacao_temperatura",
             lambda i: f"'{df.at[i, 'status_validacao_temperatura']}' mas temp={df.at[i, 'temp_afericao_celsius']} "
                       f"e tipo='{df.at[i, 'tipo_descarte']}'")
        flag("STATUS_INCONSISTENTE", t, df, (df["status_sanitario"] == "Risco Termico (<60C)") != abaixo,
             "status_sanitario", "status_sanitario 'Risco Termico' diverge de (Sobra Limpa com temp < 60)")
        ran("SENTINELA_ZERO", t, ["temp_afericao_celsius", "custo_estimado_reais"])
        flag("SENTINELA_ZERO", t, df, zero, "temp_afericao_celsius",
             "temp=0.0 usada como 'não aferido' (deveria ser NULL; distorce médias e mínimos de temperatura)")
        flag("SENTINELA_ZERO", t, df, (N(df, "custo_estimado_reais") == 0) & (peso > 0), "custo_estimado_reais",
             lambda i: f"custo=0 com peso_kg={df.at[i, 'peso_kg']} ({df.at[i, 'tipo_descarte']}): "
                       "desperdício não valorado subestima o custo por PAX")


# ====================================================================
# 4. PAX E RELAÇÕES ENTRE TABELAS
# ====================================================================
def check_pax(tables):
    df = tables.get("desperdicio_rdc216")
    if df is None or "refeicoes_produzidas_pax" not in df:
        return
    t, keys = "desperdicio_rdc216", ["data_registro", "id_filial", "turno"]
    pax = N(df, "refeicoes_produzidas_pax")
    ran("PAX_INVALIDO", t, "refeicoes_produzidas_pax")
    flag("PAX_INVALIDO", t, df, pax.isna() | (pax <= 0) | (pax % 1 != 0), "refeicoes_produzidas_pax",
         "PAX deve ser inteiro > 0")
    g = df.assign(_pax=pax).groupby(keys)["_pax"]
    ran("PAX_INCONSISTENTE", t, "refeicoes_produzidas_pax")
    flag("PAX_INCONSISTENTE", t, df, g.transform("nunique") > 1, "refeicoes_produzidas_pax",
         "PAX difere entre linhas do mesmo (data, filial, turno)")
    ran("PAX_DUPLA_CONTAGEM", t, "refeicoes_produzidas_pax")
    unico = g.first().sum()
    if pax.sum() != unico:
        issue("PAX_DUPLA_CONTAGEM", t, "refeicoes_produzidas_pax", None, "",
              f"{len(df)} linhas para {g.ngroups} turnos (data, filial, turno): somar a coluna dá "
              f"{pax.sum():.0f} PAX, mas o real é {unico:.0f} (+{(pax.sum() / unico - 1) * 100:.0f}%). "
              "Para custo/PAX use um registro por (data, filial, turno), nunca SUM direto.")
    fil = tables.get("filiais_pe")
    if fil is not None and {"id_filial", "capacidade_refeicoes_dia"} <= set(fil.columns):
        ran("PAX_ACIMA_CAPACIDADE", t, "refeicoes_produzidas_pax")
        dia = df.assign(_pax=pax).drop_duplicates(keys).groupby(["data_registro", "id_filial"])["_pax"].sum()
        dia = dia.rename("pax_dia").reset_index()
        m = df[["data_registro", "id_filial"]].merge(dia, how="left", on=["data_registro", "id_filial"])
        m.index = df.index
        cap = df["id_filial"].map(pd.Series(N(fil, "capacidade_refeicoes_dia").values, index=fil["id_filial"]))
        flag("PAX_ACIMA_CAPACIDADE", t, df, m["pax_dia"] > cap, "refeicoes_produzidas_pax",
             lambda i: f"PAX do dia na filial {df.at[i, 'id_filial']} = {m.at[i, 'pax_dia']:.0f} > capacidade "
                       f"{cap[i]:.0f}")


def check_cross(tables):
    fil = tables.get("filiais_pe")
    if fil is not None and {"id_filial", "nome_unidade", "codigo_unidade"} <= set(fil.columns):
        ran("FORMATO_INVALIDO", "filiais_pe", ["codigo_unidade", "responsavel_tecnica"])
        flag("FORMATO_INVALIDO", "filiais_pe", fil, ~fil["codigo_unidade"].fillna("").str.fullmatch(r"FIL-[A-Z]{3}-\d{2}"),
             "codigo_unidade", "esperado FIL-XXX-NN")
        suf = pd.to_numeric(fil["codigo_unidade"].fillna("").str.extract(r"-(\d+)$")[0], errors="coerce")
        flag("FORMATO_INVALIDO", "filiais_pe", fil, suf != N(fil, "id_filial"), "codigo_unidade",
             "sufixo numérico do código difere de id_filial")
        if "responsavel_tecnica" in fil:
            flag("FORMATO_INVALIDO", "filiais_pe", fil,
                 ~fil["responsavel_tecnica"].fillna("").str.contains(r"\(CRN-\d+ \d+\)"),
                 "responsavel_tecnica", "registro CRN ausente/fora do padrão '(CRN-N NNNN)'")
        nomes = fil.set_index("id_filial")["nome_unidade"]
        for t in ("consumo_cmv", "desperdicio_rdc216"):
            df = tables.get(t)
            if df is not None and {"id_filial", "nome_filial"} <= set(df.columns):
                ran("DENORMALIZACAO_DIVERGENTE", t, "nome_filial")
                ran("PADRONIZACAO", t, "nome_filial")
                ref = df["id_filial"].map(nomes)
                diff = ref.notna() & (ref != df["nome_filial"])
                so_acento = diff & (ref.map(norm) == df["nome_filial"].map(norm))
                flag("PADRONIZACAO", t, df, so_acento, "nome_filial",
                     lambda i, d=df, r=ref: f"'{d.at[i, 'nome_filial']}' difere de filiais_pe.nome_unidade "
                                            f"'{r[i]}' só por acento (join por nome falha)")
                flag("DENORMALIZACAO_DIVERGENTE", t, df, diff & ~so_acento, "nome_filial",
                     lambda i, d=df, r=ref: f"'{d.at[i, 'nome_filial']}' ≠ filiais_pe.nome_unidade '{r[i]}'")

    # cobertura de PAX para o consumo (viabiliza custo/PAX)
    cmv, des = tables.get("consumo_cmv"), tables.get("desperdicio_rdc216")
    if cmv is not None and des is not None:
        ran("COBERTURA_PAX", "consumo_cmv", ["data_competencia", "id_filial"])
        tem = set(zip(des["data_registro"], des["id_filial"]))
        miss = [(d, f) not in tem for d, f in zip(cmv["data_competencia"], cmv["id_filial"])]
        flag("COBERTURA_PAX", "consumo_cmv", cmv, pd.Series(miss, index=cmv.index), "data_competencia",
             "sem PAX em desperdicio_rdc216 para esta (data, filial)")

    # janelas temporais
    janelas = {}
    for t, c in (("consumo_cmv", "data_competencia"), ("desperdicio_rdc216", "data_registro"),
                 ("processamento_proteinas", "data_processamento"), ("requisicoes_compras", "data_solicitacao")):
        if t in tables and c in tables[t]:
            d = pd.to_datetime(tables[t][c], format="%Y-%m-%d", errors="coerce").dropna()
            if len(d):
                janelas[t] = (d.min().date(), d.max().date())
    if janelas:
        ran("JANELA_TEMPORAL", "todas")
        txt = "; ".join(f"{t}: {a} a {b}" for t, (a, b) in janelas.items())
        sem = [f"{a} x {b}" for i, a in enumerate(janelas) for b in list(janelas)[i + 1:]
               if janelas[a][1] < janelas[b][0] or janelas[b][1] < janelas[a][0]]
        issue("JANELA_TEMPORAL", "todas", "", None, "",
              f"períodos: {txt}." + (f" SEM datas em comum entre: {', '.join(sem)} (join por data retorna vazio)."
                                     if sem else ""))


# ====================================================================
# dicionário
# ====================================================================
DESC = {
    "id_filial": "Identificador da filial/unidade (PK em filiais_pe; FK nas demais)",
    "codigo_unidade": "Código textual da unidade (ex.: FIL-REC-01)",
    "nome_unidade": "Nome da unidade/cozinha",
    "regiao": "Região de planejamento de PE onde a unidade está",
    "cidade": "Município da unidade", "uf": "Unidade federativa",
    "tipo_operacao": "Modelo operacional (cozinha central, satélite, produção local, refeitório)",
    "capacidade_refeicoes_dia": "Capacidade máxima de refeições (PAX) por dia",
    "meta_cmv_percentual": "Meta de CMV da unidade, em %",
    "responsavel_tecnica": "Nutricionista responsável técnica, com registro CRN",
    "status_operacional": "Situação operacional da unidade",
    "id_consumo": "Identificador do lançamento de consumo (PK)",
    "data_competencia": "Data de competência do consumo",
    "nome_filial": "Nome da filial (denormalizado de filiais_pe.nome_unidade)",
    "categoria_insumo": "Categoria do insumo (proteína, hortifruti, grãos...)",
    "nome_insumo": "Nome do insumo",
    "qtd_prevista_kg": "Quantidade prevista (orçada) em kg",
    "qtd_real_kg": "Quantidade realmente consumida em kg",
    "custo_unitario_kg": "Custo por kg do insumo (R$)",
    "cmv_orcado_reais": "CMV orçado = qtd_prevista_kg × custo_unitario_kg",
    "cmv_realizado_reais": "CMV realizado = qtd_real_kg × custo_unitario_kg",
    "desvio_cmv_reais": "Desvio do CMV = realizado − orçado (R$)",
    "desvio_cmv_percentual": "Desvio do CMV em % do orçado",
    "classificacao_abc": "Curva ABC do insumo (A = maior peso no CMV orçado)",
    "fator_correcao_teorico": "Fator de correção previsto na ficha técnica (≥ 1)",
    "fator_correcao_real": "Fator de correção observado (PB ÷ PL, ≥ 1)",
    "motivo_desvio": "Justificativa textual do desvio",
    "id_registro": "Identificador do registro de desperdício (PK)",
    "data_registro": "Data do registro de desperdício",
    "turno": "Turno da refeição (almoco, jantar, ceia, geral)",
    "tipo_descarte": "Tipo de descarte: sobra limpa, resto-ingesta ou aparas de pré-preparo",
    "peso_kg": "Peso descartado em kg",
    "custo_estimado_reais": "Custo estimado do descarte (R$); 0 em resto-ingesta (não valorado)",
    "refeicoes_produzidas_pax": "PAX: refeições produzidas no turno (repetido por linha do mesmo data/filial/turno)",
    "resto_ingesta_por_pax_gramas": "Resto-ingesta por PAX = peso_kg × 1000 ÷ PAX (g/PAX); 0 nos demais tipos",
    "temp_afericao_celsius": "Temperatura aferida (°C); 0.0 = não aferido (sentinela)",
    "status_sanitario": "Classificação sanitária segundo RDC 216",
    "motivo_declarado": "Motivo informado pela unidade",
    "indicador_temperatura_zero": "Flag 1 quando temp_afericao_celsius = 0",
    "indicador_temperatura_abaixo_60": "Flag 1 quando sobra limpa tem 0 < temp < 60 °C",
    "status_validacao_temperatura": "Resultado da regra de validação de temperatura",
    "data_processamento": "Data do processamento da proteína",
    "unidade_codigo": "Código da unidade (padrão IND-/HOSP-/ESC-; sem de-para com filiais_pe.codigo_unidade)",
    "tipo_proteina": "Grupo da proteína (AVES, BOVINA, SUINA, PESCADOS, EMBUTIDOS, MIUDOS)",
    "nome_proteina": "Nome do corte/produto",
    "peso_bruto_kg": "Peso bruto (PB) antes das perdas, em kg",
    "peso_pos_descong_kg": "Peso após descongelamento, em kg",
    "apara_kg": "Aparas removidas na limpeza, em kg",
    "rejeito_kg": "Rejeito (partes não aproveitáveis), em kg",
    "peso_limpo_kg": "Peso limpo/líquido (PL) aproveitável, em kg",
    "perda_total_kg": "Perda total = (PB − pós-descong.) + apara + rejeito = PB − PL",
    "perda_pct": "Perda total em % do peso bruto",
    "limite_perda_pct": "Limite de perda aceitável (%) para o corte",
    "status_perda": "Situação da perda frente ao limite (DENTRO_DA_META, ACIMA_DO_LIMITE, CRITICO_DESCONGELAMENTO)",
    "comparacao_limite_perda": "Comparação perda_pct × limite (ABAIXO, NO, ACIMA)",
    "diferenca_limite_perda_pp": "perda_pct − limite_perda_pct, em pontos percentuais",
    "tipo_movimento": "Tipo: requisicao_estoque, transferencia_unidade ou solicitacao_compra",
    "data_solicitacao": "Data da solicitação",
    "categoria_item": "Categoria do item (SECOS, PROTEINAS...)",
    "nome_item": "Nome do item solicitado",
    "unidade_medida": "Unidade de medida do item (KG, UN, GL...)",
    "saldo_estoque": "Saldo em estoque na data da solicitação",
    "qtd_solicitada": "Quantidade solicitada",
    "qtd_entregue": "Quantidade entregue",
    "qtd_pendente": "Quantidade pendente = solicitada − entregue",
    "valor_unit_estimado": "Valor unitário estimado (R$)",
    "valor_total_estimado": "Valor total estimado = qtd_solicitada × valor_unit_estimado (R$)",
}


def infer_type(s):
    s = s.dropna()
    if s.empty:
        return "vazio"
    n = pd.to_numeric(s.str.replace(",", ".", regex=False), errors="coerce")
    if n.notna().all():
        return "inteiro" if s.str.fullmatch(r"-?\d+").all() else "decimal"
    if s.str.fullmatch(r"\d{4}-\d{2}-\d{2}([ T]\d{2}:\d{2}(:\d{2})?)?").all():
        return "data"
    return "texto"


def build_dictionary(tables):
    rows = []
    for t, df in tables.items():
        for c in df.columns:
            s, tipo = df[c], infer_type(df[c])
            lo = hi = ""
            if tipo in ("inteiro", "decimal"):
                v = pd.to_numeric(s.str.replace(",", ".", regex=False), errors="coerce")
                lo, hi = v.min(), v.max()
            elif tipo == "data":
                lo, hi = s.dropna().min(), s.dropna().max()
            rows.append({"tabela": t, "coluna": c, "tipo_inferido": tipo,
                         "nulos_pct": round(s.isna().mean() * 100, 1) if len(s) else 0,
                         "distintos": s.nunique(), "minimo": lo, "maximo": hi,
                         "exemplo": s.dropna().iloc[0] if s.notna().any() else "",
                         "descricao_proposta": DESC.get(c, ""),
                         "regras_dq_aplicadas": ", ".join(sorted(COL_RULES.get((t, c), []))),
                         "validado_pelo_time": ""})
    return pd.DataFrame(rows)


# ====================================================================
# relatório
# ====================================================================
def rule_status(rule, df):
    n = int((df["regra"] == rule).sum()) if not df.empty else 0
    sev = RULES[rule][0]
    if rule not in APPLIED:
        return "N/A", n
    if n == 0:
        return "PASSOU", 0
    return {"ERROR": "FALHOU", "WARNING": "ALERTA", "INFO": "INFO"}[sev], n


def write_reports(out_dir, today, tables, checked_fks, skipped_fks, schema_cov):
    out = Path(out_dir)
    out.mkdir(parents=True, exist_ok=True)
    df = pd.DataFrame(ISSUES, columns=["regra", "severidade", "tabela", "coluna", "linha_csv", "valor", "detalhe"])
    order = {s: i for i, s in enumerate(["CONFIG", "ERROR", "WARNING", "INFO"])}
    if not df.empty:
        df["_o"] = df["severidade"].map(order)
        df = df.sort_values(["_o", "regra", "tabela", "linha_csv"], na_position="last").drop(columns="_o")
    df.to_csv(out / "inconsistencias.csv", index=False, encoding="utf-8-sig")

    sev = df["severidade"].value_counts().to_dict() if not df.empty else {}
    L = ["# Relatório de Data Quality - GastroCore (Sprint 1)", "",
         f"- Data de referência: **{today}**",
         f"- Tabelas analisadas: **{len(tables)}** ({', '.join(f'{t} [{len(d)} linhas]' for t, d in tables.items())})",
         f"- Ocorrências: **{len(df)}** (ERROR {sev.get('ERROR', 0)} | WARNING {sev.get('WARNING', 0)} | "
         f"INFO {sev.get('INFO', 0)} | CONFIG {sev.get('CONFIG', 0)})", ""]
    if schema_cov:
        L += [f"- Cobertura do schema.sql: {schema_cov}", ""]

    L += ["## 1. Regras obrigatórias do Sprint 1", "", "| Regra | Descrição | Status | Ocorrências |", "|---|---|---|---|"]
    for r, (_, desc, obrig) in RULES.items():
        if obrig:
            st, n = rule_status(r, df)
            L.append(f"| `{r}` | {desc} | **{st}** | {n} |")
    for k in ("VENCIDO", "RUPTURA", "RUPTURA_NOTA"):
        if k in NA_REASON:
            L.append(f"\n> **{k.replace('_NOTA', '')}**: {NA_REASON[k]}")
    L += ["", f"- Chaves estrangeiras verificadas: {len(checked_fks)} | puladas por falta de CSV: {len(skipped_fks)}"]

    L += ["", "## 2. Demais regras de qualidade", "", "| Regra | Descrição | Status | Ocorrências |", "|---|---|---|---|"]
    for r, (_, desc, obrig) in RULES.items():
        if not obrig:
            st, n = rule_status(r, df)
            L.append(f"| `{r}` | {desc} | {st} | {n} |")

    L += ["", "## 3. Ocorrências por tabela", "", "| Tabela | ERROR | WARNING | INFO |", "|---|---|---|---|"]
    if not df.empty:
        pv = df.pivot_table(index="tabela", columns="severidade", values="regra", aggfunc="count", fill_value=0)
        for t, r in pv.iterrows():
            L.append(f"| {t} | {r.get('ERROR', 0)} | {r.get('WARNING', 0)} | {r.get('INFO', 0)} |")

    L += ["", "## 4. Detalhe (até 4 exemplos por regra e tabela)", ""]
    if not df.empty:
        for (sv, rule), sub in df.groupby(["severidade", "regra"], sort=False):
            L.append(f"### `{rule}` ({sv}) - {len(sub)} ocorrência(s)")
            for t, s2 in sub.groupby("tabela", sort=False):
                L.append(f"- **{t}** ({len(s2)}):")
                for r in s2.head(4).itertuples():
                    where = f"linha {int(r.linha_csv)}" if pd.notna(r.linha_csv) else "tabela"
                    L.append(f"  - {where}: {r.detalhe}")
            L.append("")
    (out / "relatorio.md").write_text("\n".join(L), encoding="utf-8")
    return df


def main():
    ap = argparse.ArgumentParser(description="GastroCore Data Quality Gate")
    ap.add_argument("--data-dir", default="aponti/data")
    ap.add_argument("--schema-sql", default=None, help="schema.sql (soma FKs e confere as 13 tabelas)")
    ap.add_argument("--out", default="dq_report")
    ap.add_argument("--today", default=None, help="AAAA-MM-DD (padrão: hoje)")
    ap.add_argument("--strict", action="store_true", help="WARNING também reprova o gate")
    args = ap.parse_args()

    today = date.fromisoformat(args.today) if args.today else date.today()
    tables = load_tables(args.data_dir)
    if not tables:
        sys.exit(f"Nenhum .csv em {args.data_dir}")

    fks, schema_cov = list(FKS), ""
    if args.schema_sql:
        names, sfks = parse_schema_sql(args.schema_sql)
        fks += [f for f in sfks if f not in fks]
        faltam = [n for n in names if n not in tables]
        schema_cov = f"{len(names) - len(faltam)} de {len(names)} tabelas do schema têm CSV (sem CSV: {faltam})"

    check_structure(tables, today)
    check_pb_pl(tables)
    check_fc(tables)
    check_expired(tables, today)
    check_rupture(tables)
    checked, skipped = check_orphans(tables, fks)
    check_calculos(tables, today)
    check_pax(tables)
    check_cross(tables)

    df = write_reports(args.out, today, tables, checked, skipped, schema_cov)
    build_dictionary(tables).to_csv(Path(args.out) / "dicionario_dados.csv", index=False, encoding="utf-8-sig")

    print(f"{'REGRA':28s}{'STATUS':9s}{'OCORR.':>7s}")
    for r in RULES:
        st, n = rule_status(r, df)
        print(f"{r:28s}{st:9s}{n:>7d}")
    blocking = {"ERROR", "CONFIG"} | ({"WARNING"} if args.strict else set())
    failed = (not df.empty) and df["severidade"].isin(blocking).any()
    print(f"\nGATE: {'REPROVADO' if failed else 'APROVADO'} -> relatórios em {args.out}/")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
