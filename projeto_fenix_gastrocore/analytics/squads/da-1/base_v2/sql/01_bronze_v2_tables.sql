-- Fenix GastroCore - Bronze v2 (base CESIC de 6 meses, 18/06 a 14/12/2026)
-- Schema separado: NAO altera o schema bronze (v1, 91 registros auditados).
-- Todos os campos de origem como TEXT: a Bronze guarda o dado como veio.
-- Colunas e ordem copiadas dos cabecalhos dos CSVs (= gastrocore_schema.json v2.2.0).

CREATE SCHEMA IF NOT EXISTS bronze_v2;
COMMENT ON SCHEMA bronze_v2 IS 'Bronze v2: base CESIC 6 meses (schema.json v2.2.0), lote recebido em 16/12/2026';

CREATE TABLE IF NOT EXISTS bronze_v2.filiais_pe (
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
    codigo_erp_unidade TEXT,
    segmento_uan TEXT,
    preco_contrato_pax_reais TEXT,
    recebe_transporte_hotbox TEXT,
    _loaded_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    _source_file TEXT NOT NULL DEFAULT 'gastrocore_filiais_pe.csv'
);

CREATE TABLE IF NOT EXISTS bronze_v2.consumo_cmv (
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
    codigo_erp_unidade TEXT,
    turno TEXT,
    faturamento_turno_reais TEXT,
    cmv_percentual_realizado TEXT,
    _loaded_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    _source_file TEXT NOT NULL DEFAULT 'gastrocore_consumo_cmv.csv'
);

CREATE TABLE IF NOT EXISTS bronze_v2.desperdicio_rdc216 (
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
    codigo_erp_unidade TEXT,
    refeicoes_servidas_pax TEXT,
    nome_prato TEXT,
    causa_padronizada TEXT,
    houve_transporte TEXT,
    qtd_cubas_gn TEXT,
    grupo_alimentar TEXT,
    _loaded_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    _source_file TEXT NOT NULL DEFAULT 'gastrocore_desperdicio_rdc216.csv'
);

CREATE TABLE IF NOT EXISTS bronze_v2.processamento_proteinas (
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
    id_filial TEXT,
    nome_filial TEXT,
    fornecedor TEXT,
    lote TEXT,
    _loaded_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    _source_file TEXT NOT NULL DEFAULT 'gastrocore_processamento_proteinas.csv'
);

CREATE TABLE IF NOT EXISTS bronze_v2.requisicoes_compras (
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
    id_filial TEXT,
    nome_filial TEXT,
    estoque_minimo TEXT,
    lote TEXT,
    data_validade TEXT,
    capacidade_embalagem_desc TEXT,
    _loaded_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    _source_file TEXT NOT NULL DEFAULT 'gastrocore_requisicoes_compras.csv'
);

CREATE TABLE IF NOT EXISTS bronze_v2.cardapios_faturamento (
    id_cardapio TEXT,
    data_competencia TEXT,
    dia_semana TEXT,
    id_filial TEXT,
    codigo_erp_unidade TEXT,
    nome_filial TEXT,
    segmento_uan TEXT,
    turno TEXT,
    prato_principal TEXT,
    guarnicao TEXT,
    salada TEXT,
    sobremesa TEXT,
    pax_previsto TEXT,
    pax_servido TEXT,
    preco_contrato_pax_reais TEXT,
    faturamento_previsto_reais TEXT,
    faturamento_real_reais TEXT,
    custo_total_realizado_reais TEXT,
    cmv_percentual TEXT,
    margem_bruta_percentual TEXT,
    semaforo_cmv TEXT,
    semaforo_margem TEXT,
    _loaded_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    _source_file TEXT NOT NULL DEFAULT 'gastrocore_cardapios_faturamento.csv'
);

CREATE TABLE IF NOT EXISTS bronze_v2.estoque_lotes (
    id_lote TEXT,
    id_filial TEXT,
    codigo_erp_unidade TEXT,
    nome_filial TEXT,
    categoria_item TEXT,
    nome_item TEXT,
    unidade_medida TEXT,
    capacidade_embalagem_desc TEXT,
    lote TEXT,
    fornecedor TEXT,
    data_recebimento TEXT,
    data_validade TEXT,
    dias_para_vencer TEXT,
    saldo_lote TEXT,
    estoque_minimo TEXT,
    custo_unitario_reais TEXT,
    valor_total_lote_reais TEXT,
    status_estoque TEXT,
    _loaded_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    _source_file TEXT NOT NULL DEFAULT 'gastrocore_estoque_lotes.csv'
);

CREATE TABLE IF NOT EXISTS bronze_v2.termometria_rdc216 (
    id_afericao TEXT,
    data_registro TEXT,
    hora_afericao TEXT,
    id_filial TEXT,
    codigo_erp_unidade TEXT,
    nome_filial TEXT,
    turno TEXT,
    equipamento TEXT,
    cadeia_termica TEXT,
    houve_transporte TEXT,
    tempo_rota_min TEXT,
    temperatura_celsius TEXT,
    limite_referencia TEXT,
    conforme_rdc216 TEXT,
    acao_corretiva TEXT,
    _loaded_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    _source_file TEXT NOT NULL DEFAULT 'gastrocore_termometria_rdc216.csv'
);

