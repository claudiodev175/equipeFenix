"""Fenix GastroCore | DA-1 | Calculo unico dos indicadores IND-01 a IND-06.

Fonte: CSVs da Silver versionados em data/silver/ (iguais a Silver do banco,
conforme a auditoria de idempotencia da Sprint 2). Somente leitura: nao grava
no banco, nao altera os CSVs, nao imputa valores.

Uso:
    python indicadores_silver.py --silver <pasta data/silver> --saida <pasta de saida>

Gera um CSV por indicador e um resumo em texto. A segunda via de conferencia
e o arquivo analytics_indicadores.sql (views sobre a Silver do PostgreSQL).
"""
import argparse
from pathlib import Path

import pandas as pd

ARQ = {
    "desp": "gastrocore_desperdicio_rdc216_silver.csv",
    "cmv": "gastrocore_consumo_cmv_silver.csv",
    "prot": "gastrocore_processamento_proteinas_silver.csv",
}
META_RESTO_G_PAX = 35.0  # briefing CESIC e gastrocore_schema.json
CHAVE_TURNO = ["data_registro", "id_filial", "turno"]  # PAX conta 1 vez por turno


def ler(pasta, chave):
    return pd.read_csv(Path(pasta) / ARQ[chave], encoding="utf-8-sig")


def por_turno(desp, prefixo_tipo):
    """Soma peso e custo do tipo por turno e traz o PAX do turno uma unica vez."""
    sub = desp[desp["tipo_descarte"].str.startswith(prefixo_tipo)]
    pax = desp.groupby(CHAVE_TURNO)["refeicoes_produzidas_pax"].agg(["min", "max"])
    if (pax["min"] != pax["max"]).any():
        raise ValueError("PAX diferente dentro do mesmo turno: regra PAX 1x violada")
    t = sub.groupby(CHAVE_TURNO, as_index=False).agg(
        peso_kg=("peso_kg", "sum"), custo_reais=("custo_estimado_reais", "sum"))
    return t.merge(pax["max"].rename("pax").reset_index(), on=CHAVE_TURNO, how="left")


def razao_por_pax(t, grupo):
    g = t.groupby(grupo, as_index=False).agg(
        turnos=("pax", "size"), pax=("pax", "sum"),
        peso_kg=("peso_kg", "sum"), custo_reais=("custo_reais", "sum"))
    g["g_por_pax"] = g["peso_kg"] * 1000 / g["pax"]
    g["reais_por_1000_pax"] = g["custo_reais"] * 1000 / g["pax"]
    return g


def com_global(t, grupo):
    g = razao_por_pax(t, grupo)
    tot = razao_por_pax(t.assign(_todos="GLOBAL"), ["_todos"]).rename(columns={"_todos": grupo[0]})
    return pd.concat([g, tot], ignore_index=True)


def ind01(desp):
    return com_global(por_turno(desp, "Sobra Limpa"), ["id_filial"])


def ind02(desp):
    t = por_turno(desp, "Resto Ingesta")
    t["g_por_pax"] = t["peso_kg"] * 1000 / t["pax"]
    t["acima_meta"] = t["g_por_pax"] > META_RESTO_G_PAX
    g = com_global(t, ["id_filial"])
    acima = t.groupby("id_filial")["acima_meta"].sum()
    g["turnos_acima_35g"] = g["id_filial"].map(acima).fillna(t["acima_meta"].sum()).astype(int)
    return g[["id_filial", "turnos", "turnos_acima_35g", "pax", "peso_kg", "g_por_pax"]], t


def ind03(desp):
    g = desp.groupby("tipo_descarte", as_index=False).agg(
        registros=("peso_kg", "size"), peso_kg=("peso_kg", "sum"),
        custo_reais=("custo_estimado_reais", "sum"))
    g["participacao_custo_pct"] = 100 * g["custo_reais"] / g["custo_reais"].sum()
    return g.sort_values("custo_reais", ascending=False)


