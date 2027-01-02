
BEGIN ISOLATION LEVEL REPEATABLE READ;

SET LOCAL lock_timeout = '10s';
SET LOCAL statement_timeout = '120s';

\echo === 1. VALIDACAO DOS PRE-REQUISITOS ===

DO $$
BEGIN
    IF to_regclass('analytics.vw_rdc216_termometria')
       IS NOT NULL THEN
        RAISE EXCEPTION
            'View ja existente. Sobrescrita bloqueada.';
    END IF;

    IF (SELECT COUNT(*)
        FROM analytics.fato_termometria) <> 4140
    THEN
        RAISE EXCEPTION
            'Fato termometria diferente da base validada.';
    END IF;
END $$;

\echo === 2. CRIAR VIEW TERMOMETRIA V2 ===

CREATE VIEW analytics.vw_rdc216_termometria AS

WITH regras AS (
    SELECT
        f.*,

        CASE
            WHEN cadeia_termica = 'frio'
             AND BTRIM(limite_referencia) = '<= 4.0 C'
            THEN 4.0::numeric

            WHEN cadeia_termica = 'frio'
             AND BTRIM(limite_referencia) = '<= 5.0 C'
            THEN 5.0::numeric

            WHEN cadeia_termica = 'quente'
             AND BTRIM(limite_referencia) = '>= 60.0 C'
            THEN 60.0::numeric

            WHEN cadeia_termica = 'quente'
             AND BTRIM(limite_referencia) = '>= 65.0 C'
            THEN 65.0::numeric

            ELSE NULL
        END AS limite_celsius

    FROM analytics.fato_termometria f
),

elegibilidade AS (
    SELECT
        r.*,

        CASE
            WHEN temperatura_celsius IS NULL
            THEN 'TEMPERATURA_AUSENTE'

            WHEN temperatura_celsius = 0
            THEN 'TEMPERATURA_ZERO_P01'

            WHEN limite_celsius IS NULL
            THEN 'REGRA_NAO_IDENTIFICADA'

            WHEN houve_transporte IS NULL
            THEN 'TRANSPORTE_NAO_INFORMADO'

            WHEN houve_transporte IS TRUE
             AND NOT (
                 cadeia_termica = 'quente'
                 AND limite_celsius = 65.0
             )
            THEN 'REGRA_TRANSPORTE_PENDENTE'

            ELSE 'AVALIAVEL_PROVISORIO'

        END AS status_avaliacao

    FROM regras r
),

recalculo AS (
    SELECT
        e.*,

        CASE
            WHEN status_avaliacao <> 'AVALIAVEL_PROVISORIO'
            THEN NULL

            WHEN cadeia_termica = 'frio'
            THEN temperatura_celsius <= limite_celsius

            WHEN cadeia_termica = 'quente'
            THEN temperatura_celsius >= limite_celsius

            ELSE NULL
        END AS conformidade_recalculada

    FROM elegibilidade e
),

comparacao AS (
    SELECT
        r.*,

        CASE
            WHEN conformidade_recalculada IS NULL
              OR conformidade_origem IS NULL
            THEN NULL
            ELSE conformidade_origem <>
                 conformidade_recalculada
        END AS divergencia_origem,

        CASE
            WHEN conformidade_recalculada IS NULL
            THEN 'SEM_AVALIACAO'

            WHEN conformidade_origem IS NULL
            THEN 'ORIGEM_SEM_CLASSIFICACAO'

            WHEN conformidade_origem =
                 conformidade_recalculada
            THEN 'CONCORDANTE'

            ELSE 'DIVERGENTE'

        END AS status_comparacao

    FROM recalculo r
)

