
BEGIN ISOLATION LEVEL REPEATABLE READ;

SET LOCAL lock_timeout = '10s';
SET LOCAL statement_timeout = '120s';

\echo === 1. VALIDAR PRE-REQUISITOS ===

DO $$
BEGIN
    IF to_regclass('analytics.vw_cmv_desvio') IS NOT NULL THEN
        RAISE EXCEPTION
            'vw_cmv_desvio ja existe. Sobrescrita bloqueada.';
    END IF;

    IF to_regclass('analytics.fato_cmv') IS NULL
       OR to_regclass('analytics.dim_unidade') IS NULL
       OR to_regclass('analytics.dim_tempo') IS NULL
       OR to_regclass('analytics.vw_curva_abc') IS NULL
    THEN
        RAISE EXCEPTION 'Pre-requisitos Gold ausentes.';
    END IF;

    IF (SELECT COUNT(*) FROM analytics.fato_cmv) <> 3600 THEN
        RAISE EXCEPTION 'Fato CMV diferente da base validada.';
    END IF;
END $$;

\echo === 2. CRIAR VIEW CMV DESVIO ===

CREATE VIEW analytics.vw_cmv_desvio AS
SELECT
    f.tempo_sk,
    f.unidade_sk,
    u.id_filial,
    u.codigo_erp_unidade,
    u.nome_unidade AS nome_filial,
    t.data AS data_competencia,
    t.ano,
    t.mes,
    t.competencia,
    t.trimestre,
    t.dia_semana_iso,
    f.nome_insumo,
    f.categoria_insumo,
    f.linhas_origem,
    f.qtd_prevista_kg,
    f.qtd_real_kg,
    f.cmv_orcado_reais,
    f.cmv_realizado_reais,

    f.cmv_realizado_reais -
        f.cmv_orcado_reais AS desvio_cmv_reais,

    CASE
        WHEN f.cmv_orcado_reais > 0
         AND f.cmv_realizado_reais IS NOT NULL
        THEN 100.0 * (
            f.cmv_realizado_reais -
            f.cmv_orcado_reais
        ) / f.cmv_orcado_reais
        ELSE NULL
    END AS desvio_cmv_percentual,

    CASE
        WHEN f.cmv_orcado_reais > 0
         AND f.cmv_realizado_reais IS NOT NULL
        THEN (
            f.cmv_realizado_reais -
            f.cmv_orcado_reais
        ) > f.cmv_orcado_reais * 0.10
        ELSE NULL
    END AS alerta_desvio_acima_10pct,

    CASE
        WHEN f.cmv_orcado_reais IS NULL
          OR f.cmv_orcado_reais <= 0
          OR f.cmv_realizado_reais IS NULL
        THEN 'SEM_BASE_COMPARAVEL'

        WHEN (
            f.cmv_realizado_reais -
            f.cmv_orcado_reais
        ) > f.cmv_orcado_reais * 0.10
        THEN 'ACIMA_LIMITE'

        ELSE 'DENTRO_LIMITE'
    END AS status_desvio,

    f.linhas_quantidade_sinalizada

FROM analytics.fato_cmv f

INNER JOIN analytics.dim_tempo t
    ON t.tempo_sk = f.tempo_sk

INNER JOIN analytics.dim_unidade u
    ON u.unidade_sk = f.unidade_sk;

\echo === 3. DOCUMENTAR VIEW ===

COMMENT ON VIEW analytics.vw_cmv_desvio IS
'Gold v2: CMV orcado, realizado e desvio por insumo, filial e data.
Valores brutos reconciliados. Alerta positivo superior a 10%.
Nao representa CMV sobre faturamento.';

COMMENT ON COLUMN
analytics.vw_cmv_desvio.desvio_cmv_percentual IS
'Percentual nao aditivo. Recalcular sobre as somas do contexto.';

COMMENT ON COLUMN
analytics.vw_cmv_desvio.alerta_desvio_acima_10pct IS
'TRUE para desvio positivo superior a 10%. NULL sem base comparavel.';

\echo === 4. RESULTADO FINANCEIRO GLOBAL ===

SELECT
    COUNT(*) AS grupos_cmv,
    SUM(linhas_origem) AS linhas_origem,
    COUNT(DISTINCT id_filial) AS filiais,
    COUNT(DISTINCT nome_insumo) AS insumos,
    SUM(cmv_orcado_reais) AS orcado_reais,
    SUM(cmv_realizado_reais) AS realizado_reais,
    SUM(desvio_cmv_reais) AS desvio_reais,

    ROUND(
        100.0 * (
            SUM(cmv_realizado_reais) -
            SUM(cmv_orcado_reais)
        ) / NULLIF(SUM(cmv_orcado_reais), 0),
        4
    ) AS desvio_percentual_global,

    COUNT(*) FILTER (
        WHERE alerta_desvio_acima_10pct IS TRUE
    ) AS grupos_em_alerta,

    COUNT(*) FILTER (
        WHERE alerta_desvio_acima_10pct IS NULL
    ) AS grupos_sem_base_comparavel

