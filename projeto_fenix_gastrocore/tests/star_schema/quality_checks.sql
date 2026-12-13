-- Fenix GastroCore | Testes de integridade do Star Schema (analytics)
-- Uma linha por teste: secao | teste | status | detalhe
-- status: OK | FALHA | SEM_DADOS (fato vazio: teste nao conclusivo) | OK_SEM_GOLD
WITH
fk AS (
  SELECT 'fato_cmv' AS fato, 'tempo_sk -> dim_tempo' AS rel,
         (SELECT count(*) FROM analytics.fato_cmv) AS n,
         (SELECT count(*) FROM analytics.fato_cmv f LEFT JOIN analytics.dim_tempo d ON d.tempo_sk = f.tempo_sk WHERE d.tempo_sk IS NULL) AS orfas
  UNION ALL SELECT 'fato_cmv', 'unidade_sk -> dim_unidade',
         (SELECT count(*) FROM analytics.fato_cmv),
         (SELECT count(*) FROM analytics.fato_cmv f LEFT JOIN analytics.dim_unidade d ON d.unidade_sk = f.unidade_sk WHERE d.unidade_sk IS NULL)
  UNION ALL SELECT 'fato_desperdicio', 'tempo_sk -> dim_tempo',
         (SELECT count(*) FROM analytics.fato_desperdicio),
         (SELECT count(*) FROM analytics.fato_desperdicio f LEFT JOIN analytics.dim_tempo d ON d.tempo_sk = f.tempo_sk WHERE d.tempo_sk IS NULL)
  UNION ALL SELECT 'fato_desperdicio', 'unidade_sk -> dim_unidade',
         (SELECT count(*) FROM analytics.fato_desperdicio),
         (SELECT count(*) FROM analytics.fato_desperdicio f LEFT JOIN analytics.dim_unidade d ON d.unidade_sk = f.unidade_sk WHERE d.unidade_sk IS NULL)
  UNION ALL SELECT 'fato_termometria', 'tempo_sk -> dim_tempo',
         (SELECT count(*) FROM analytics.fato_termometria),
         (SELECT count(*) FROM analytics.fato_termometria f LEFT JOIN analytics.dim_tempo d ON d.tempo_sk = f.tempo_sk WHERE d.tempo_sk IS NULL)
  UNION ALL SELECT 'fato_termometria', 'unidade_sk -> dim_unidade',
         (SELECT count(*) FROM analytics.fato_termometria),
         (SELECT count(*) FROM analytics.fato_termometria f LEFT JOIN analytics.dim_unidade d ON d.unidade_sk = f.unidade_sk WHERE d.unidade_sk IS NULL)
  UNION ALL SELECT 'fato_kardex', 'tempo_sk -> dim_tempo',
         (SELECT count(*) FROM analytics.fato_kardex),
         (SELECT count(*) FROM analytics.fato_kardex f LEFT JOIN analytics.dim_tempo d ON d.tempo_sk = f.tempo_sk WHERE d.tempo_sk IS NULL)
  UNION ALL SELECT 'fato_kardex', 'unidade_sk -> dim_unidade',
         (SELECT count(*) FROM analytics.fato_kardex),
         (SELECT count(*) FROM analytics.fato_kardex f LEFT JOIN analytics.dim_unidade d ON d.unidade_sk = f.unidade_sk WHERE d.unidade_sk IS NULL)
),
grao AS (
  SELECT 'fato_cmv' AS fato, 'tempo_sk+unidade_sk+nome_insumo' AS chave,
         (SELECT count(*) FROM analytics.fato_cmv) AS n,
         (SELECT count(*) FROM (SELECT 1 FROM analytics.fato_cmv GROUP BY tempo_sk, unidade_sk, nome_insumo HAVING count(*) > 1) x) AS dup
  UNION ALL SELECT 'fato_desperdicio', 'origem_registro+id_registro_origem',
         (SELECT count(*) FROM analytics.fato_desperdicio),
         (SELECT count(*) FROM (SELECT 1 FROM analytics.fato_desperdicio GROUP BY origem_registro, id_registro_origem HAVING count(*) > 1) x)
  UNION ALL SELECT 'fato_termometria', 'origem_registro+id_registro_origem',
         (SELECT count(*) FROM analytics.fato_termometria),
         (SELECT count(*) FROM (SELECT 1 FROM analytics.fato_termometria GROUP BY origem_registro, id_registro_origem HAVING count(*) > 1) x)
  UNION ALL SELECT 'fato_kardex', 'movimento_id',
         (SELECT count(*) FROM analytics.fato_kardex),
         (SELECT count(*) FROM (SELECT 1 FROM analytics.fato_kardex GROUP BY movimento_id HAVING count(*) > 1) x)
),
rec AS (
  SELECT 'CMV' AS ds, 'linhas' AS medida,
         (SELECT count(*)::numeric FROM bronze.consumo_cmv) AS b,
         (SELECT count(*)::numeric FROM silver.gastrocore_consumo_cmv_silver) AS s,
         (SELECT count(*)::numeric FROM analytics.fato_cmv) AS g
  UNION ALL SELECT 'CMV', 'soma cmv_realizado_reais',
         (SELECT sum(NULLIF(trim(cmv_realizado_reais), '')::numeric) FROM bronze.consumo_cmv),
         (SELECT sum(cmv_realizado_reais::numeric) FROM silver.gastrocore_consumo_cmv_silver),
         (SELECT sum(cmv_realizado_reais) FROM analytics.fato_cmv)
  UNION ALL SELECT 'CMV', 'soma cmv_orcado_reais',
         (SELECT sum(NULLIF(trim(cmv_orcado_reais), '')::numeric) FROM bronze.consumo_cmv),
         (SELECT sum(cmv_orcado_reais::numeric) FROM silver.gastrocore_consumo_cmv_silver),
         (SELECT sum(cmv_orcado_reais) FROM analytics.fato_cmv)
  UNION ALL SELECT 'CMV', 'soma qtd_real_kg',
         (SELECT sum(NULLIF(trim(qtd_real_kg), '')::numeric) FROM bronze.consumo_cmv),
         (SELECT sum(qtd_real_kg::numeric) FROM silver.gastrocore_consumo_cmv_silver),
         (SELECT sum(qtd_real_kg) FROM analytics.fato_cmv)
  UNION ALL SELECT 'DESPERDICIO', 'linhas',
         (SELECT count(*)::numeric FROM bronze.desperdicio_rdc216),
         (SELECT count(*)::numeric FROM silver.gastrocore_desperdicio_rdc216_silver),
         (SELECT count(*)::numeric FROM analytics.fato_desperdicio WHERE origem_registro = 'desperdicio_rdc216')
  UNION ALL SELECT 'DESPERDICIO', 'soma peso_kg',
         (SELECT sum(NULLIF(trim(peso_kg), '')::numeric) FROM bronze.desperdicio_rdc216),
         (SELECT sum(peso_kg::numeric) FROM silver.gastrocore_desperdicio_rdc216_silver),
         (SELECT sum(peso_kg) FROM analytics.fato_desperdicio WHERE origem_registro = 'desperdicio_rdc216')
  UNION ALL SELECT 'DESPERDICIO', 'soma custo_estimado_reais',
         (SELECT sum(NULLIF(trim(custo_estimado_reais), '')::numeric) FROM bronze.desperdicio_rdc216),
         (SELECT sum(custo_estimado_reais::numeric) FROM silver.gastrocore_desperdicio_rdc216_silver),
         (SELECT sum(custo_estimado_reais) FROM analytics.fato_desperdicio WHERE origem_registro = 'desperdicio_rdc216')
  UNION ALL SELECT 'FILIAIS', 'linhas',
         (SELECT count(*)::numeric FROM bronze.filiais_pe),
         (SELECT count(*)::numeric FROM silver.gastrocore_filiais_pe_silver), NULL
  UNION ALL SELECT 'PROTEINAS', 'linhas',
         (SELECT count(*)::numeric FROM bronze.processamento_proteinas),
         (SELECT count(*)::numeric FROM silver.gastrocore_processamento_proteinas_silver), NULL
  UNION ALL SELECT 'COMPRAS', 'linhas',
         (SELECT count(*)::numeric FROM bronze.requisicoes_compras),
         (SELECT count(*)::numeric FROM silver.gastrocore_requisicoes_compras_silver), NULL
)
SELECT '1_FK_ORFA' AS secao, fato || '.' || rel AS teste,
       CASE WHEN n = 0 THEN 'SEM_DADOS' WHEN orfas = 0 THEN 'OK' ELSE 'FALHA' END AS status,
       orfas || ' orfas em ' || n || ' linhas' AS detalhe