SELECT
    c.tempo_sk,
    c.unidade_sk,
    c.origem_registro,
    c.id_registro_origem,
    u.id_filial,
    u.nome_unidade AS nome_filial,
    t.data AS data_registro,
    t.competencia,
    t.dia_semana_iso,
    c.hora_afericao,
    c.turno,
    c.equipamento,
    c.cadeia_termica,
    c.houve_transporte,
    c.tempo_rota_min,
    c.temperatura_celsius,
    c.limite_referencia,
    c.limite_celsius,
    c.conformidade_origem,
    c.conformidade_recalculada,
    c.status_avaliacao,
    c.divergencia_origem,
    c.status_comparacao,
    c.acao_corretiva,

    1::integer AS afericoes_total,

    CASE
        WHEN c.conformidade_recalculada IS NOT NULL
        THEN 1 ELSE 0
    END AS afericoes_elegiveis,

    CASE
        WHEN c.conformidade_recalculada IS TRUE
        THEN 1 ELSE 0
    END AS afericoes_conformes,

    CASE
        WHEN c.conformidade_recalculada IS FALSE
        THEN 1 ELSE 0
    END AS afericoes_nao_conformes,

    CASE
        WHEN c.conformidade_recalculada IS NULL
        THEN 1 ELSE 0
    END AS afericoes_sem_avaliacao,

    CASE
        WHEN c.divergencia_origem IS NOT NULL
        THEN 1 ELSE 0
    END AS afericoes_comparaveis,

    CASE
        WHEN c.divergencia_origem IS TRUE
        THEN 1 ELSE 0
    END AS afericoes_divergentes

FROM comparacao c

INNER JOIN analytics.dim_tempo t
    ON t.tempo_sk = c.tempo_sk

INNER JOIN analytics.dim_unidade u
    ON u.unidade_sk = c.unidade_sk;

\echo === 3. DOCUMENTAR REGRAS E LIMITACOES ===

COMMENT ON VIEW analytics.vw_rdc216_termometria IS
'Gold v2: uma linha por afericao termica.
Recalculo provisorio pelos limites registrados na fonte.
Temperatura zero e nula segregadas.
Sem homologacao CESIC das regras P01 e P02.';

COMMENT ON COLUMN
analytics.vw_rdc216_termometria.conformidade_recalculada IS
'Classificacao tecnica provisoria; NULL significa sem avaliacao.';

COMMENT ON COLUMN
analytics.vw_rdc216_termometria.afericoes_elegiveis IS
'Denominador aditivo para taxa de conformidade.';

COMMENT ON COLUMN
analytics.vw_rdc216_termometria.tempo_rota_min IS
'Dado de origem preservado. Sem aplicacao de limite de duracao de transporte.';

\echo === 4. RESULTADO GLOBAL ===

SELECT
    SUM(afericoes_total) AS total_afericoes,
    SUM(afericoes_elegiveis) AS elegiveis,
    SUM(afericoes_conformes) AS conformes,
    SUM(afericoes_nao_conformes) AS nao_conformes,
    SUM(afericoes_sem_avaliacao) AS sem_avaliacao,

    ROUND(
        100.0 * SUM(afericoes_conformes) /
        NULLIF(SUM(afericoes_elegiveis), 0),
        4
    ) AS conformidade_pct,

    SUM(afericoes_comparaveis) AS comparaveis,
    SUM(afericoes_divergentes) AS divergencias_origem

FROM analytics.vw_rdc216_termometria;

\echo === 5. CONFORMIDADE POR FILIAL ===

SELECT
    id_filial,
    nome_filial,
    SUM(afericoes_total) AS total,
    SUM(afericoes_elegiveis) AS elegiveis,
    SUM(afericoes_conformes) AS conformes,
    SUM(afericoes_nao_conformes) AS nao_conformes,
    SUM(afericoes_sem_avaliacao) AS sem_avaliacao,

    ROUND(
        100.0 * SUM(afericoes_conformes) /
        NULLIF(SUM(afericoes_elegiveis), 0),
        4
    ) AS conformidade_pct,

    SUM(afericoes_divergentes) AS divergencias

FROM analytics.vw_rdc216_termometria

GROUP BY id_filial, nome_filial
ORDER BY id_filial;

\echo === 6. CONFORMIDADE POR EQUIPAMENTO ===

SELECT
    equipamento,
    cadeia_termica,
    limite_celsius,
    houve_transporte,
    SUM(afericoes_total) AS total,
    SUM(afericoes_elegiveis) AS elegiveis,
    SUM(afericoes_conformes) AS conformes,
    SUM(afericoes_nao_conformes) AS nao_conformes,
    SUM(afericoes_sem_avaliacao) AS sem_avaliacao,

    ROUND(
        100.0 * SUM(afericoes_conformes) /
        NULLIF(SUM(afericoes_elegiveis), 0),
        4
    ) AS conformidade_pct,

    SUM(afericoes_divergentes) AS divergencias

FROM analytics.vw_rdc216_termometria

GROUP BY
    equipamento,
    cadeia_termica,
    limite_celsius,
    houve_transporte

