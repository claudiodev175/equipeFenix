
BEGIN ISOLATION LEVEL REPEATABLE READ;

SET LOCAL lock_timeout = '10s';
SET LOCAL statement_timeout = '120s';

\echo === 1. VALIDAR PRE-REQUISITOS ===

DO $$
BEGIN
    IF to_regclass('analytics.vw_rdc216_desperdicio')
       IS NOT NULL THEN
        RAISE EXCEPTION
            'View ja existente. Sobrescrita bloqueada.';
    END IF;

    IF (SELECT COUNT(*)
        FROM analytics.fato_desperdicio) <> 4860
    THEN
        RAISE EXCEPTION
            'Fato desperdicio diferente da base validada.';
    END IF;
END $$;

\echo === 2. CRIAR VIEW DESPERDICIO V2 ===

CREATE VIEW analytics.vw_rdc216_desperdicio AS

WITH agrupado AS (
    SELECT
        tempo_sk,
        unidade_sk,
        turno,
        tipo_descarte,

        COUNT(*) AS linhas_origem,
        SUM(peso_kg) AS peso_kg,
        SUM(custo_estimado_reais) AS custo_bruto_reais,

        SUM(
            CASE
                WHEN tipo_descarte =
                     'Resto Ingesta (Descarte Prato)'
                 AND custo_estimado_reais = 0
                THEN NULL
                ELSE custo_estimado_reais
            END
        ) AS custo_valorado_reais,

        COUNT(*) FILTER (
            WHERE peso_kg IS NULL OR peso_kg < 0
        ) AS linhas_peso_invalido,

        COUNT(DISTINCT refeicoes_produzidas_pax)
            AS pax_produzido_distintos,

        COUNT(DISTINCT refeicoes_servidas_pax)
            AS pax_servido_distintos,

        MIN(refeicoes_produzidas_pax)
            AS pax_produzido_unico,

        MIN(refeicoes_servidas_pax)
            AS pax_servido_unico,

        COUNT(*) FILTER (
            WHERE refeicoes_produzidas_pax IS NULL
               OR refeicoes_produzidas_pax <= 0
        ) AS linhas_pax_produzido_invalido,

        COUNT(*) FILTER (
            WHERE refeicoes_servidas_pax IS NULL
               OR refeicoes_servidas_pax <= 0
        ) AS linhas_pax_servido_invalido,

        COUNT(*) FILTER (
            WHERE custo_estimado_reais IS NULL
               OR (
                    tipo_descarte =
                    'Resto Ingesta (Descarte Prato)'
                    AND custo_estimado_reais = 0
               )
        ) AS linhas_sem_valoracao

    FROM analytics.fato_desperdicio

    GROUP BY
        tempo_sk,
        unidade_sk,
        turno,
        tipo_descarte
),

elegibilidade AS (
    SELECT
        a.*,

        CASE
            WHEN tipo_descarte NOT IN (
                'Resto Ingesta (Descarte Prato)',
                'Sobra Limpa (Nao Distribuida)'
            )
            THEN 'NAO_APLICAVEL'

            WHEN turno IS NULL OR BTRIM(turno) = ''
            THEN 'TURNO_INVALIDO'

            WHEN linhas_peso_invalido > 0
            THEN 'PESO_INVALIDO'

            WHEN tipo_descarte =
                 'Resto Ingesta (Descarte Prato)'
             AND (
                 pax_servido_distintos <> 1
                 OR linhas_pax_servido_invalido > 0
             )
            THEN 'PAX_INVALIDO'

            WHEN tipo_descarte =
                 'Sobra Limpa (Nao Distribuida)'
             AND (
                 pax_produzido_distintos <> 1
                 OR linhas_pax_produzido_invalido > 0
             )
            THEN 'PAX_INVALIDO'

            ELSE 'ELEGIVEL'

        END AS status_indicador,

        CASE
            WHEN linhas_sem_valoracao = linhas_origem
            THEN 'NAO_VALORADO'
            WHEN linhas_sem_valoracao > 0
            THEN 'PARCIALMENTE_VALORADO'
            ELSE 'VALORADO'
        END AS status_valoracao,

        BOOL_OR(
            tipo_descarte = 'Resto Ingesta (Descarte Prato)'
        ) OVER (
            PARTITION BY tempo_sk, unidade_sk, turno
        ) AS possui_resto,

        BOOL_OR(
            tipo_descarte = 'Sobra Limpa (Nao Distribuida)'
        ) OVER (
            PARTITION BY tempo_sk, unidade_sk, turno
        ) AS possui_sobra

    FROM agrupado a
)

