-- Pacote 02 | Instalacao e aceite das seis views DA1.
-- Executar com psql -v ON_ERROR_STOP=1 -f este_arquivo.
\set ON_ERROR_STOP on

BEGIN;

CREATE SCHEMA IF NOT EXISTS analytics;

CREATE TEMP TABLE aceite_resultados (
    teste text PRIMARY KEY,
    ok boolean NOT NULL,
    detalhe text NOT NULL
) ON COMMIT DROP;

\ir vw_curva_abc.sql
\ir vw_previsao_sazonal.sql
\ir vw_estoque_utilizavel.sql
\ir vw_depara_insumos.sql
\ir vw_previsao_estoque_integrada.sql

\ir test_vw_curva_abc.sql
\ir test_s3_08_previsao_sazonal.sql
\ir test_previsao_estoque_integrada.sql

SELECT teste, ok, detalhe
FROM pg_temp.aceite_resultados
ORDER BY teste;

DO $aceite$
DECLARE
    total integer;
    falhas integer;
    nomes text;
BEGIN
    SELECT count(*),
           count(*) FILTER (WHERE NOT ok),
           string_agg(teste, ', ' ORDER BY teste)
               FILTER (WHERE NOT ok)
    INTO total, falhas, nomes
    FROM pg_temp.aceite_resultados;

    IF total <> 13 OR falhas <> 0 THEN
        RAISE EXCEPTION
            'ACEITE REPROVADO: total=%, falhas=%, testes=%',
            total, falhas, nomes;
    END IF;

    RAISE NOTICE
        'ACEITE APROVADO: 13 de 13 verificacoes';
END
$aceite$;

COMMIT;