ORDER BY equipamento, limite_celsius, houve_transporte;

\echo === 7. REGISTROS SEGREGADOS ===

SELECT
    status_avaliacao,
    COUNT(*) AS registros
FROM analytics.vw_rdc216_termometria
GROUP BY status_avaliacao
ORDER BY status_avaliacao;

\echo === 8. DIVERGENCIAS COM A CLASSIFICACAO DE ORIGEM ===

SELECT
    id_registro_origem,
    id_filial,
    data_registro,
    turno,
    equipamento,
    temperatura_celsius,
    limite_referencia,
    conformidade_origem,
    conformidade_recalculada,
    status_comparacao

FROM analytics.vw_rdc216_termometria

WHERE divergencia_origem IS TRUE

ORDER BY id_registro_origem
LIMIT 50;

\echo === 9. RECONCILIACAO INTEGRAL COM SILVER V2 ===

CREATE TEMP TABLE divergencias_termometria
ON COMMIT DROP AS

WITH referencia AS (
    SELECT
        id_afericao AS id_registro_origem,
        id_filial,
        data_registro,
        hora_afericao,
        turno,
        equipamento,
        cadeia_termica,
        houve_transporte,
        tempo_rota_min,
        temperatura_celsius,
        limite_referencia,
        conforme_rdc216 AS conformidade_origem,
        acao_corretiva
    FROM silver_v2.termometria_rdc216
),

atual AS (
    SELECT
        id_registro_origem,
        id_filial,
        data_registro,
        hora_afericao,
        turno,
        equipamento,
        cadeia_termica,
        houve_transporte,
        tempo_rota_min,
        temperatura_celsius,
        limite_referencia,
        conformidade_origem,
        acao_corretiva
    FROM analytics.vw_rdc216_termometria
)

SELECT *
FROM (
    SELECT * FROM referencia
    EXCEPT ALL
    SELECT * FROM atual
) a

UNION ALL

SELECT *
FROM (
    SELECT * FROM atual
    EXCEPT ALL
    SELECT * FROM referencia
) b;

SELECT COUNT(*) AS divergencias_silver_gold
FROM pg_temp.divergencias_termometria;

\echo === 10. VALIDACAO POR EQUIPAMENTO FILIAL E DIA ===

CREATE TEMP TABLE termometria_diaria
ON COMMIT DROP AS

SELECT
    id_filial,
    data_registro,
    equipamento,
    SUM(afericoes_total) AS total,
    SUM(afericoes_elegiveis) AS elegiveis,
    SUM(afericoes_conformes) AS conformes,
    SUM(afericoes_nao_conformes) AS nao_conformes,
    SUM(afericoes_sem_avaliacao) AS sem_avaliacao,
    SUM(afericoes_divergentes) AS divergencias

FROM analytics.vw_rdc216_termometria

GROUP BY
    id_filial,
    data_registro,
    equipamento;

SELECT
    COUNT(*) AS grupos_diarios,
    SUM(total) AS total,
    SUM(elegiveis) AS elegiveis,
    SUM(conformes) AS conformes,
    SUM(nao_conformes) AS nao_conformes,
    SUM(sem_avaliacao) AS sem_avaliacao,

    ROUND(
        100.0 * SUM(conformes) /
        NULLIF(SUM(elegiveis), 0), 4
    ) AS conformidade_pct

FROM pg_temp.termometria_diaria;

\echo === 11. TESTES AUTOMATIZADOS ===

CREATE TEMP TABLE testes_termometria
ON COMMIT DROP AS

WITH v AS (
    SELECT *
    FROM analytics.vw_rdc216_termometria
)