FROM fk
UNION ALL
SELECT '1_FK_ORFA', 'constraints FK do schema analytics validadas',
       CASE WHEN count(*) > 0 AND count(*) FILTER (WHERE NOT convalidated) = 0 THEN 'OK' ELSE 'FALHA' END,
       count(*) || ' FKs; ' || count(*) FILTER (WHERE NOT convalidated) || ' nao validadas'
FROM pg_constraint WHERE contype = 'f' AND connamespace = 'analytics'::regnamespace
UNION ALL
SELECT '2_GRAO_UNICO', fato || ' (' || chave || ')',
       CASE WHEN n = 0 THEN 'SEM_DADOS' WHEN dup = 0 THEN 'OK' ELSE 'FALHA' END,
       dup || ' chaves repetidas em ' || n || ' linhas'
FROM grao
UNION ALL
SELECT '3_RECONCILIACAO', ds || ' - ' || medida,
       CASE WHEN g IS NULL AND b IS NOT DISTINCT FROM s THEN 'OK_SEM_GOLD'
            WHEN b IS NOT DISTINCT FROM s AND s IS NOT DISTINCT FROM g THEN 'OK'
            ELSE 'FALHA' END,
       'B=' || coalesce(b::text, 'nulo') || ' S=' || coalesce(s::text, 'nulo') || ' G=' || coalesce(g::text, 'n/a')
FROM rec
ORDER BY 1, 2;