SELECT
    e.tempo_sk,
    e.unidade_sk,
    u.id_filial,
    u.nome_unidade AS nome_filial,
    t.data AS data_registro,
    t.competencia,
    t.dia_semana_iso,
    e.turno,
    e.tipo_descarte,
    e.linhas_origem,
    e.peso_kg,
    e.custo_bruto_reais,
    e.custo_valorado_reais,
    e.status_valoracao,
    e.status_indicador,
    e.linhas_peso_invalido,

    CASE
        WHEN NOT e.possui_resto OR NOT e.possui_sobra
        THEN 'SEM_PAR_SOBRA_RESTO'
        ELSE 'PAR_PRESENTE'
    END AS status_cobertura_turno,

    CASE
        WHEN e.status_indicador = 'ELEGIVEL'
         AND e.tipo_descarte =
             'Resto Ingesta (Descarte Prato)'
        THEN e.peso_kg
    END AS peso_resto_elegivel_kg,

    CASE
        WHEN e.status_indicador = 'ELEGIVEL'
         AND e.tipo_descarte =
             'Resto Ingesta (Descarte Prato)'
        THEN e.pax_servido_unico
    END AS pax_servido_resto,

    CASE
        WHEN e.status_indicador = 'ELEGIVEL'
         AND e.tipo_descarte =
             'Resto Ingesta (Descarte Prato)'
        THEN 1000.0 * e.peso_kg /
             NULLIF(e.pax_servido_unico, 0)
    END AS resto_ingesta_g_pax,

    CASE
        WHEN e.status_indicador = 'ELEGIVEL'
         AND e.tipo_descarte =
             'Sobra Limpa (Nao Distribuida)'
        THEN e.peso_kg
    END AS peso_sobra_elegivel_kg,

    CASE
        WHEN e.status_indicador = 'ELEGIVEL'
         AND e.tipo_descarte =
             'Sobra Limpa (Nao Distribuida)'
        THEN e.pax_produzido_unico
    END AS pax_produzido_sobra,

    CASE
        WHEN e.status_indicador = 'ELEGIVEL'
         AND e.tipo_descarte =
             'Sobra Limpa (Nao Distribuida)'
        THEN 1000.0 * e.peso_kg /
             NULLIF(e.pax_produzido_unico, 0)
    END AS sobra_limpa_g_pax

FROM elegibilidade e

INNER JOIN analytics.dim_tempo t
    ON t.tempo_sk = e.tempo_sk

INNER JOIN analytics.dim_unidade u
    ON u.unidade_sk = e.unidade_sk;

\echo === 3. DOCUMENTAR REGRAS ANALITICAS ===

COMMENT ON VIEW analytics.vw_rdc216_desperdicio IS
'Gold v2: grao filial, data, turno e tipo de descarte.
Peso bruto preservado. Indicadores calculados em grupos elegiveis.
PAX de sobra e resto sao denominadores distintos.';

COMMENT ON COLUMN
analytics.vw_rdc216_desperdicio.custo_valorado_reais IS
'Zero de resto-ingesta tratado como custo nao valorado, preservando o bruto.';

COMMENT ON COLUMN
analytics.vw_rdc216_desperdicio.resto_ingesta_g_pax IS
'Nao aditivo. Recalcular pela soma do peso elegivel e PAX servido.';

COMMENT ON COLUMN
analytics.vw_rdc216_desperdicio.sobra_limpa_g_pax IS
'Nao aditivo. Recalcular pela soma do peso elegivel e PAX produzido.';

\echo === 4. RESULTADO GLOBAL ===

SELECT
    COUNT(*) AS grupos,
    SUM(linhas_origem) AS registros_origem,
    SUM(peso_kg) AS desperdicio_bruto_kg,
    SUM(custo_bruto_reais) AS custo_bruto_reais,
    SUM(custo_valorado_reais) AS custo_valorado_reais,
    SUM(peso_resto_elegivel_kg) AS resto_elegivel_kg,
    SUM(pax_servido_resto) AS pax_servido,
    ROUND(
        1000.0 * SUM(peso_resto_elegivel_kg) /
        NULLIF(SUM(pax_servido_resto), 0), 4
    ) AS resto_g_pax,
    SUM(peso_sobra_elegivel_kg) AS sobra_elegivel_kg,
    SUM(pax_produzido_sobra) AS pax_produzido,
    ROUND(
        1000.0 * SUM(peso_sobra_elegivel_kg) /
        NULLIF(SUM(pax_produzido_sobra), 0), 4
    ) AS sobra_g_pax
FROM analytics.vw_rdc216_desperdicio;

\echo === 5. RESULTADO POR TIPO DE DESCARTE ===

