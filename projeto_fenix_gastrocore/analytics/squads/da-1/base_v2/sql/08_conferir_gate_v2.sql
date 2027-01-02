\set ON_ERROR_STOP on
-- Conferencia so leitura do Gate v2: ocorrencias por regra e severidade + impressao digital (para o teste de idempotencia).
SELECT regra, severidade, count(*) AS ocorrencias
FROM silver_v2.quality_issues GROUP BY 1, 2 ORDER BY 2, 1;
SELECT severidade, count(*) AS ocorrencias FROM silver_v2.quality_issues GROUP BY 1
UNION ALL SELECT 'TOTAL', count(*) FROM silver_v2.quality_issues ORDER BY 1;
SELECT md5(string_agg(concat_ws('|', tabela, id_registro, regra, severidade, coluna, valor, detalhe), '#'
       ORDER BY concat_ws('|', tabela, id_registro, regra, severidade, coluna, valor, detalhe) COLLATE "C")) AS impressao_gate
FROM silver_v2.quality_issues;
