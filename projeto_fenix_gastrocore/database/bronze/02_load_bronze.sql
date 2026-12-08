\set ON_ERROR_STOP on

BEGIN;

TRUNCATE TABLE
    bronze.desperdicio_rdc216,
    bronze.consumo_cmv,
    bronze.filiais_pe,
    bronze.processamento_proteinas,
    bronze.requisicoes_compras;

\copy bronze.desperdicio_rdc216 (id_registro,data_registro,id_filial,nome_filial,turno,tipo_descarte,peso_kg,custo_estimado_reais,refeicoes_produzidas_pax,resto_ingesta_por_pax_gramas,temp_afericao_celsius,status_sanitario,motivo_declarado) FROM '/tmp/gastrocore_desperdicio_rdc216.csv' WITH (FORMAT CSV, HEADER TRUE, ENCODING 'UTF8');

\copy bronze.consumo_cmv (id_consumo,data_competencia,id_filial,nome_filial,categoria_insumo,nome_insumo,qtd_prevista_kg,qtd_real_kg,custo_unitario_kg,cmv_orcado_reais,cmv_realizado_reais,desvio_cmv_reais,desvio_cmv_percentual,classificacao_abc,fator_correcao_teorico,fator_correcao_real,motivo_desvio) FROM '/tmp/gastrocore_consumo_cmv.csv' WITH (FORMAT CSV, HEADER TRUE, ENCODING 'UTF8');

\copy bronze.filiais_pe (id_filial,codigo_unidade,nome_unidade,regiao,cidade,uf,tipo_operacao,capacidade_refeicoes_dia,meta_cmv_percentual,responsavel_tecnica,status_operacional) FROM '/tmp/gastrocore_filiais_pe.csv' WITH (FORMAT CSV, HEADER TRUE, ENCODING 'UTF8');

\copy bronze.processamento_proteinas (data_processamento,unidade_codigo,turno,tipo_proteina,nome_proteina,peso_bruto_kg,peso_pos_descong_kg,apara_kg,rejeito_kg,peso_limpo_kg,perda_total_kg,perda_pct,fator_correcao_real,limite_perda_pct,status_perda) FROM '/tmp/gastrocore_processamento_proteinas.csv' WITH (FORMAT CSV, HEADER TRUE, ENCODING 'UTF8');

\copy bronze.requisicoes_compras (tipo_movimento,data_solicitacao,unidade_codigo,turno,categoria_item,nome_item,unidade_medida,saldo_estoque,qtd_solicitada,qtd_entregue,qtd_pendente,valor_unit_estimado,valor_total_estimado) FROM '/tmp/gastrocore_requisicoes_compras.csv' WITH (FORMAT CSV, HEADER TRUE, ENCODING 'UTF8');

COMMIT;