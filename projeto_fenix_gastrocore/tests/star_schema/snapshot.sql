-- Fenix GastroCore | Impressao digital de todas as tabelas (bronze, silver, analytics)
-- Por tabela: contagem + md5 de todas as linhas ordenadas.
-- Colunas tecnicas iniciadas por "_" (ex.: _loaded_at) ficam fora, pois mudam a cada carga.
SELECT format(
  $q$SELECT %L, count(*), md5(coalesce(string_agg(r, '|' ORDER BY r), '')) FROM (SELECT (SELECT jsonb_object_agg(k, v) FROM jsonb_each(to_jsonb(t)) AS e(k, v) WHERE left(k, 1) <> '_')::text AS r FROM %I.%I t) s$q$,
  schemaname || '.' || tablename, schemaname, tablename)
FROM pg_tables
WHERE schemaname IN ('bronze', 'silver', 'analytics')
ORDER BY schemaname, tablename
\gexec