def ind04(cmv):
    g = cmv.groupby("nome_insumo", as_index=False)["desvio_cmv_reais"].sum()
    g = g.sort_values("desvio_cmv_reais", ascending=False, kind="mergesort").reset_index(drop=True)
    g["acumulado_pct"] = 100 * g["desvio_cmv_reais"].cumsum() / g["desvio_cmv_reais"].sum()
    # Classe A: insumos ate atingir 80 % (o que cruza a linha de 80 % entra na A)
    anterior = g["acumulado_pct"].shift(fill_value=0)
    g["classe"] = pd.cut(anterior, [-1, 80, 95, 101], labels=["A", "B", "C"], right=False).astype(str)
    return g


def ind05(cmv):
    c = cmv.copy()
    c["iafc"] = c["fator_correcao_real"] / c["fator_correcao_teorico"] - 1
    c["kg_x_iafc"] = c["qtd_prevista_kg"] * c["iafc"]
    c["custo_rendimento_reais"] = c["kg_x_iafc"] * c["custo_unitario_kg"]

    def agrega(df, chave):
        g = df.groupby(chave, as_index=False).agg(
            qtd_prevista_kg=("qtd_prevista_kg", "sum"), kg_x_iafc=("kg_x_iafc", "sum"),
            custo_rendimento_reais=("custo_rendimento_reais", "sum"),
            desvio_cmv_reais=("desvio_cmv_reais", "sum"))
        g["iafc_ponderado_pct"] = 100 * g["kg_x_iafc"] / g["qtd_prevista_kg"]
        return g.drop(columns="kg_x_iafc")

    g = agrega(c, "categoria_insumo")
    tot = agrega(c.assign(categoria_insumo="GLOBAL"), "categoria_insumo")
    return pd.concat([g.sort_values("custo_rendimento_reais", ascending=False), tot], ignore_index=True)


def ind06(prot):
    p = prot.copy()
    p["perda_permitida_kg"] = p["limite_perda_pct"] / 100 * p["peso_bruto_kg"]
    p["excedente_kg"] = (p["perda_total_kg"] - p["perda_permitida_kg"]).clip(lower=0)

    def agrega(df, chave):
        g = df.groupby(chave, as_index=False).agg(
            registros=("excedente_kg", "size"),
            registros_acima=("excedente_kg", lambda s: int((s > 0).sum())),
            peso_bruto_kg=("peso_bruto_kg", "sum"), perda_total_kg=("perda_total_kg", "sum"),
            perda_permitida_kg=("perda_permitida_kg", "sum"), excedente_kg=("excedente_kg", "sum"))
        g["excedente_sobre_perda_pct"] = 100 * g["excedente_kg"] / g["perda_total_kg"]
        return g

    g = pd.concat([agrega(p, "unidade_codigo"),
                   agrega(p.assign(unidade_codigo="GLOBAL"), "unidade_codigo")], ignore_index=True)
    top = p.sort_values("excedente_kg", ascending=False).head(3)[
        ["data_processamento", "unidade_codigo", "nome_proteina", "status_perda", "excedente_kg"]]
    return g, top


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--silver", required=True, help="pasta data/silver do repositorio")
    ap.add_argument("--saida", required=True, help="pasta onde gravar os resultados")
    a = ap.parse_args()
    out = Path(a.saida)
    out.mkdir(parents=True, exist_ok=True)
    desp, cmv, prot = ler(a.silver, "desp"), ler(a.silver, "cmv"), ler(a.silver, "prot")

    r01 = ind01(desp)
    r02, r02_turnos = ind02(desp)
    r03, r04, r05 = ind03(desp), ind04(cmv), ind05(cmv)
    r06, r06_top = ind06(prot)
    saidas = {"ind01_sobra_limpa_g_pax": r01, "ind02_resto_ingesta_g_pax": r02,
              "ind02_resto_ingesta_por_turno": r02_turnos, "ind03_custo_desperdicio_tipo": r03,
              "ind04_abc_desvio_cmv": r04, "ind05_iafc": r05,
              "ind06_perda_proteina_excedente": r06, "ind06_top3_registros": r06_top}
    pd.set_option("display.width", 200)
    linhas = []
    for nome, df in saidas.items():
        df.to_csv(out / f"{nome}.csv", index=False, encoding="utf-8")
        linhas += [f"== {nome}", df.round(2).to_string(index=False), ""]
    (out / "resumo_indicadores.txt").write_text("\n".join(linhas), encoding="utf-8")
    print("\n".join(linhas))


if __name__ == "__main__":
    main()
