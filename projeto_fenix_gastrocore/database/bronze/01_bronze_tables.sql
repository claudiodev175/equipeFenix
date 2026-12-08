-- Fenix GastroCore
-- Bronze: preservacao dos cinco CSVs de origem.
-- Campos originais como TEXT para evitar transformacoes
-- durante a ingestao.

CREATE SCHEMA IF NOT EXISTS bronze;

CREATE TABLE IF NOT EXISTS bronze.desperdicio_rdc216 (
    id_registro TEXT,
    data_registro TEXT,
    id_filial TEXT,
    nome_filial TEXT,
    turno TEXT,
    tipo_descarte TEXT,
    peso_kg TEXT,
    custo_estimado_reais TEXT,
    refeicoes_produzidas_pax TEXT,
    resto_ingesta_por_pax_gramas TEXT,
    temp_afericao_celsius TEXT,
    status_sanitario TEXT,
    motivo_declarado TEXT,
    _loaded_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    _source_file TEXT NOT NULL DEFAULT 'gastrocore_desperdicio_rdc216.csv'
);

CREATE TABLE IF NOT EXISTS bronze.consumo_cmv (
    id_consumo TEXT,
    data_competencia TEXT,
    id_filial TEXT,
    nome_filial TEXT,
    categoria_insumo TEXT,
    nome_insumo TEXT,
    qtd_prevista_kg TEXT,
    qtd_real_kg TEXT,
    custo_unitario_kg TEXT,
    cmv_orcado_reais TEXT,
    cmv_realizado_reais TEXT,
    desvio_cmv_reais TEXT,
    desvio_cmv_percentual TEXT,
    classificacao_abc TEXT,
    fator_correcao_teorico TEXT,
    fator_correcao_real TEXT,
    motivo_desvio TEXT,
    _loaded_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    _source_file TEXT NOT NULL DEFAULT 'gastrocore_consumo_cmv.csv'
);

CREATE TABLE IF NOT EXISTS bronze.filiais_pe (
    id_filial TEXT,
    codigo_unidade TEXT,
    nome_unidade TEXT,
    regiao TEXT,
    cidade TEXT,
    uf TEXT,
    tipo_operacao TEXT,
    capacidade_refeicoes_dia TEXT,
    meta_cmv_percentual TEXT,
    responsavel_tecnica TEXT,
    status_operacional TEXT,
    _loaded_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    _source_file TEXT NOT NULL DEFAULT 'gastrocore_filiais_pe.csv'
);

CREATE TABLE IF NOT EXISTS bronze.processamento_proteinas (
    data_processamento TEXT,
    unidade_codigo TEXT,
    turno TEXT,
    tipo_proteina TEXT,
    nome_proteina TEXT,
    peso_bruto_kg TEXT,
    peso_pos_descong_kg TEXT,
    apara_kg TEXT,
    rejeito_kg TEXT,
    peso_limpo_kg TEXT,
    perda_total_kg TEXT,
    perda_pct TEXT,
    fator_correcao_real TEXT,
    limite_perda_pct TEXT,
    status_perda TEXT,
    _loaded_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    _source_file TEXT NOT NULL DEFAULT 'gastrocore_processamento_proteinas.csv'
);

CREATE TABLE IF NOT EXISTS bronze.requisicoes_compras (
    tipo_movimento TEXT,
    data_solicitacao TEXT,
    unidade_codigo TEXT,
    turno TEXT,
    categoria_item TEXT,
    nome_item TEXT,
    unidade_medida TEXT,
    saldo_estoque TEXT,
    qtd_solicitada TEXT,
    qtd_entregue TEXT,
    qtd_pendente TEXT,
    valor_unit_estimado TEXT,
    valor_total_estimado TEXT,
    _loaded_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    _source_file TEXT NOT NULL DEFAULT 'gastrocore_requisicoes_compras.csv'
);

COMMENT ON SCHEMA bronze IS
'Camada de ingestao e preservacao dos dados originais';
