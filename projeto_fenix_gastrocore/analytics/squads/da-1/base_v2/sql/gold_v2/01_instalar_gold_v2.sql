
BEGIN ISOLATION LEVEL REPEATABLE READ;

SET LOCAL lock_timeout = '10s';
SET LOCAL statement_timeout = '120s';

\echo === 1. PROTECAO CONTRA SOBRESCRITA ===

DO $$
DECLARE
    objeto text;
BEGIN
    FOREACH objeto IN ARRAY ARRAY[
        'dim_unidade',
        'dim_tempo',
        'fato_cmv',
        'fato_desperdicio',
        'fato_termometria'
    ]
    LOOP
        IF to_regclass('analytics.' || objeto) IS NOT NULL THEN
            RAISE EXCEPTION
                'Objeto existente: analytics.%. Instalacao abortada.',
                objeto;
        END IF;
    END LOOP;
END $$;

\echo === 2. INSTALAR DIM_UNIDADE ===

CREATE TABLE analytics.dim_unidade AS
SELECT
    ROW_NUMBER() OVER (
        ORDER BY id_filial
    )::integer AS unidade_sk,
    id_filial,
    codigo_unidade,
    codigo_erp_unidade,
    nome_unidade,
    regiao,
    cidade,
    uf,
    tipo_operacao,
    capacidade_refeicoes_dia,
    meta_cmv_percentual,
    segmento_uan,
    status_operacional
FROM silver_v2.filiais_pe;

ALTER TABLE analytics.dim_unidade
    ADD PRIMARY KEY (unidade_sk),
    ALTER COLUMN id_filial SET NOT NULL,
    ADD UNIQUE (id_filial);

\echo === 3. INSTALAR DIM_TEMPO ===

CREATE TABLE analytics.dim_tempo AS
WITH datas AS (
    SELECT data_competencia AS data
    FROM silver_v2.consumo_cmv
    UNION ALL
    SELECT data_competencia
    FROM silver_v2.cardapios_faturamento
    UNION ALL
    SELECT data_registro
    FROM silver_v2.desperdicio_rdc216
    UNION ALL
    SELECT data_registro
    FROM silver_v2.termometria_rdc216
    UNION ALL
    SELECT data_processamento
    FROM silver_v2.processamento_proteinas
    UNION ALL
    SELECT data_solicitacao
    FROM silver_v2.requisicoes_compras
    UNION ALL
    SELECT data_recebimento
    FROM silver_v2.estoque_lotes
),
limites AS (
    SELECT
        MIN(data) AS inicio,
        MAX(data) AS fim
    FROM datas
)
SELECT
    TO_CHAR(d, 'YYYYMMDD')::integer AS tempo_sk,
    d::date AS data,
    EXTRACT(YEAR FROM d)::integer AS ano,
    EXTRACT(MONTH FROM d)::integer AS mes,
    TO_CHAR(d, 'YYYY-MM') AS competencia,
    EXTRACT(QUARTER FROM d)::integer AS trimestre,
    EXTRACT(ISODOW FROM d)::integer AS dia_semana_iso,
    CASE EXTRACT(ISODOW FROM d)::integer
        WHEN 1 THEN 'Segunda-feira'
        WHEN 2 THEN 'Terca-feira'
        WHEN 3 THEN 'Quarta-feira'
        WHEN 4 THEN 'Quinta-feira'
        WHEN 5 THEN 'Sexta-feira'
        WHEN 6 THEN 'Sabado'
        WHEN 7 THEN 'Domingo'
    END AS dia_semana,
    EXTRACT(ISODOW FROM d) IN (6,7) AS fim_semana,
    NULL::boolean AS feriado
FROM limites
CROSS JOIN LATERAL generate_series(
    inicio::timestamp,
    fim::timestamp,
    INTERVAL '1 day'
) AS serie(d);

ALTER TABLE analytics.dim_tempo
    ADD PRIMARY KEY (tempo_sk),
    ALTER COLUMN data SET NOT NULL,
    ADD UNIQUE (data);

\echo === 4. INSTALAR FATO_CMV ===