FROM analytics.vw_cmv_desvio;

\echo === 5. RECONCILIACAO POR FILIAL ===

SELECT
    id_filial,
    nome_filial,
    COUNT(*) AS grupos_cmv,
    SUM(linhas_origem) AS linhas_origem,
    ROUND(SUM(cmv_orcado_reais), 2) AS orcado_reais,
    ROUND(SUM(cmv_realizado_reais), 2) AS realizado_reais,
    ROUND(SUM(desvio_cmv_reais), 2) AS desvio_reais,

    ROUND(
        100.0 * (
            SUM(cmv_realizado_reais) -
            SUM(cmv_orcado_reais)
        ) / NULLIF(SUM(cmv_orcado_reais), 0),
        4
    ) AS desvio_pct,

    COUNT(*) FILTER (
        WHERE alerta_desvio_acima_10pct IS TRUE
    ) AS alertas

FROM analytics.vw_cmv_desvio
GROUP BY id_filial, nome_filial
ORDER BY id_filial;

\echo === 6. RECONCILIACAO COM CURVA ABC ===

WITH cmv AS (
    SELECT
        nome_insumo,
        SUM(cmv_realizado_reais) AS valor_cmv
    FROM analytics.vw_cmv_desvio
    GROUP BY nome_insumo
),
abc AS (
    SELECT
        nome_insumo,
        SUM(cmv_realizado_reais) AS valor_abc
    FROM analytics.vw_curva_abc
    GROUP BY nome_insumo
)
SELECT
    COALESCE(c.nome_insumo, a.nome_insumo) AS insumo,
    c.valor_cmv,
    a.valor_abc,
    c.valor_cmv - a.valor_abc AS diferenca,
    CASE
        WHEN c.valor_cmv IS NOT NULL
         AND c.valor_cmv = a.valor_abc
        THEN 'OK'
        ELSE 'DIVERGENTE'
    END AS status
FROM cmv c
FULL JOIN abc a
    ON a.nome_insumo = c.nome_insumo
ORDER BY
    COALESCE(c.valor_cmv, a.valor_abc) DESC;

\echo === 7. TESTE INDEPENDENTE POR GRAO CONTRA SILVER V2 ===

CREATE TEMP TABLE divergencias_cmv
ON COMMIT DROP AS

WITH referencia AS (
    SELECT
        data_competencia,
        id_filial,
        nome_insumo,
        COUNT(*) AS linhas_origem,
        SUM(qtd_prevista_kg) AS qtd_prevista_kg,
        SUM(qtd_real_kg) AS qtd_real_kg,
        SUM(cmv_orcado_reais) AS cmv_orcado_reais,
        SUM(cmv_realizado_reais) AS cmv_realizado_reais
    FROM silver_v2.consumo_cmv
    GROUP BY
        data_competencia,
        id_filial,
        nome_insumo
),
view_atual AS (
    SELECT
        data_competencia,
        id_filial,
        nome_insumo,
        linhas_origem,
        qtd_prevista_kg,
        qtd_real_kg,
        cmv_orcado_reais,
        cmv_realizado_reais
    FROM analytics.vw_cmv_desvio
)
SELECT *
FROM (
    SELECT * FROM referencia
    EXCEPT ALL
    SELECT * FROM view_atual
) a

UNION ALL

SELECT *
FROM (
    SELECT * FROM view_atual
    EXCEPT ALL
    SELECT * FROM referencia
) b;

SELECT COUNT(*) AS divergencias_por_grao
FROM pg_temp.divergencias_cmv;

\echo === 8. TESTES AUTOMATIZADOS DE ACEITE ===

CREATE TEMP TABLE testes_cmv
ON COMMIT DROP AS