SELECT
    tipo_descarte,
    SUM(linhas_origem) AS registros,
    SUM(peso_kg) AS peso_kg,
    SUM(custo_bruto_reais) AS custo_bruto_reais,
    SUM(custo_valorado_reais) AS custo_valorado_reais,
    COUNT(*) FILTER (
        WHERE status_indicador = 'ELEGIVEL'
    ) AS grupos_elegiveis,
    COUNT(*) FILTER (
        WHERE status_indicador NOT IN (
            'ELEGIVEL', 'NAO_APLICAVEL'
        )
    ) AS grupos_segregados
FROM analytics.vw_rdc216_desperdicio
GROUP BY tipo_descarte
ORDER BY tipo_descarte;

\echo === 6. INDICADORES POR FILIAL ===

SELECT
    id_filial,
    nome_filial,
    SUM(peso_kg) AS desperdicio_bruto_kg,
    SUM(custo_valorado_reais) AS custo_valorado_reais,

    ROUND(
        1000.0 * SUM(peso_resto_elegivel_kg) /
        NULLIF(SUM(pax_servido_resto), 0), 4
    ) AS resto_g_pax,

    ROUND(
        1000.0 * SUM(peso_sobra_elegivel_kg) /
        NULLIF(SUM(pax_produzido_sobra), 0), 4
    ) AS sobra_g_pax

FROM analytics.vw_rdc216_desperdicio
GROUP BY id_filial, nome_filial
ORDER BY id_filial;

\echo === 7. REGISTROS E TURNOS SINALIZADOS ===

SELECT
    id_filial,
    data_registro,
    turno,
    tipo_descarte,
    peso_kg,
    status_indicador,
    status_cobertura_turno
FROM analytics.vw_rdc216_desperdicio
WHERE status_indicador NOT IN (
    'ELEGIVEL', 'NAO_APLICAVEL'
)
OR status_cobertura_turno = 'SEM_PAR_SOBRA_RESTO'
ORDER BY data_registro, id_filial, turno;

\echo === 8. TESTE INDEPENDENTE POR GRAO ===

CREATE TEMP TABLE divergencias_desperdicio
ON COMMIT DROP AS

