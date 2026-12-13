-- Fenix GastroCore | Validacao tecnica do dicionario de dados contra a Silver (PostgreSQL)
-- Executar no banco de TESTE, depois do silver.py --apply.
-- Pre-requisito: dicionario carregado em dq.dicionario (ver validacao_dicionario_dados.md).
-- Niveis: 1 estrutura | 2 tipo | 3 perfil (nulos %, distintos, minimo, maximo)

\echo '=== Nivel 1: estrutura (vazio = identica)'
SELECT coalesce(d.tabela, replace(replace(c.table_name,'gastrocore_',''),'_silver','')) AS tabela,
       coalesce(d.coluna, c.column_name) AS coluna,
       CASE WHEN c.column_name IS NULL THEN 'SO_NO_DICIONARIO' ELSE 'SO_NA_SILVER' END AS situacao
FROM dq.dicionario d
FULL JOIN information_schema.columns c
  ON c.table_schema = 'silver' AND c.table_name = 'gastrocore_' || d.tabela || '_silver' AND c.column_name = d.coluna
WHERE (d.coluna IS NULL AND c.table_schema = 'silver') OR (c.column_name IS NULL AND d.coluna IS NOT NULL)
ORDER BY 1, 2;

\echo '=== Nivel 2: tipo (vazio = nenhuma divergencia)'
SELECT e.tabela, e.coluna, e.tipo_inferido AS no_dicionario, c.data_type AS na_silver
FROM (SELECT *, CASE tipo_inferido WHEN 'texto' THEN 'text' WHEN 'decimal' THEN 'double precision'
                     WHEN 'inteiro' THEN 'bigint' WHEN 'data' THEN 'date' ELSE '?' END AS esp FROM dq.dicionario) e
JOIN information_schema.columns c
  ON c.table_schema = 'silver' AND c.table_name = 'gastrocore_' || e.tabela || '_silver' AND c.column_name = e.coluna
WHERE e.esp <> c.data_type
ORDER BY 1, 2;

\echo '=== Nivel 3: perfil'
DROP TABLE IF EXISTS dq.perfil_silver;
CREATE TABLE dq.perfil_silver (tabela text, coluna text, linhas bigint, nulos bigint, distintos bigint, minimo text, maximo text);
SELECT format(
  $q$INSERT INTO dq.perfil_silver SELECT %L, %L, count(*), count(*) - count(%I), count(DISTINCT %I), %s, %s FROM silver.%I$q$,
  d.tabela, d.coluna, d.coluna, d.coluna,
  CASE WHEN d.tipo_inferido = 'texto' THEN 'NULL' ELSE format('min(%I)::text', d.coluna) END,
  CASE WHEN d.tipo_inferido = 'texto' THEN 'NULL' ELSE format('max(%I)::text', d.coluna) END,
  'gastrocore_' || d.tabela || '_silver')
FROM dq.dicionario d
\gexec
\echo '--- Resumo: perfil documentado x perfil real (74 colunas x 4 medidas)'
WITH cmp AS (
  SELECT d.tabela, d.coluna, d.tipo_inferido,
         d.nulos_pct::numeric AS nulos_doc, round(100.0 * p.nulos / NULLIF(p.linhas, 0), 1) AS nulos_real,
         d.distintos::bigint AS dist_doc, p.distintos AS dist_real,
         NULLIF(d.minimo, '') AS min_doc, p.minimo AS min_real,
         NULLIF(d.maximo, '') AS max_doc, p.maximo AS max_real
  FROM dq.dicionario d JOIN dq.perfil_silver p USING (tabela, coluna)
), avaliado AS (
  SELECT *,
    (round(nulos_doc, 1) = nulos_real) AS ok_nulos,
    (dist_doc = dist_real) AS ok_dist,
    CASE WHEN tipo_inferido IN ('inteiro', 'decimal') THEN min_doc::numeric IS NOT DISTINCT FROM min_real::numeric
         WHEN tipo_inferido = 'data' THEN min_doc::date IS NOT DISTINCT FROM min_real::date
         ELSE true END AS ok_min,
    CASE WHEN tipo_inferido IN ('inteiro', 'decimal') THEN max_doc::numeric IS NOT DISTINCT FROM max_real::numeric
         WHEN tipo_inferido = 'data' THEN max_doc::date IS NOT DISTINCT FROM max_real::date
         ELSE true END AS ok_max
  FROM cmp
)
SELECT count(*) AS colunas,
       count(*) FILTER (WHERE ok_nulos) AS nulos_ok,
       count(*) FILTER (WHERE ok_dist)  AS distintos_ok,
       count(*) FILTER (WHERE ok_min)   AS minimo_ok,
       count(*) FILTER (WHERE ok_max)   AS maximo_ok,
       count(*) FILTER (WHERE ok_nulos AND ok_dist AND ok_min AND ok_max) AS colunas_100pct
FROM avaliado;
\echo '--- Divergencias (vazio = perfil identico)'
WITH cmp AS (
  SELECT d.tabela, d.coluna, d.tipo_inferido,
         d.nulos_pct::numeric AS nulos_doc, round(100.0 * p.nulos / NULLIF(p.linhas, 0), 1) AS nulos_real,
         d.distintos::bigint AS dist_doc, p.distintos AS dist_real,
         NULLIF(d.minimo, '') AS min_doc, p.minimo AS min_real,
         NULLIF(d.maximo, '') AS max_doc, p.maximo AS max_real
  FROM dq.dicionario d JOIN dq.perfil_silver p USING (tabela, coluna)
)
SELECT tabela, coluna,
       nulos_doc || ' / ' || nulos_real AS "nulos% doc/real",
       dist_doc || ' / ' || dist_real   AS "distintos doc/real",
       coalesce(min_doc, '-') || ' / ' || coalesce(min_real, '-') AS "min doc/real",
       coalesce(max_doc, '-') || ' / ' || coalesce(max_real, '-') AS "max doc/real"
FROM cmp
WHERE round(nulos_doc, 1) <> nulos_real OR dist_doc <> dist_real
   OR (tipo_inferido IN ('inteiro', 'decimal') AND (min_doc::numeric IS DISTINCT FROM min_real::numeric OR max_doc::numeric IS DISTINCT FROM max_real::numeric))
   OR (tipo_inferido = 'data' AND (min_doc::date IS DISTINCT FROM min_real::date OR max_doc::date IS DISTINCT FROM max_real::date))
ORDER BY 1, 2;