WITH v AS (
    SELECT * FROM analytics.vw_cmv_desvio
),
abc AS (
    SELECT
        nome_insumo,
        SUM(cmv_realizado_reais) AS valor
    FROM analytics.vw_curva_abc
    GROUP BY nome_insumo
),
cmv AS (
    SELECT
        nome_insumo,
        SUM(cmv_realizado_reais) AS valor
    FROM v
    GROUP BY nome_insumo
)
SELECT *
FROM (
    VALUES

    (
        '01 - Contagem de grupos',
        (SELECT COUNT(*) = 3600 FROM v)
    ),

    (
        '02 - Preservacao das linhas de origem',
        (SELECT SUM(linhas_origem) = 8640 FROM v)
    ),

    (
        '03 - Cinco filiais',
        (SELECT COUNT(DISTINCT id_filial) = 5 FROM v)
    ),

    (
        '04 - Doze insumos',
        (SELECT COUNT(DISTINCT nome_insumo) = 12 FROM v)
    ),

    (
        '05 - CMV orcado reconciliado',
        (SELECT SUM(cmv_orcado_reais) = 7045253.47 FROM v)
    ),

    (
        '06 - CMV realizado reconciliado',
        (SELECT SUM(cmv_realizado_reais) = 7587670.86 FROM v)
    ),

    (
        '07 - Desvio financeiro reconciliado',
        (SELECT SUM(desvio_cmv_reais) = 542417.39 FROM v)
    ),

    (
        '08 - Quantidade real reconciliada',
        (SELECT SUM(qtd_real_kg) = 466247.7 FROM v)
    ),

    (
        '09 - Grao unico',
        NOT EXISTS (
            SELECT 1
            FROM v
            GROUP BY id_filial, data_competencia, nome_insumo
            HAVING COUNT(*) > 1
        )
    ),

    (
        '10 - Formula do desvio em reais',
        NOT EXISTS (
            SELECT 1
            FROM v
            WHERE desvio_cmv_reais IS DISTINCT FROM
                (cmv_realizado_reais - cmv_orcado_reais)
        )
    ),

    (
        '11 - Formula percentual',
        NOT EXISTS (
            SELECT 1
            FROM v
            WHERE desvio_cmv_percentual IS DISTINCT FROM
                CASE
                    WHEN cmv_orcado_reais > 0
                     AND cmv_realizado_reais IS NOT NULL
                    THEN 100.0 * (
                        cmv_realizado_reais -
                        cmv_orcado_reais
                    ) / cmv_orcado_reais
                END
        )
    ),

    (
        '12 - Regra de alerta acima de 10%',
        NOT EXISTS (
            SELECT 1
            FROM v
            WHERE alerta_desvio_acima_10pct IS DISTINCT FROM
                CASE
                    WHEN cmv_orcado_reais > 0
                     AND cmv_realizado_reais IS NOT NULL
                    THEN cmv_realizado_reais >
                         cmv_orcado_reais * 1.10
                END
        )
    ),

    (
        '13 - Reconciliacao por insumo com ABC',
        NOT EXISTS (
            SELECT 1
            FROM cmv c
            FULL JOIN abc a USING (nome_insumo)
            WHERE c.valor IS NULL
               OR a.valor IS NULL
               OR c.valor IS DISTINCT FROM a.valor
        )
    ),

    (
        '14 - Reconciliacao integral por grao',
        NOT EXISTS (
            SELECT 1 FROM pg_temp.divergencias_cmv
        )
    ),

    (
        '15 - Tratamento sem base comparavel',
        NOT EXISTS (
            SELECT 1
            FROM v
            WHERE (
                cmv_orcado_reais IS NULL
                OR cmv_orcado_reais <= 0
                OR cmv_realizado_reais IS NULL
            )
            AND (
                desvio_cmv_percentual IS NOT NULL
                OR alerta_desvio_acima_10pct IS NOT NULL
                OR status_desvio <> 'SEM_BASE_COMPARAVEL'
            )
        )
    )

) AS testes(teste, aprovado);

SELECT
    teste,
    CASE
        WHEN aprovado IS TRUE THEN 'OK'
        ELSE 'FALHA'
    END AS status
FROM pg_temp.testes_cmv
ORDER BY teste;

SELECT
    COUNT(*) AS total_testes,
    COUNT(*) FILTER (
        WHERE aprovado IS TRUE
    ) AS aprovados,
    COUNT(*) FILTER (
        WHERE aprovado IS NOT TRUE
    ) AS falhas
FROM pg_temp.testes_cmv;

\echo === 9. BLOQUEAR COMMIT SE HOUVER FALHAS ===

DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM pg_temp.testes_cmv
        WHERE aprovado IS NOT TRUE
    ) THEN
        RAISE EXCEPTION
            'Falha nos testes. Instalacao da view cancelada.';
    END IF;
END $$;

COMMIT;

\echo [OK] vw_cmv_desvio instalada.
\echo [OK] Quinze testes automatizados aprovados.
\echo [OK] Reconciliacao com Silver v2 e Curva ABC concluida.