CREATE TABLE analytics.fato_cmv AS
WITH agrupado AS (
    SELECT
        data_competencia,
        id_filial,
        nome_insumo,
        CASE
            WHEN COUNT(DISTINCT categoria_insumo) = 1
             AND COUNT(categoria_insumo) = COUNT(*)
            THEN MIN(categoria_insumo)
        END AS categoria_insumo,
        COUNT(*) AS linhas_origem,
        SUM(qtd_prevista_kg) AS qtd_prevista_kg,
        SUM(qtd_real_kg) AS qtd_real_kg,
        SUM(cmv_orcado_reais) AS cmv_orcado_reais,
        SUM(cmv_realizado_reais) AS cmv_realizado_reais,
        COUNT(*) FILTER (
            WHERE qtd_real_kg IS NULL
               OR qtd_real_kg < 0
        ) AS linhas_quantidade_sinalizada
    FROM silver_v2.consumo_cmv
    GROUP BY
        data_competencia,
        id_filial,
        nome_insumo
)
SELECT
    t.tempo_sk,
    u.unidade_sk,
    a.*,
    a.cmv_realizado_reais -
        a.cmv_orcado_reais AS desvio_cmv_reais,
    100.0 * (
        a.cmv_realizado_reais -
        a.cmv_orcado_reais
    ) / NULLIF(a.cmv_orcado_reais, 0)
        AS desvio_cmv_percentual
FROM agrupado a
LEFT JOIN analytics.dim_tempo t
    ON t.data = a.data_competencia
LEFT JOIN analytics.dim_unidade u
    ON u.id_filial = a.id_filial;

ALTER TABLE analytics.fato_cmv
    ADD PRIMARY KEY (
        tempo_sk,
        unidade_sk,
        nome_insumo
    ),
    ADD FOREIGN KEY (tempo_sk)
        REFERENCES analytics.dim_tempo(tempo_sk),
    ADD FOREIGN KEY (unidade_sk)
        REFERENCES analytics.dim_unidade(unidade_sk),
    ADD CHECK (linhas_origem > 0);

\echo === 5. INSTALAR FATO_DESPERDICIO ===

CREATE TABLE analytics.fato_desperdicio AS
SELECT
    t.tempo_sk,
    u.unidade_sk,
    'desperdicio_rdc216'::text AS origem_registro,
    s.id_registro AS id_registro_origem,
    s.data_registro,
    s.id_filial,
    s.turno,
    s.tipo_descarte,
    s.nome_prato,
    s.peso_kg,
    s.custo_estimado_reais,
    s.refeicoes_produzidas_pax,
    s.refeicoes_servidas_pax,
    s.resto_ingesta_por_pax_gramas,
    s.causa_padronizada,
    s.temp_afericao_celsius,
    s.status_sanitario
FROM silver_v2.desperdicio_rdc216 s
LEFT JOIN analytics.dim_tempo t
    ON t.data = s.data_registro
LEFT JOIN analytics.dim_unidade u
    ON u.id_filial = s.id_filial;

ALTER TABLE analytics.fato_desperdicio
    ADD PRIMARY KEY (
        origem_registro,
        id_registro_origem
    ),
    ALTER COLUMN tempo_sk SET NOT NULL,
    ALTER COLUMN unidade_sk SET NOT NULL,
    ADD FOREIGN KEY (tempo_sk)
        REFERENCES analytics.dim_tempo(tempo_sk),
    ADD FOREIGN KEY (unidade_sk)
        REFERENCES analytics.dim_unidade(unidade_sk);

\echo === 6. INSTALAR FATO_TERMOMETRIA ===

CREATE TABLE analytics.fato_termometria AS
SELECT
    t.tempo_sk,
    u.unidade_sk,
    'termometria_rdc216'::text AS origem_registro,
    s.id_afericao AS id_registro_origem,
    s.data_registro,
    s.hora_afericao,
    s.id_filial,
    s.turno,
    s.equipamento,
    s.cadeia_termica,
    s.houve_transporte,
    s.tempo_rota_min,
    s.temperatura_celsius,
    s.limite_referencia,
    s.conforme_rdc216 AS conformidade_origem,
    s.acao_corretiva
FROM silver_v2.termometria_rdc216 s
LEFT JOIN analytics.dim_tempo t
    ON t.data = s.data_registro
LEFT JOIN analytics.dim_unidade u
    ON u.id_filial = s.id_filial;

ALTER TABLE analytics.fato_termometria
    ADD PRIMARY KEY (
        origem_registro,
        id_registro_origem
    ),
    ALTER COLUMN tempo_sk SET NOT NULL,
    ALTER COLUMN unidade_sk SET NOT NULL,
    ADD FOREIGN KEY (tempo_sk)
        REFERENCES analytics.dim_tempo(tempo_sk),
    ADD FOREIGN KEY (unidade_sk)
        REFERENCES analytics.dim_unidade(unidade_sk);

