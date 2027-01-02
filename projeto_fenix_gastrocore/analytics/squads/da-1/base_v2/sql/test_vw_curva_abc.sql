-- Issue #29 | S3-06 | Testes de regressao da base v2 auditada em 2026-12-28.
-- Executar via psql -v ON_ERROR_STOP=1 -f <arquivo>.

SELECT classificacao_abc_calculada AS classe, COUNT(*) AS insumos,
       SUM(total_lancamentos) AS lancamentos, ROUND(SUM(cmv_realizado_reais),2) AS cmv_realizado,
       ROUND(SUM(participacao_pct),4) AS participacao_pct
FROM analytics.vw_curva_abc GROUP BY 1 ORDER BY 1;
SELECT * FROM analytics.vw_curva_abc_divergencias ORDER BY id_consumo;
-- Resultado booleano com falha explicita.
INSERT INTO pg_temp.aceite_resultados (teste, ok, detalhe)
SELECT 'teste_curva_abc', COALESCE((COUNT(*) = 12 AND COUNT(DISTINCT nome_insumo) = 12
    AND SUM(total_lancamentos) = 8640
    AND COUNT(*) FILTER (WHERE classificacao_abc_calculada = 'A') = 6
    AND COUNT(*) FILTER (WHERE classificacao_abc_calculada = 'B') = 4
    AND COUNT(*) FILTER (WHERE classificacao_abc_calculada = 'C') = 2
    AND ROUND(SUM(cmv_realizado_reais),2) = 7587670.86
    AND ROUND(SUM(cmv_realizado_reais),2) = (SELECT ROUND(SUM(cmv_realizado_reais)::numeric,2) FROM silver_v2.consumo_cmv)
    AND ROUND(SUM(participacao_pct),8) = 100 AND ROUND(MAX(acumulado_pct),8) = 100), false), 'Grao, classes, CMV e reconciliacao com Silver'
FROM analytics.vw_curva_abc;
INSERT INTO pg_temp.aceite_resultados (teste, ok, detalhe)
SELECT 'teste_divergencias', COALESCE((COUNT(*) = 3 AND COUNT(DISTINCT id_consumo) = 3
    AND COUNT(*) FILTER (WHERE id_consumo IN (511,1641,3981)) = 3
    AND ROUND(SUM(cmv_realizado_reais)::numeric,2) = 4449.70), false), 'Tres divergencias e valores esperados'
FROM analytics.vw_curva_abc_divergencias;
