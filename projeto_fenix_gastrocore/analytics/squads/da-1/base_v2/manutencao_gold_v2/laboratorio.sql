-- Apenas para o contêiner descartável criado por testar.sh.
CREATE SCHEMA analytics;
CREATE SCHEMA silver_v2;
CREATE TABLE silver_v2.filiais_pe (
    _source_file text,
    id_filial integer,
    codigo_unidade text,
    nome_unidade text,
    regiao text,
    cidade text,
    uf text,
    tipo_operacao text,
    capacidade_refeicoes_dia integer,
    meta_cmv_percentual numeric,
    responsavel_tecnica text,
    status_operacional text,
    codigo_erp_unidade text,
    segmento_uan text,
    preco_contrato_pax_reais numeric,
    recebe_transporte_hotbox boolean
);
CREATE TABLE silver_v2.consumo_cmv (
    _source_file text,
    id_consumo integer,
    data_competencia date,
    id_filial integer,
    nome_filial text,
    categoria_insumo text,
    nome_insumo text,
    qtd_prevista_kg numeric,
    qtd_real_kg numeric,
    custo_unitario_kg numeric,
    cmv_orcado_reais numeric,
    cmv_realizado_reais numeric,
    desvio_cmv_reais numeric,
    desvio_cmv_percentual numeric,
    classificacao_abc text,
    fator_correcao_teorico numeric,
    fator_correcao_real numeric,
    motivo_desvio text,
    codigo_erp_unidade text,
    turno text,
    faturamento_turno_reais numeric,
    cmv_percentual_realizado numeric
);
CREATE TABLE silver_v2.desperdicio_rdc216 (
    _source_file text,
    id_registro integer,
    data_registro date,
    id_filial integer,
    nome_filial text,
    turno text,
    tipo_descarte text,
    peso_kg numeric,
    custo_estimado_reais numeric,
    refeicoes_produzidas_pax integer,
    resto_ingesta_por_pax_gramas numeric,
    temp_afericao_celsius numeric,
    status_sanitario text,
    motivo_declarado text,
    codigo_erp_unidade text,
    refeicoes_servidas_pax integer,
    nome_prato text,
    causa_padronizada text,
    houve_transporte boolean,
    qtd_cubas_gn integer,
    grupo_alimentar text
);
CREATE TABLE silver_v2.termometria_rdc216 (
    _source_file text,
    id_afericao integer,
    data_registro date,
    hora_afericao time,
    id_filial integer,
    codigo_erp_unidade text,
    nome_filial text,
    turno text,
    equipamento text,
    cadeia_termica text,
    houve_transporte boolean,
    tempo_rota_min integer,
    temperatura_celsius numeric,
    limite_referencia text,
    conforme_rdc216 boolean,
    acao_corretiva text
);
CREATE TABLE silver_v2.cardapios_faturamento (
    _source_file text,
    id_cardapio integer,
    data_competencia date,
    dia_semana text,
    id_filial integer,
    codigo_erp_unidade text,
    nome_filial text,
    segmento_uan text,
    turno text,
    prato_principal text,
    guarnicao text,
    salada text,
    sobremesa text,
    pax_previsto integer,
    pax_servido integer,
    preco_contrato_pax_reais numeric,
    faturamento_previsto_reais numeric,
    faturamento_real_reais numeric,
    custo_total_realizado_reais numeric,
    cmv_percentual numeric,
    margem_bruta_percentual numeric,
    semaforo_cmv text,
    semaforo_margem text
);
CREATE TABLE silver_v2.processamento_proteinas (
    _source_file text,
    data_processamento date,
    unidade_codigo text,
    turno text,
    tipo_proteina text,
    nome_proteina text,
    peso_bruto_kg numeric,
    peso_pos_descong_kg numeric,
    apara_kg numeric,
    rejeito_kg numeric,
    peso_limpo_kg numeric,
    perda_total_kg numeric,
    perda_pct numeric,
    fator_correcao_real numeric,
    limite_perda_pct numeric,
    status_perda text,
    id_filial integer,
    nome_filial text,
    fornecedor text,
    lote text
);
CREATE TABLE silver_v2.requisicoes_compras (
    _source_file text,
    tipo_movimento text,
    data_solicitacao date,
    unidade_codigo text,
    turno text,
    categoria_item text,
    nome_item text,
    unidade_medida text,
    saldo_estoque numeric,
    qtd_solicitada numeric,
    qtd_entregue numeric,
    qtd_pendente numeric,
    valor_unit_estimado numeric,
    valor_total_estimado numeric,
    id_filial integer,
    nome_filial text,
    estoque_minimo numeric,
    lote text,
    data_validade date,
    capacidade_embalagem_desc text
);
CREATE TABLE silver_v2.estoque_lotes (
    _source_file text,
    id_lote text,
    id_filial integer,
    codigo_erp_unidade text,
    nome_filial text,
    categoria_item text,
    nome_item text,
    unidade_medida text,
    capacidade_embalagem_desc text,
    lote text,
    fornecedor text,
    data_recebimento date,
    data_validade date,
    dias_para_vencer integer,
    saldo_lote numeric,
    estoque_minimo numeric,
    custo_unitario_reais numeric,
    valor_total_lote_reais numeric,
    status_estoque text
);
INSERT INTO silver_v2.filiais_pe(id_filial,nome_unidade) VALUES (20,'Centro');
INSERT INTO silver_v2.consumo_cmv(id_consumo,id_filial,data_competencia,nome_insumo,categoria_insumo,qtd_real_kg,cmv_orcado_reais,cmv_realizado_reais)
VALUES (1,20,'2026-01-02','Arroz','A',1,0,10);
INSERT INTO silver_v2.desperdicio_rdc216(id_registro,id_filial,data_registro,peso_kg)
VALUES (1,20,'2026-01-02',2);
INSERT INTO silver_v2.termometria_rdc216(id_afericao,id_filial,data_registro,hora_afericao,temperatura_celsius)
VALUES (1,20,'2026-01-02','12:15',60);
-- DDL inicial derivado das seções 2 a 6 do instalador, somente no laboratório.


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


UPDATE analytics.dim_tempo SET feriado=true;
UPDATE silver_v2.filiais_pe SET nome_unidade='Centro atualizado';
INSERT INTO silver_v2.filiais_pe(id_filial,nome_unidade) VALUES (10,'Nova'),(30,'Sul');
UPDATE silver_v2.consumo_cmv SET qtd_real_kg=3;
INSERT INTO silver_v2.consumo_cmv(id_consumo,id_filial,data_competencia,nome_insumo,categoria_insumo,qtd_real_kg,cmv_orcado_reais,cmv_realizado_reais)
VALUES (2,20,'2026-01-02','Arroz','B',-1,0,8),(3,10,'2026-01-04','Feijao','C',4,1,2);
UPDATE silver_v2.desperdicio_rdc216 SET peso_kg=7;
INSERT INTO silver_v2.desperdicio_rdc216(id_registro,id_filial,data_registro,peso_kg) VALUES (2,10,'2026-01-04',3);
UPDATE silver_v2.termometria_rdc216 SET temperatura_celsius=65;
INSERT INTO silver_v2.termometria_rdc216(id_afericao,id_filial,data_registro,hora_afericao,temperatura_celsius)
VALUES (2,10,'2026-01-04','09:10',NULL);
INSERT INTO silver_v2.estoque_lotes(data_recebimento) VALUES ('2025-12-31');