\echo === 7. REGISTRAR METADADOS DAS ESTRUTURAS ===

COMMENT ON TABLE analytics.dim_unidade IS
'Gold v2: dimensao das filiais disponiveis na Silver v2.';

COMMENT ON TABLE analytics.dim_tempo IS
'Gold v2: calendario diario sem lacunas, feriados pendentes.';

COMMENT ON TABLE analytics.fato_cmv IS
'Gold v2: insumo, filial e data. Valores brutos reconciliados.';

COMMENT ON TABLE analytics.fato_desperdicio IS
'Gold v2: registro de descarte. PAX nao aditivo por registro.';

COMMENT ON TABLE analytics.fato_termometria IS
'Gold v2: afericoes de termometria da Silver v2, sem recalculo homologado.';

COMMENT ON COLUMN analytics.dim_tempo.feriado IS
'NULL indica ausencia de classificacao de feriado.';

COMMENT ON COLUMN analytics.fato_desperdicio.custo_estimado_reais IS
'Custo de origem. Zero em resto-ingesta representa custo nao valorado.';

\echo === 8. CRIAR INDICES DE RELACIONAMENTO ===

CREATE INDEX idx_fato_cmv_unidade
    ON analytics.fato_cmv(unidade_sk);

CREATE INDEX idx_fato_desperdicio_tempo_unidade
    ON analytics.fato_desperdicio(tempo_sk, unidade_sk);

CREATE INDEX idx_fato_desperdicio_unidade
    ON analytics.fato_desperdicio(unidade_sk);

CREATE INDEX idx_fato_termometria_tempo_unidade
    ON analytics.fato_termometria(tempo_sk, unidade_sk);

CREATE INDEX idx_fato_termometria_unidade
    ON analytics.fato_termometria(unidade_sk);

\echo === 9. VALIDACAO DAS CONTAGENS ===

SELECT 'dim_unidade' AS objeto, COUNT(*) AS registros
FROM analytics.dim_unidade
UNION ALL
SELECT 'dim_tempo', COUNT(*) FROM analytics.dim_tempo
UNION ALL
SELECT 'fato_cmv', COUNT(*) FROM analytics.fato_cmv
UNION ALL
SELECT 'fato_desperdicio', COUNT(*) FROM analytics.fato_desperdicio
UNION ALL
SELECT 'fato_termometria', COUNT(*) FROM analytics.fato_termometria;

DO $$
BEGIN
    IF (SELECT COUNT(*) FROM analytics.dim_unidade) <> 5
       OR (SELECT COUNT(*) FROM analytics.dim_tempo) <> 180
       OR (SELECT COUNT(*) FROM analytics.fato_cmv) <> 3600
       OR (SELECT COUNT(*) FROM analytics.fato_desperdicio) <> 4860
       OR (SELECT COUNT(*) FROM analytics.fato_termometria) <> 4140
       OR (SELECT MIN(data) FROM analytics.dim_tempo)
            IS DISTINCT FROM DATE '2026-06-18'
       OR (SELECT MAX(data) FROM analytics.dim_tempo)
            IS DISTINCT FROM DATE '2026-12-14'
    THEN
        RAISE EXCEPTION 'Contagens ou calendario divergentes.';
    END IF;
END $$;

\echo === 10. RECONCILIACAO OBRIGATORIA ===

