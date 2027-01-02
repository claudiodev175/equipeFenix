-- FENIX GASTROCORE | S3-07 | Testes de regressao do snapshot validado
-- Consulta exclusivamente de leitura; nao reinstala ou altera a view.
-- Este arquivo consolida verificacoes e evidencias da sessao local.
-- As contagens fixas sao especificas do snapshot de 01/01/2027, nao metas futuras.
\set ON_ERROR_STOP on
BEGIN READ ONLY;

\echo '=== 01 - EXISTENCIA, CONTAGENS E COERENCIA ==='
DO $$
BEGIN
    IF to_regclass('analytics.vw_anomalias_zscore') IS NULL THEN
        RAISE EXCEPTION 'View Z-Score nao encontrada.';
    END IF;

    IF EXISTS (
        WITH esperado AS (
            SELECT * FROM (VALUES
                ('CMV', 3600, 3600, 3600, 59, 3541, 0, 12),
                ('RESTO_INGESTA', 2158, 2158, 2152, 35, 2117, 6, 12),
                ('PERDA_PROTEINA', 436, 436, 432, 20, 412, 4, 11)
            ) AS e(metrica, total, dp_preenchido, avaliados, anomalias, dentro, nao_avaliados, grupos)
        ),
        obtido AS (
            SELECT metrica,
                COUNT(*) AS total,
                COUNT(dp_grupo) AS dp_preenchido,
                COUNT(zscore) AS avaliados,
                COUNT(*) FILTER (WHERE alerta_anomalia IS TRUE) AS anomalias,
                COUNT(*) FILTER (WHERE status_zscore = 'DENTRO_LIMITE_Z') AS dentro,
                COUNT(*) FILTER (WHERE zscore IS NULL) AS nao_avaliados,
                COUNT(DISTINCT grupo_chave) AS grupos
            FROM analytics.vw_anomalias_zscore GROUP BY metrica
        )
        SELECT 1 FROM esperado e FULL JOIN obtido o ON e.metrica = o.metrica
        WHERE e.total IS DISTINCT FROM o.total
           OR e.dp_preenchido IS DISTINCT FROM o.dp_preenchido
           OR e.avaliados IS DISTINCT FROM o.avaliados
           OR e.anomalias IS DISTINCT FROM o.anomalias
           OR e.dentro IS DISTINCT FROM o.dentro
           OR e.nao_avaliados IS DISTINCT FROM o.nao_avaliados
           OR e.grupos IS DISTINCT FROM o.grupos
    ) THEN RAISE EXCEPTION 'Divergencia nas contagens do snapshot validado.';
    END IF;

    IF EXISTS (
        SELECT 1 FROM analytics.vw_anomalias_zscore
        WHERE n_minimo IS DISTINCT FROM 30
           OR limite_z IS DISTINCT FROM 2.0::numeric
           OR alerta_anomalia IS DISTINCT FROM
              CASE WHEN zscore IS NULL THEN NULL ELSE zscore > limite_z END
           OR (zscore IS NOT NULL AND NOT elegivel)
           OR (zscore IS NOT NULL AND (n_grupo < n_minimo OR dp_grupo <= 0 OR dp_grupo IS NULL))
           OR (zscore IS NOT NULL AND ABS(zscore - ((valor_observado - media_grupo) / NULLIF(dp_grupo, 0))) > 0.000001)
           OR (zscore IS NULL AND status_zscore IN ('ANOMALIA_Z', 'DENTRO_LIMITE_Z'))
           OR (zscore IS NOT NULL AND status_zscore IS DISTINCT FROM
              CASE WHEN zscore > limite_z THEN 'ANOMALIA_Z' ELSE 'DENTRO_LIMITE_Z' END)
    ) THEN RAISE EXCEPTION 'Inconsistencia nos parametros, calculo, elegibilidade ou classificacao.';
    END IF;

    RAISE NOTICE 'CONTAGENS E COERENCIA APROVADAS';
END
$$;

\echo '=== 02 - RESUMO POR METRICA ==='
SELECT metrica, COUNT(*) AS total, COUNT(dp_grupo) AS dp_preenchido,
    COUNT(zscore) AS avaliados,
    COUNT(*) FILTER (WHERE alerta_anomalia IS TRUE) AS anomalias,
    COUNT(*) FILTER (WHERE status_zscore = 'DENTRO_LIMITE_Z') AS dentro_limite,
    COUNT(*) FILTER (WHERE zscore IS NULL) AS nao_avaliados,
    ROUND(100.0 * COUNT(*) FILTER (WHERE alerta_anomalia IS TRUE) / NULLIF(COUNT(zscore),0), 6) AS taxa_anomalias_pct
FROM analytics.vw_anomalias_zscore GROUP BY metrica ORDER BY metrica;

\echo '=== 03 - AMOSTRA PARA CONFERENCIA DO CALCULO ==='
SELECT DISTINCT ON (metrica) metrica, grupo_chave, id_filial, data_referencia, n_grupo,
    ROUND(valor_observado, 6) AS valor,
    ROUND(media_grupo, 6) AS media,
    ROUND(dp_grupo, 6) AS desvio_padrao,
    ROUND(zscore, 6) AS zscore,
    ROUND((valor_observado - media_grupo) / NULLIF(dp_grupo, 0), 6) AS z_recalculado,
    status_zscore
FROM analytics.vw_anomalias_zscore WHERE zscore IS NOT NULL
ORDER BY metrica, zscore DESC, data_referencia, id_filial;

-- Reproducao SQL dos tres recortes validados no Power BI; contagens e
-- maximos de Z esperados foram obtidos na sessao e documentados.
\echo '=== 04 - REGRESSAO DOS RECORTES DIMENSIONAIS ==='
DO $$
BEGIN
    IF EXISTS (
        WITH casos(metrica, id_filial, data_referencia, total_esperado, anomalias_esperadas, z_esperado) AS (
            VALUES
                ('CMV', 1, DATE '2026-08-02', 4, 1, 2.462035::numeric),
                ('PERDA_PROTEINA', 1, DATE '2026-08-25', 1, 1, 2.672317::numeric),
                ('RESTO_INGESTA', 1, DATE '2026-09-22', 2, 1, 4.669194::numeric)
        )
        SELECT 1 FROM casos c
        CROSS JOIN LATERAL (
            SELECT COUNT(*) AS total, COUNT(zscore) AS avaliados,
                   COUNT(*) FILTER (WHERE alerta_anomalia IS TRUE) AS anomalias,
                   MAX(zscore) AS z_maximo
            FROM analytics.vw_anomalias_zscore v
            WHERE v.metrica = c.metrica AND v.id_filial = c.id_filial
              AND v.data_referencia = c.data_referencia
        ) o
        WHERE o.total IS DISTINCT FROM c.total_esperado
           OR o.avaliados IS DISTINCT FROM c.total_esperado
           OR o.anomalias IS DISTINCT FROM c.anomalias_esperadas
           OR o.z_maximo IS NULL
           OR ABS(o.z_maximo - c.z_esperado) >= 0.000001
    ) THEN RAISE EXCEPTION 'Divergencia nos recortes de validacao.';
    END IF;
    RAISE NOTICE 'RECORTES APROVADOS';
END
$$;

COMMIT;