SELECT *
FROM (
    VALUES

    (
        '01 - Total de afericoes',
        (SELECT COUNT(*) = 4140 FROM v)
    ),

    (
        '02 - Cinco filiais',
        (SELECT COUNT(DISTINCT id_filial) = 5 FROM v)
    ),

    (
        '03 - Identificador unico',
        NOT EXISTS (
            SELECT 1
            FROM v
            GROUP BY origem_registro, id_registro_origem
            HAVING COUNT(*) > 1
        )
    ),

    (
        '04 - Reconciliacao integral com Silver',
        NOT EXISTS (
            SELECT 1
            FROM pg_temp.divergencias_termometria
        )
    ),

    (
        '05 - Quinze mais uma temperaturas zero',
        (SELECT COUNT(*) = 16
         FROM v
         WHERE temperatura_celsius = 0)
    ),

    (
        '06 - Tres temperaturas ausentes',
        (SELECT COUNT(*) = 3
         FROM v
         WHERE temperatura_celsius IS NULL)
    ),

    (
        '07 - Zeros segregados da conformidade',
        NOT EXISTS (
            SELECT 1
            FROM v
            WHERE temperatura_celsius = 0
              AND conformidade_recalculada IS NOT NULL
        )
    ),

    (
        '08 - Nulos segregados da conformidade',
        NOT EXISTS (
            SELECT 1
            FROM v
            WHERE temperatura_celsius IS NULL
              AND conformidade_recalculada IS NOT NULL
        )
    ),

    (
        '09 - Elegibilidade da base auditada',
        (SELECT SUM(afericoes_elegiveis) = 4121 FROM v)
    ),

    (
        '10 - Particao das afericoes',
        NOT EXISTS (
            SELECT 1
            FROM v
            WHERE afericoes_total <>
                afericoes_conformes +
                afericoes_nao_conformes +
                afericoes_sem_avaliacao
        )
    ),

    (
        '11 - Recalculo dos limites registrados',
        NOT EXISTS (
            SELECT 1
            FROM v
            WHERE conformidade_recalculada
              IS DISTINCT FROM
                  CASE
                      WHEN temperatura_celsius IS NULL
                        OR temperatura_celsius = 0
                      THEN NULL

                      WHEN houve_transporte IS NULL
                      THEN NULL

                      WHEN houve_transporte IS TRUE
                       AND NOT (
                           cadeia_termica = 'quente'
                           AND BTRIM(limite_referencia) =
                               '>= 65.0 C'
                       )
                      THEN NULL

                      WHEN cadeia_termica = 'frio'
                       AND BTRIM(limite_referencia) =
                           '<= 4.0 C'
                      THEN temperatura_celsius <= 4.0

                      WHEN cadeia_termica = 'frio'
                       AND BTRIM(limite_referencia) =
                           '<= 5.0 C'
                      THEN temperatura_celsius <= 5.0

                      WHEN cadeia_termica = 'quente'
                       AND BTRIM(limite_referencia) =
                           '>= 60.0 C'
                      THEN temperatura_celsius >= 60.0

                      WHEN cadeia_termica = 'quente'
                       AND BTRIM(limite_referencia) =
                           '>= 65.0 C'
                      THEN temperatura_celsius >= 65.0

                      ELSE NULL
                  END
        )
    ),

    (
        '12 - Divergencias corretamente identificadas',
        NOT EXISTS (
            SELECT 1
            FROM v
            WHERE divergencia_origem IS DISTINCT FROM
                (
                    conformidade_origem <>
                    conformidade_recalculada
                )
        )
    ),

    (
        '13 - Denominador da conformidade',
        (SELECT SUM(afericoes_elegiveis) =
                SUM(afericoes_conformes) +
                SUM(afericoes_nao_conformes)
         FROM v)
    ),

    (
        '14 - Consolidacao diaria preserva total',
        (SELECT SUM(total) = 4140
         FROM pg_temp.termometria_diaria)
    ),

    (
        '15 - Consolidacao diaria preserva conformes',
        (SELECT SUM(conformes)
         FROM pg_temp.termometria_diaria)
        =
        (SELECT SUM(afericoes_conformes)
         FROM v)
    )

) AS testes(teste, aprovado);

SELECT
    teste,
    CASE
        WHEN aprovado IS TRUE THEN 'OK'
        ELSE 'FALHA'
    END AS status
FROM pg_temp.testes_termometria
ORDER BY teste;

SELECT
    COUNT(*) AS total_testes,
    COUNT(*) FILTER (
        WHERE aprovado IS TRUE
    ) AS aprovados,
    COUNT(*) FILTER (
        WHERE aprovado IS NOT TRUE
    ) AS falhas
FROM pg_temp.testes_termometria;

\echo === 12. BLOQUEAR COMMIT SE HOUVER FALHAS ===

DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM pg_temp.testes_termometria
        WHERE aprovado IS NOT TRUE
    ) THEN
        RAISE EXCEPTION
            'Testes reprovados. Instalacao cancelada.';
    END IF;
END $$;

COMMIT;

\echo [OK] vw_rdc216_termometria instalada.
\echo [OK] Quinze testes automatizados aprovados.

