-- FENIX GASTROCORE | S3-07 | Issue #30
-- Reconstituicao versionavel da instalacao local validada (base v2).
-- Executar SOMENTE quando a view ainda nao existir e com autorizacao.
-- As contagens de aceite abaixo correspondem ao snapshot validado em 01/01/2027.
-- Nao usar CREATE OR REPLACE, DROP, CASCADE ou alterar outras estruturas.
\set ON_ERROR_STOP on
BEGIN;

CREATE VIEW analytics.vw_anomalias_zscore AS
WITH parametros AS (
    SELECT 30::integer AS n_minimo, 2.0::numeric AS limite_z
),
base AS (
    -- CMV: fonte Gold v2
    SELECT
        'CMV'::text AS metrica,
        '%'::text AS unidade_medida,
        tempo_sk,
        unidade_sk,
        id_filial,
        nome_filial,
        data_competencia AS data_referencia,
        NULLIF(BTRIM(categoria_insumo), '') AS categoria,
        NULLIF(BTRIM(nome_insumo), '') AS nome_item,
        NULL::text AS turno,
        NULL::text AS lote,
        linhas_origem::bigint,
        desvio_cmv_percentual::numeric AS valor_observado
    FROM analytics.vw_cmv_desvio

    UNION ALL

    -- Resto-ingesta: fonte Gold v2
    SELECT
        'RESTO_INGESTA', 'g/PAX', tempo_sk, unidade_sk, id_filial,
        nome_filial, data_registro, NULL::text, NULL::text,
        NULLIF(BTRIM(turno), ''), NULL::text, linhas_origem::bigint,
        resto_ingesta_g_pax::numeric
    FROM analytics.vw_rdc216_desperdicio
    WHERE tipo_descarte = 'Resto Ingesta (Descarte Prato)'

    UNION ALL

    -- Perda de proteinas: fonte Silver v2
    SELECT
        'PERDA_PROTEINA', '%', t.tempo_sk, u.unidade_sk, p.id_filial,
        COALESCE(u.nome_unidade, p.nome_filial), p.data_processamento,
        NULLIF(BTRIM(p.tipo_proteina), ''),
        NULLIF(BTRIM(p.nome_proteina), ''),
        NULLIF(BTRIM(p.turno), ''), p.lote, 1::bigint,
        CASE
            WHEN p.peso_bruto_kg > 0
             AND p.perda_total_kg BETWEEN 0 AND p.peso_bruto_kg
            THEN 100.0 * p.perda_total_kg / p.peso_bruto_kg
            ELSE NULL
        END
    FROM silver_v2.processamento_proteinas p
    LEFT JOIN analytics.dim_tempo t ON t.data = p.data_processamento
    LEFT JOIN analytics.dim_unidade u ON u.id_filial = p.id_filial
),
grupos AS (
    SELECT b.*,
        CASE metrica
            WHEN 'CMV' THEN 'CATEGORIA_INSUMO'
            WHEN 'RESTO_INGESTA' THEN 'FILIAL_TURNO'
            WHEN 'PERDA_PROTEINA' THEN 'TIPO_NOME_PROTEINA'
        END AS nivel_grupo,
        CASE
            WHEN metrica IN ('CMV', 'PERDA_PROTEINA')
             AND categoria IS NOT NULL AND nome_item IS NOT NULL
            THEN jsonb_build_array(categoria, nome_item)::text
            WHEN metrica = 'RESTO_INGESTA'
             AND id_filial IS NOT NULL AND turno IS NOT NULL
            THEN jsonb_build_array(id_filial, turno)::text
            ELSE NULL
        END AS grupo_chave
    FROM base b
),
elegibilidade AS (
    SELECT g.*,
        (grupo_chave IS NOT NULL
         AND tempo_sk IS NOT NULL
         AND unidade_sk IS NOT NULL
         AND valor_observado IS NOT NULL) AS elegivel
    FROM grupos g
),
estatisticas AS (
    SELECT metrica, grupo_chave,
        COUNT(*) AS n_grupo,
        AVG(valor_observado) AS media_grupo,
        STDDEV_SAMP(valor_observado) AS dp_grupo,
        MIN(data_referencia) AS inicio_referencia,
        MAX(data_referencia) AS fim_referencia
    FROM elegibilidade
    WHERE elegivel
    GROUP BY metrica, grupo_chave
),
calculo AS (
    SELECT e.*,
        COALESCE(s.n_grupo, 0) AS n_grupo,
        s.media_grupo,
        s.dp_grupo,
        s.inicio_referencia,
        s.fim_referencia,
        p.n_minimo,
        p.limite_z,
        CASE
            WHEN e.elegivel AND s.n_grupo >= p.n_minimo AND s.dp_grupo > 0
            THEN (e.valor_observado - s.media_grupo) / s.dp_grupo
            ELSE NULL
        END AS zscore
    FROM elegibilidade e
    LEFT JOIN estatisticas s
        ON s.metrica = e.metrica AND s.grupo_chave = e.grupo_chave
    CROSS JOIN parametros p
)
SELECT c.*,
    CASE
        WHEN grupo_chave IS NULL THEN 'GRUPO_INVALIDO'
        WHEN tempo_sk IS NULL OR unidade_sk IS NULL THEN 'CHAVE_DIMENSIONAL_INVALIDA'
        WHEN valor_observado IS NULL THEN 'OBSERVACAO_INVALIDA'
        WHEN n_grupo < n_minimo THEN 'AMOSTRA_INSUFICIENTE'
        WHEN dp_grupo IS NULL OR dp_grupo = 0 THEN 'SEM_VARIABILIDADE'
        WHEN zscore > limite_z THEN 'ANOMALIA_Z'
        ELSE 'DENTRO_LIMITE_Z'
    END AS status_zscore,
    CASE WHEN zscore IS NULL THEN NULL ELSE zscore > limite_z END AS alerta_anomalia
FROM calculo c;

-- Protecao de aceite da instalacao original, para o snapshot validado.
DO $$
BEGIN
    IF EXISTS (
        WITH esperado AS (
            SELECT * FROM (VALUES
                ('CMV', 3600, 3600, 12),
                ('RESTO_INGESTA', 2158, 2152, 12),
                ('PERDA_PROTEINA', 436, 432, 11)
            ) AS e(metrica, total, avaliados, grupos)
        ),
        obtido AS (
            SELECT metrica, COUNT(*) AS total, COUNT(zscore) AS avaliados,
                   COUNT(DISTINCT grupo_chave) AS grupos
            FROM analytics.vw_anomalias_zscore GROUP BY metrica
        )
        SELECT 1 FROM esperado e FULL JOIN obtido o ON o.metrica = e.metrica
        WHERE e.total IS DISTINCT FROM o.total
           OR e.avaliados IS DISTINCT FROM o.avaliados
           OR e.grupos IS DISTINCT FROM o.grupos
    ) THEN RAISE EXCEPTION 'Contagens divergentes. Instalacao interrompida.';
    END IF;

    IF EXISTS (
        SELECT 1 FROM analytics.vw_anomalias_zscore
        WHERE alerta_anomalia IS DISTINCT FROM
            CASE WHEN zscore IS NULL THEN NULL ELSE zscore > limite_z END
    ) THEN RAISE EXCEPTION 'Classificacao Z-Score inconsistente.';
    END IF;

    RAISE NOTICE 'TESTES AUTOMATICOS APROVADOS';
END
$$;
COMMIT;
