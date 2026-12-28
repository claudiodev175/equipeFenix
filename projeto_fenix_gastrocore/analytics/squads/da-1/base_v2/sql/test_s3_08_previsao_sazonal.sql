-- Testes de regressao da base v2 auditada. Falha interrompe a instalacao.
-- Sem BEGIN/COMMIT: permite execucao atomica com os scripts de instalacao.
SELECT 1 / CASE WHEN COUNT(*)=420
 AND COUNT(DISTINCT (id_filial,nome_insumo,dia_semana_iso))=420
 AND SUM(dias_observados)=3596
 AND COUNT(*) FILTER (WHERE previsao_sazonal_kg IS NULL OR previsao_sazonal_kg<0 OR dias_observados<=0)=0
 THEN 1 ELSE 0 END AS teste_previsao
FROM analytics.vw_previsao_sazonal;
WITH diario AS (
 SELECT id_filial,nome_insumo,data_competencia,SUM(qtd_real_kg) AS kg
 FROM silver_v2.consumo_cmv
 WHERE data_competencia BETWEEN DATE '2026-06-18' AND DATE '2026-12-14'
 GROUP BY 1,2,3
 HAVING COUNT(*) FILTER (WHERE qtd_real_kg IS NULL OR qtd_real_kg<0 OR id_consumo IN (1641,1649,3981))=0
), esperado AS (
 SELECT id_filial,nome_insumo,EXTRACT(ISODOW FROM data_competencia)::int AS dia_semana_iso,AVG(kg) AS media,COUNT(*) AS n
 FROM diario GROUP BY 1,2,3
)
SELECT 1 / CASE WHEN COUNT(*)=0 THEN 1 ELSE 0 END AS teste_medias
FROM esperado e FULL JOIN analytics.vw_previsao_sazonal v USING(id_filial,nome_insumo,dia_semana_iso)
WHERE e.media IS DISTINCT FROM v.previsao_sazonal_kg OR e.n IS DISTINCT FROM v.dias_observados;
SELECT 1 / CASE WHEN COUNT(*)=130 AND COUNT(DISTINCT id_lote)=130
 AND COUNT(*) FILTER (WHERE classificacao_estoque='UTILIZAVEL')=119
 AND COUNT(*) FILTER (WHERE classificacao_estoque='VENCIDO')=7
 AND COUNT(*) FILTER (WHERE classificacao_estoque='DATA_INCONSISTENTE')=2
 AND COUNT(*) FILTER (WHERE classificacao_estoque='SALDO_INCONSISTENTE')=2
 AND COUNT(*) FILTER (WHERE vencido_pela_data)=9
 AND COUNT(*) FILTER (WHERE vencido_pela_data AND saldo_utilizavel IS DISTINCT FROM 0::numeric)=0
 AND COUNT(*) FILTER (WHERE classificacao_estoque<>'UTILIZAVEL' AND saldo_utilizavel IS DISTINCT FROM 0::numeric)=0
 AND SUM(saldo_utilizavel) FILTER (WHERE unidade_medida='KG')=5425.00
 AND SUM(saldo_utilizavel) FILTER (WHERE unidade_medida='UN')=695.20
 AND SUM(saldo_utilizavel) FILTER (WHERE unidade_medida='GL')=60.30
 THEN 1 ELSE 0 END AS teste_estoque
FROM analytics.vw_estoque_utilizavel;
SELECT unidade_medida,classificacao_estoque,COUNT(*) AS lotes,SUM(saldo_utilizavel) AS saldo_utilizavel
FROM analytics.vw_estoque_utilizavel GROUP BY 1,2 ORDER BY 1,2;
