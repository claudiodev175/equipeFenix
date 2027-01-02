\set ON_ERROR_STOP on
-- Foto SO LEITURA da v1 (schemas bronze, silver e analytics) para provar que a carga da v2 nao a alterou.
-- Rodar antes e depois e comparar com diff: as saidas tem que ser identicas. Nao cria nenhum objeto.
\pset format unaligned
\pset tuples_only on
SELECT 'schema|' || nspname FROM pg_namespace WHERE nspname IN ('bronze','silver','analytics','bronze_v2','silver_v2') AND nspname NOT LIKE '%_v2' ORDER BY 1;
SELECT 'view|' || table_schema || '.' || table_name FROM information_schema.views WHERE table_schema = 'analytics' ORDER BY 1;
SELECT format('SELECT %L || ''|'' || count(*) || ''|'' || coalesce(md5(string_agg(to_jsonb(t)::text, ''#'' ORDER BY to_jsonb(t)::text COLLATE "C")), ''vazia'') FROM %I.%I t',
              'tabela|' || table_schema || '.' || table_name, table_schema, table_name)
FROM information_schema.tables
WHERE table_schema IN ('bronze','silver') AND table_type = 'BASE TABLE'
ORDER BY table_schema, table_name
\gexec