CREATE TEMP TABLE validacao_gold ON COMMIT DROP AS
SELECT *
FROM (
    VALUES
    (
        'CMV - linhas origem',
        (SELECT COUNT(*)::numeric FROM silver_v2.consumo_cmv),
        (SELECT SUM(linhas_origem) FROM analytics.fato_cmv),
        8640::numeric
    ),
    (
        'CMV - orcado R$',
        (SELECT SUM(cmv_orcado_reais) FROM silver_v2.consumo_cmv),
        (SELECT SUM(cmv_orcado_reais) FROM analytics.fato_cmv),
        7045253.47
    ),
    (
        'CMV - realizado R$',
        (SELECT SUM(cmv_realizado_reais) FROM silver_v2.consumo_cmv),
        (SELECT SUM(cmv_realizado_reais) FROM analytics.fato_cmv),
        7587670.86
    ),
    (
        'CMV - quantidade real KG',
        (SELECT SUM(qtd_real_kg) FROM silver_v2.consumo_cmv),
        (SELECT SUM(qtd_real_kg) FROM analytics.fato_cmv),
        466247.7
    ),
    (
        'Desperdicio - registros',
        (SELECT COUNT(*)::numeric FROM silver_v2.desperdicio_rdc216),
        (SELECT COUNT(*)::numeric FROM analytics.fato_desperdicio),
        4860
    ),
    (
        'Desperdicio - peso KG',
        (SELECT SUM(peso_kg) FROM silver_v2.desperdicio_rdc216),
        (SELECT SUM(peso_kg) FROM analytics.fato_desperdicio),
        77598.1
    ),
    (
        'Desperdicio - custo bruto R$',
        (SELECT SUM(custo_estimado_reais)
         FROM silver_v2.desperdicio_rdc216),
        (SELECT SUM(custo_estimado_reais)
         FROM analytics.fato_desperdicio),
        356806.10
    ),
    (
        'Termometria - afericoes',
        (SELECT COUNT(*)::numeric FROM silver_v2.termometria_rdc216),
        (SELECT COUNT(*)::numeric FROM analytics.fato_termometria),
        4140
    )
) AS v(indicador, silver, gold, referencia_aprovada);

SELECT
    indicador,
    silver,
    gold,
    referencia_aprovada,
    gold - silver AS diferenca,
    CASE
        WHEN silver = gold
         AND gold = referencia_aprovada
        THEN 'OK'
        ELSE 'DIVERGENTE'
    END AS status
FROM pg_temp.validacao_gold;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM pg_temp.validacao_gold
        WHERE silver IS DISTINCT FROM gold
           OR gold IS DISTINCT FROM referencia_aprovada
    ) THEN
        RAISE EXCEPTION
            'Reconciliacao Gold reprovada. Instalacao cancelada.';
    END IF;
END $$;

\echo === 11. VERIFICAR CHAVES E RESTRICOES ===

SELECT
    c.conrelid::regclass AS tabela,
    c.conname AS restricao,
    CASE c.contype
        WHEN 'p' THEN 'PRIMARY KEY'
        WHEN 'f' THEN 'FOREIGN KEY'
        WHEN 'u' THEN 'UNIQUE'
        WHEN 'c' THEN 'CHECK'
    END AS tipo,
    c.convalidated AS validada
FROM pg_constraint c
WHERE c.conrelid IN (
    'analytics.dim_unidade'::regclass,
    'analytics.dim_tempo'::regclass,
    'analytics.fato_cmv'::regclass,
    'analytics.fato_desperdicio'::regclass,
    'analytics.fato_termometria'::regclass
)
ORDER BY 1,3,2;

\echo === 12. PRESERVACAO DAS SEIS VIEWS V2 ===

SELECT 'vw_curva_abc' AS objeto, COUNT(*) AS registros
FROM analytics.vw_curva_abc
UNION ALL
SELECT 'vw_curva_abc_divergencias', COUNT(*)
FROM analytics.vw_curva_abc_divergencias
UNION ALL
SELECT 'vw_depara_insumos', COUNT(*)
FROM analytics.vw_depara_insumos
UNION ALL
SELECT 'vw_estoque_utilizavel', COUNT(*)
FROM analytics.vw_estoque_utilizavel
UNION ALL
SELECT 'vw_previsao_sazonal', COUNT(*)
FROM analytics.vw_previsao_sazonal
UNION ALL
SELECT 'vw_previsao_estoque_integrada', COUNT(*)
FROM analytics.vw_previsao_estoque_integrada;

DO $$
BEGIN
    IF (SELECT COUNT(*) FROM analytics.vw_curva_abc) <> 12
       OR (SELECT COUNT(*) FROM analytics.vw_curva_abc_divergencias) <> 3
       OR (SELECT COUNT(*) FROM analytics.vw_depara_insumos) <> 12
       OR (SELECT COUNT(*) FROM analytics.vw_estoque_utilizavel) <> 130
       OR (SELECT COUNT(*) FROM analytics.vw_previsao_sazonal) <> 420
       OR (SELECT COUNT(*) FROM analytics.vw_previsao_estoque_integrada) <> 420
    THEN
        RAISE EXCEPTION 'Divergencia nas views do Pacote 03.';
    END IF;
END $$;

\echo === 13. CONFIRMAR INSTALACAO GOLD V2 ===

COMMIT;

\echo [OK] Cinco estruturas Gold v2 instaladas.
\echo [OK] Oito reconciliacoes aprovadas.
\echo [OK] Seis views do Pacote 03 preservadas.