WITH referencia AS (
    SELECT
        data_registro,
        id_filial,
        turno,
        tipo_descarte,
        COUNT(*) AS linhas_origem,
        SUM(peso_kg) AS peso_kg,
        SUM(custo_estimado_reais) AS custo_bruto_reais
    FROM silver_v2.desperdicio_rdc216
    GROUP BY
        data_registro,
        id_filial,
        turno,
        tipo_descarte
),
atual AS (
    SELECT
        data_registro,
        id_filial,
        turno,
        tipo_descarte,
        linhas_origem,
        peso_kg,
        custo_bruto_reais
    FROM analytics.vw_rdc216_desperdicio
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

\echo === 9. TESTE INDEPENDENTE DOS DENOMINADORES ===

CREATE TEMP TABLE divergencias_pax
ON COMMIT DROP AS

WITH referencia AS (
    SELECT
        data_registro,
        id_filial,
        turno,
        tipo_descarte,
        SUM(peso_kg) AS peso_kg,

        CASE
            WHEN tipo_descarte =
                 'Resto Ingesta (Descarte Prato)'
             AND turno IS NOT NULL
             AND BTRIM(turno) <> ''
             AND BOOL_AND(COALESCE(peso_kg >= 0, FALSE))
             AND BOOL_AND(COALESCE(
                 refeicoes_servidas_pax > 0, FALSE
             ))
             AND MIN(refeicoes_servidas_pax) =
                 MAX(refeicoes_servidas_pax)
            THEN MAX(refeicoes_servidas_pax)
        END AS pax_resto,

        CASE
            WHEN tipo_descarte =
                 'Sobra Limpa (Nao Distribuida)'
             AND turno IS NOT NULL
             AND BTRIM(turno) <> ''
             AND BOOL_AND(COALESCE(peso_kg >= 0, FALSE))
             AND BOOL_AND(COALESCE(
                 refeicoes_produzidas_pax > 0, FALSE
             ))
             AND MIN(refeicoes_produzidas_pax) =
                 MAX(refeicoes_produzidas_pax)
            THEN MAX(refeicoes_produzidas_pax)
        END AS pax_sobra

    FROM silver_v2.desperdicio_rdc216

    GROUP BY
        data_registro,
        id_filial,
        turno,
        tipo_descarte
)

SELECT
    r.data_registro,
    r.id_filial,
    r.turno,
    r.tipo_descarte
FROM referencia r
JOIN analytics.vw_rdc216_desperdicio v
    ON v.data_registro = r.data_registro
    AND v.id_filial = r.id_filial
    AND v.turno IS NOT DISTINCT FROM r.turno
    AND v.tipo_descarte IS NOT DISTINCT FROM r.tipo_descarte
WHERE r.pax_resto IS DISTINCT FROM v.pax_servido_resto
   OR r.pax_sobra IS DISTINCT FROM v.pax_produzido_sobra
   OR v.peso_resto_elegivel_kg IS DISTINCT FROM
      CASE WHEN r.pax_resto IS NOT NULL THEN r.peso_kg END
   OR v.peso_sobra_elegivel_kg IS DISTINCT FROM
      CASE WHEN r.pax_sobra IS NOT NULL THEN r.peso_kg END;

\echo === 10. TESTES AUTOMATIZADOS ===

CREATE TEMP TABLE testes_desperdicio
ON COMMIT DROP AS

WITH v AS (
    SELECT * FROM analytics.vw_rdc216_desperdicio
)

SELECT *
FROM (
    VALUES

    (
        '01 - Registros preservados',
        (SELECT SUM(linhas_origem) = 4860 FROM v)
    ),

    (
        '02 - Peso bruto reconciliado',
        (SELECT SUM(peso_kg) = 77598.1 FROM v)
    ),

    (
        '03 - Custo bruto reconciliado',
        (SELECT SUM(custo_bruto_reais) = 356806.10 FROM v)
    ),

    (
        '04 - Resto-ingesta bruto reconciliado',
        (SELECT SUM(peso_kg) = 45735.4
         FROM v
         WHERE tipo_descarte =
               'Resto Ingesta (Descarte Prato)')
    ),

    (
        '05 - Sobra limpa bruta reconciliada',
        (SELECT SUM(peso_kg) = 21378.1
         FROM v
         WHERE tipo_descarte =
               'Sobra Limpa (Nao Distribuida)')
    ),

    (
        '06 - Resto-ingesta sem falsa valoracao',
        NOT EXISTS (
            SELECT 1
            FROM v
            WHERE tipo_descarte =
                  'Resto Ingesta (Descarte Prato)'
              AND (
                  custo_valorado_reais IS NOT NULL
                  OR status_valoracao <> 'NAO_VALORADO'
              )
        )
    ),

    (
        '07 - Grao unico',
        NOT EXISTS (
            SELECT 1 FROM v
            GROUP BY id_filial, data_registro, turno, tipo_descarte
            HAVING COUNT(*) > 1
        )
    ),

    (
        '08 - PAX sem duplicacao no mesmo indicador',
        NOT EXISTS (
            SELECT 1 FROM v
            GROUP BY id_filial, data_registro, turno
            HAVING COUNT(pax_servido_resto) > 1
                OR COUNT(pax_produzido_sobra) > 1
        )
    ),

    (
        '09 - Grupos invalidos sem indicador calculado',
        NOT EXISTS (
            SELECT 1 FROM v
            WHERE status_indicador <> 'ELEGIVEL'
              AND (
                  resto_ingesta_g_pax IS NOT NULL
                  OR sobra_limpa_g_pax IS NOT NULL
              )
        )
    ),

    (
        '10 - Reconciliacao integral por grao',
        NOT EXISTS (
            SELECT 1 FROM pg_temp.divergencias_desperdicio
        )
    ),

    (
        '11 - Denominadores reconciliados com Silver',
        NOT EXISTS (
            SELECT 1 FROM pg_temp.divergencias_pax
        )
    ),

    (
        '12 - Cinco filiais preservadas',
        (SELECT COUNT(DISTINCT id_filial) = 5 FROM v)
    ),

    (
        '13 - Formula dos indicadores g/PAX',
        NOT EXISTS (
            SELECT 1 FROM v
            WHERE resto_ingesta_g_pax IS DISTINCT FROM
                1000.0 * peso_resto_elegivel_kg /
                NULLIF(pax_servido_resto, 0)
            OR sobra_limpa_g_pax IS DISTINCT FROM
                1000.0 * peso_sobra_elegivel_kg /
                NULLIF(pax_produzido_sobra, 0)
        )
    )

) AS testes(teste, aprovado);

SELECT
    teste,
    CASE
        WHEN aprovado IS TRUE THEN 'OK'
        ELSE 'FALHA'
    END AS status
FROM pg_temp.testes_desperdicio
ORDER BY teste;

SELECT
    COUNT(*) AS total_testes,
    COUNT(*) FILTER (
        WHERE aprovado IS TRUE
    ) AS aprovados,
    COUNT(*) FILTER (
        WHERE aprovado IS NOT TRUE
    ) AS falhas
FROM pg_temp.testes_desperdicio;

\echo === 11. VALIDACAO FINAL ANTES DO COMMIT ===

DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM pg_temp.testes_desperdicio
        WHERE aprovado IS NOT TRUE
    ) THEN
        RAISE EXCEPTION
            'Testes reprovados. Instalacao cancelada.';
    END IF;
END $$;

COMMIT;

\echo [OK] vw_rdc216_desperdicio instalada.
\echo [OK] Treze testes automatizados aprovados.

