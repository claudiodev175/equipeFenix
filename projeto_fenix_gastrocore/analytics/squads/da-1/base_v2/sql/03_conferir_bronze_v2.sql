\set ON_ERROR_STOP on
-- Conferencia so leitura: contagem por tabela x contagem esperada (schema.json v2.2.0).
SELECT t.tabela, t.esperado, t.carregado, CASE WHEN t.esperado=t.carregado THEN 'OK' ELSE 'DIVERGENTE' END AS resultado FROM (
SELECT 'filiais_pe' AS tabela, 5 AS esperado, (SELECT count(*) FROM bronze_v2.filiais_pe) AS carregado
 UNION ALL SELECT 'consumo_cmv' AS tabela, 8644 AS esperado, (SELECT count(*) FROM bronze_v2.consumo_cmv) AS carregado
 UNION ALL SELECT 'desperdicio_rdc216' AS tabela, 4864 AS esperado, (SELECT count(*) FROM bronze_v2.desperdicio_rdc216) AS carregado
 UNION ALL SELECT 'processamento_proteinas' AS tabela, 438 AS esperado, (SELECT count(*) FROM bronze_v2.processamento_proteinas) AS carregado
 UNION ALL SELECT 'requisicoes_compras' AS tabela, 438 AS esperado, (SELECT count(*) FROM bronze_v2.requisicoes_compras) AS carregado
 UNION ALL SELECT 'cardapios_faturamento' AS tabela, 2162 AS esperado, (SELECT count(*) FROM bronze_v2.cardapios_faturamento) AS carregado
 UNION ALL SELECT 'estoque_lotes' AS tabela, 130 AS esperado, (SELECT count(*) FROM bronze_v2.estoque_lotes) AS carregado
 UNION ALL SELECT 'termometria_rdc216' AS tabela, 4143 AS esperado, (SELECT count(*) FROM bronze_v2.termometria_rdc216) AS carregado
) t ORDER BY 1;
