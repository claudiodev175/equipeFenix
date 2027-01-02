\set ON_ERROR_STOP on
-- Fenix GastroCore - Quality Gate v2 (le silver_v2; grava SO silver_v2.quality_issues)
-- Regras G01-G20: base_v2_cesic/gate_v2/proposta_regras_gate_v2_2026-12-16.md
-- Severidade: ERRO = dado impossivel ou chave quebrada (bloqueia Gold); ALERTA = revisar; INFO = registrar.
-- O Gate NAO altera nenhum dado. Cada execucao substitui o resultado anterior (idempotente).
-- Codigo de saida: depois de gravar (COMMIT), se houver ERRO o script termina com erro (psql exit 3) = REPROVADO.

BEGIN;
CREATE TABLE IF NOT EXISTS silver_v2.quality_issues (
    tabela        text NOT NULL,
    id_registro   text,          -- id da linha (ou lote/data quando o arquivo nao tem id)
    regra         text NOT NULL,
    severidade    text NOT NULL CHECK (severidade IN ('ERRO','ALERTA','INFO')),
    coluna        text,
    valor         text,
    detalhe       text,
    executado_em  timestamptz NOT NULL DEFAULT now()
);
TRUNCATE silver_v2.quality_issues;

SET LOCAL search_path = silver_v2;

-- G01 id_filial existe em filiais_pe | G02 codigo ERP = ERP da filial
INSERT INTO quality_issues (tabela,id_registro,regra,severidade,coluna,valor,detalhe)
SELECT x.t, x.id, 'G01_FILIAL_INEXISTENTE','ERRO','id_filial', x.id_filial::text, 'id_filial ausente em filiais_pe'
FROM (SELECT 'consumo_cmv' t, id_consumo::text id, id_filial FROM consumo_cmv
      UNION ALL SELECT 'desperdicio_rdc216', id_registro::text, id_filial FROM desperdicio_rdc216
      UNION ALL SELECT 'cardapios_faturamento', id_cardapio::text, id_filial FROM cardapios_faturamento
      UNION ALL SELECT 'processamento_proteinas', lote, id_filial FROM processamento_proteinas
      UNION ALL SELECT 'requisicoes_compras', lote, id_filial FROM requisicoes_compras
      UNION ALL SELECT 'estoque_lotes', id_lote, id_filial FROM estoque_lotes
      UNION ALL SELECT 'termometria_rdc216', id_afericao::text, id_filial FROM termometria_rdc216) x
WHERE x.id_filial IS NULL OR NOT EXISTS (SELECT 1 FROM filiais_pe f WHERE f.id_filial = x.id_filial);

INSERT INTO quality_issues (tabela,id_registro,regra,severidade,coluna,valor,detalhe)
SELECT x.t, x.id, 'G02_ERP_DIVERGE_DA_FILIAL','ERRO', x.col, x.c, 'esperado ' || f.codigo_erp_unidade
FROM (SELECT 'consumo_cmv' t, id_consumo::text id, id_filial, codigo_erp_unidade c, 'codigo_erp_unidade' col FROM consumo_cmv
      UNION ALL SELECT 'desperdicio_rdc216', id_registro::text, id_filial, codigo_erp_unidade, 'codigo_erp_unidade' FROM desperdicio_rdc216
      UNION ALL SELECT 'cardapios_faturamento', id_cardapio::text, id_filial, codigo_erp_unidade, 'codigo_erp_unidade' FROM cardapios_faturamento
      UNION ALL SELECT 'processamento_proteinas', lote, id_filial, unidade_codigo, 'unidade_codigo' FROM processamento_proteinas
      UNION ALL SELECT 'requisicoes_compras', lote, id_filial, unidade_codigo, 'unidade_codigo' FROM requisicoes_compras
      UNION ALL SELECT 'estoque_lotes', id_lote, id_filial, codigo_erp_unidade, 'codigo_erp_unidade' FROM estoque_lotes
      UNION ALL SELECT 'termometria_rdc216', id_afericao::text, id_filial, codigo_erp_unidade, 'codigo_erp_unidade' FROM termometria_rdc216) x
JOIN filiais_pe f USING (id_filial)
WHERE x.c IS DISTINCT FROM f.codigo_erp_unidade;

-- G03 nome_filial = cadastro
INSERT INTO quality_issues (tabela,id_registro,regra,severidade,coluna,valor,detalhe)
SELECT x.t, x.id, 'G03_NOME_FILIAL_DIVERGE','ALERTA','nome_filial', x.n, 'cadastro: ' || f.nome_unidade
FROM (SELECT 'consumo_cmv' t, id_consumo::text id, id_filial, nome_filial n FROM consumo_cmv
      UNION ALL SELECT 'desperdicio_rdc216', id_registro::text, id_filial, nome_filial FROM desperdicio_rdc216
      UNION ALL SELECT 'cardapios_faturamento', id_cardapio::text, id_filial, nome_filial FROM cardapios_faturamento
      UNION ALL SELECT 'processamento_proteinas', lote, id_filial, nome_filial FROM processamento_proteinas
      UNION ALL SELECT 'requisicoes_compras', lote, id_filial, nome_filial FROM requisicoes_compras
      UNION ALL SELECT 'estoque_lotes', id_lote, id_filial, nome_filial FROM estoque_lotes
      UNION ALL SELECT 'termometria_rdc216', id_afericao::text, id_filial, nome_filial FROM termometria_rdc216) x
JOIN filiais_pe f USING (id_filial)
WHERE x.n IS DISTINCT FROM f.nome_unidade;

-- G04 quantidades negativas (ERRO) e custo unitario zero (ALERTA)
INSERT INTO quality_issues (tabela,id_registro,regra,severidade,coluna,valor,detalhe)
SELECT t, id, 'G04_VALOR_NEGATIVO','ERRO', col, v::text, 'quantidade, peso, custo ou tempo nao pode ser negativo'
FROM (SELECT 'consumo_cmv' t, id_consumo::text id, 'qtd_real_kg' col, qtd_real_kg v FROM consumo_cmv
      UNION ALL SELECT 'desperdicio_rdc216', id_registro::text, 'peso_kg', peso_kg FROM desperdicio_rdc216
      UNION ALL SELECT 'processamento_proteinas', lote, 'apara_kg', apara_kg FROM processamento_proteinas
      UNION ALL SELECT 'processamento_proteinas', lote, 'perda_total_kg', perda_total_kg FROM processamento_proteinas
      UNION ALL SELECT 'requisicoes_compras', lote, 'qtd_pendente', qtd_pendente FROM requisicoes_compras
      UNION ALL SELECT 'estoque_lotes', id_lote, 'saldo_lote', saldo_lote FROM estoque_lotes
      UNION ALL SELECT 'termometria_rdc216', id_afericao::text, 'tempo_rota_min', tempo_rota_min FROM termometria_rdc216
      UNION ALL SELECT 'cardapios_faturamento', id_cardapio::text, 'custo_total_realizado_reais', custo_total_realizado_reais FROM cardapios_faturamento) x
WHERE v < 0;

INSERT INTO quality_issues (tabela,id_registro,regra,severidade,coluna,valor,detalhe)
SELECT 'consumo_cmv', id_consumo::text, 'G04B_CUSTO_UNITARIO_ZERO','ALERTA','custo_unitario_kg','0','custo zero zera o CMV do item'
FROM consumo_cmv WHERE custo_unitario_kg = 0;

-- G05 temperatura fisicamente impossivel
INSERT INTO quality_issues (tabela,id_registro,regra,severidade,coluna,valor,detalhe)
SELECT t, id, 'G05_TEMPERATURA_IMPOSSIVEL','ERRO', col, v::text, 'fora de -30 a 100 C'
FROM (SELECT 'termometria_rdc216' t, id_afericao::text id, 'temperatura_celsius' col, temperatura_celsius v FROM termometria_rdc216
      UNION ALL SELECT 'desperdicio_rdc216', id_registro::text, 'temp_afericao_celsius', temp_afericao_celsius FROM desperdicio_rdc216) x
WHERE v NOT BETWEEN -30 AND 100;

-- G06 nulos em campos de calculo (ausente nao e zero; nao imputar)
INSERT INTO quality_issues (tabela,id_registro,regra,severidade,coluna,valor,detalhe)
SELECT t, id, 'G06_CAMPO_OBRIGATORIO_NULO','ALERTA', col, NULL, 'valor ausente; nao imputar'
FROM (SELECT 'termometria_rdc216' t, id_afericao::text id, 'temperatura_celsius' col FROM termometria_rdc216 WHERE temperatura_celsius IS NULL
      UNION ALL SELECT 'desperdicio_rdc216', id_registro::text, 'temp_afericao_celsius' FROM desperdicio_rdc216 WHERE temp_afericao_celsius IS NULL AND tipo_descarte NOT LIKE 'Resto%'
      UNION ALL SELECT 'desperdicio_rdc216', id_registro::text, 'custo_estimado_reais' FROM desperdicio_rdc216 WHERE custo_estimado_reais IS NULL
      UNION ALL SELECT 'desperdicio_rdc216', id_registro::text, 'refeicoes_servidas_pax' FROM desperdicio_rdc216 WHERE refeicoes_servidas_pax IS NULL
      UNION ALL SELECT 'processamento_proteinas', coalesce(lote, data_processamento::text), 'fornecedor' FROM processamento_proteinas WHERE fornecedor IS NULL
      UNION ALL SELECT 'processamento_proteinas', coalesce(lote, data_processamento::text), 'lote' FROM processamento_proteinas WHERE lote IS NULL
      UNION ALL SELECT 'requisicoes_compras', lote, 'data_validade' FROM requisicoes_compras WHERE data_validade IS NULL
      UNION ALL SELECT 'cardapios_faturamento', id_cardapio::text, 'custo_total_realizado_reais' FROM cardapios_faturamento WHERE custo_total_realizado_reais IS NULL) x;

-- G07 PB >= PL e FC >= 1 (SRS / P05)
INSERT INTO quality_issues (tabela,id_registro,regra,severidade,coluna,valor,detalhe)
SELECT 'processamento_proteinas', coalesce(lote, data_processamento::text), 'G07_PB_MENOR_QUE_PL','ERRO','peso_limpo_kg', peso_limpo_kg::text, 'peso_bruto_kg = ' || peso_bruto_kg
FROM processamento_proteinas WHERE peso_bruto_kg < peso_limpo_kg;
INSERT INTO quality_issues (tabela,id_registro,regra,severidade,coluna,valor,detalhe)
SELECT t, id, 'G07_FC_MENOR_QUE_1','ERRO','fator_correcao_real', v::text, 'FC real deve ser >= 1,00'
FROM (SELECT 'processamento_proteinas' t, coalesce(lote, data_processamento::text) id, fator_correcao_real v FROM processamento_proteinas
      UNION ALL SELECT 'consumo_cmv', id_consumo::text, fator_correcao_real FROM consumo_cmv) x
WHERE v < 1;

-- G08 formulas oficiais de proteina (P05)
INSERT INTO quality_issues (tabela,id_registro,regra,severidade,coluna,valor,detalhe)
SELECT 'processamento_proteinas', coalesce(lote, data_processamento::text), r, 'ALERTA', c, v, d FROM (
  SELECT lote, data_processamento, 'G08_PERDA_DIFERE_PB_MENOS_PL' r, 'perda_total_kg' c, perda_total_kg::text v, 'PB - PL = ' || (peso_bruto_kg - peso_limpo_kg) d,
         abs(perda_total_kg - (peso_bruto_kg - peso_limpo_kg)) > 0.01 falha FROM processamento_proteinas
  UNION ALL SELECT lote, data_processamento, 'G08_PL_DIFERE_DESCONG_MENOS_APARA_REJEITO', 'peso_limpo_kg', peso_limpo_kg::text,
         'PDescong - apara - rejeito = ' || (peso_pos_descong_kg - apara_kg - rejeito_kg),
         abs(peso_limpo_kg - (peso_pos_descong_kg - apara_kg - rejeito_kg)) > 0.01 FROM processamento_proteinas
  UNION ALL SELECT lote, data_processamento, 'G08_PERDA_PCT_DIFERE', 'perda_pct', perda_pct::text, 'perda/PB*100 = ' || round(perda_total_kg / peso_bruto_kg * 100, 2),
         abs(perda_pct - perda_total_kg / peso_bruto_kg * 100) > 0.1 FROM processamento_proteinas WHERE peso_bruto_kg > 0
  UNION ALL SELECT lote, data_processamento, 'G08_FC_DIFERE_PB_SOBRE_PL', 'fator_correcao_real', fator_correcao_real::text, 'PB/PL = ' || round(peso_bruto_kg / peso_limpo_kg, 3),
         abs(fator_correcao_real - peso_bruto_kg / peso_limpo_kg) > 0.02 FROM processamento_proteinas WHERE peso_limpo_kg > 0
) z WHERE falha;

-- G09 status_perda coerente com perda x limite (P05)
INSERT INTO quality_issues (tabela,id_registro,regra,severidade,coluna,valor,detalhe)
SELECT 'processamento_proteinas', coalesce(lote, data_processamento::text), 'G09_STATUS_PERDA_INCOERENTE','ALERTA','status_perda', status_perda,
       'perda_pct ' || perda_pct || ' x limite ' || limite_perda_pct
FROM processamento_proteinas
WHERE (status_perda = 'DENTRO_DA_META' AND perda_pct > limite_perda_pct)
   OR (status_perda <> 'DENTRO_DA_META' AND perda_pct <= limite_perda_pct);

-- G10 aritmetica de compras
INSERT INTO quality_issues (tabela,id_registro,regra,severidade,coluna,valor,detalhe)
SELECT 'requisicoes_compras', lote, r, 'ALERTA', c, v, d FROM (
  SELECT lote, 'G10_SOLICITADA_DIFERE_ENTREGUE_MAIS_PENDENTE' r, 'qtd_solicitada' c, qtd_solicitada::text v, 'entregue + pendente = ' || (qtd_entregue + qtd_pendente) d,
         abs(qtd_solicitada - (qtd_entregue + qtd_pendente)) > 0.01 falha FROM requisicoes_compras
  UNION ALL SELECT lote, 'G10_TOTAL_DIFERE_QTD_VEZES_UNITARIO', 'valor_total_estimado', valor_total_estimado::text, 'solicitada x unitario = ' || (qtd_solicitada * valor_unit_estimado),
         abs(valor_total_estimado - qtd_solicitada * valor_unit_estimado) > 0.01 FROM requisicoes_compras
) z WHERE falha;

-- G11 aritmetica do CMV (tolerancia relativa de 1%: o custo unitario vem arredondado)
INSERT INTO quality_issues (tabela,id_registro,regra,severidade,coluna,valor,detalhe)
SELECT 'consumo_cmv', id_consumo::text, r, 'INFO', c, v, d FROM (
  SELECT id_consumo, 'G11_CMV_ORCADO_DIFERE' r, 'cmv_orcado_reais' c, cmv_orcado_reais::text v, 'previsto x custo = ' || (qtd_prevista_kg * custo_unitario_kg) d,
         abs(cmv_orcado_reais - qtd_prevista_kg * custo_unitario_kg) > 0.01 * abs(qtd_prevista_kg * custo_unitario_kg) + 0.01 falha FROM consumo_cmv
  UNION ALL SELECT id_consumo, 'G11_CMV_REALIZADO_DIFERE', 'cmv_realizado_reais', cmv_realizado_reais::text, 'real x custo = ' || (qtd_real_kg * custo_unitario_kg),
         abs(cmv_realizado_reais - qtd_real_kg * custo_unitario_kg) > 0.01 * abs(qtd_real_kg * custo_unitario_kg) + 0.01 FROM consumo_cmv
  UNION ALL SELECT id_consumo, 'G11_DESVIO_DIFERE', 'desvio_cmv_reais', desvio_cmv_reais::text, 'realizado - orcado = ' || (cmv_realizado_reais - cmv_orcado_reais),
         abs(desvio_cmv_reais - (cmv_realizado_reais - cmv_orcado_reais)) > 0.01 FROM consumo_cmv
) z WHERE falha;

-- G12 PAX servido (item 5 CESIC)
INSERT INTO quality_issues (tabela,id_registro,regra,severidade,coluna,valor,detalhe)
SELECT 'cardapios_faturamento', id_cardapio::text, r, 'ALERTA', 'pax_servido', pax_servido::text, d FROM (
  SELECT id_cardapio, pax_servido, 'G12_PAX_SERVIDO_ZERO' r, 'turno com cardapio e 0 servido' d FROM cardapios_faturamento WHERE pax_servido = 0
  UNION ALL SELECT id_cardapio, pax_servido, 'G12_PAX_SERVIDO_MAIOR_QUE_PREVISTO', 'previsto = ' || pax_previsto FROM cardapios_faturamento WHERE pax_servido > pax_previsto
) z;

-- G13 faturamento, CMV % e margem (item 4 CESIC)
INSERT INTO quality_issues (tabela,id_registro,regra,severidade,coluna,valor,detalhe)
SELECT 'cardapios_faturamento', id_cardapio::text, r, 'ALERTA', c, v, d FROM (
  SELECT c.id_cardapio, 'G13_FATURAMENTO_REAL_DIFERE' r, 'faturamento_real_reais' c, c.faturamento_real_reais::text v, 'servido x preco = ' || (c.pax_servido * c.preco_contrato_pax_reais) d,
         abs(c.faturamento_real_reais - c.pax_servido * c.preco_contrato_pax_reais) > 0.01 falha FROM cardapios_faturamento c
  UNION ALL SELECT c.id_cardapio, 'G13_FATURAMENTO_PREVISTO_DIFERE', 'faturamento_previsto_reais', c.faturamento_previsto_reais::text, 'previsto x preco = ' || (c.pax_previsto * c.preco_contrato_pax_reais),
         abs(c.faturamento_previsto_reais - c.pax_previsto * c.preco_contrato_pax_reais) > 0.01 FROM cardapios_faturamento c
  UNION ALL SELECT c.id_cardapio, 'G13_CMV_PCT_DIFERE', 'cmv_percentual', c.cmv_percentual::text, 'custo/faturamento*100 = ' || round(c.custo_total_realizado_reais / c.faturamento_real_reais * 100, 2),
         abs(c.cmv_percentual - c.custo_total_realizado_reais / c.faturamento_real_reais * 100) > 0.1 FROM cardapios_faturamento c WHERE c.faturamento_real_reais > 0
  UNION ALL SELECT c.id_cardapio, 'G13_MARGEM_DIFERE', 'margem_bruta_percentual', c.margem_bruta_percentual::text, '100 - CMV% = ' || (100 - c.cmv_percentual),
         abs(c.margem_bruta_percentual - (100 - c.cmv_percentual)) > 0.1 FROM cardapios_faturamento c
  UNION ALL SELECT c.id_cardapio, 'G13_PRECO_DIFERE_CONTRATO', 'preco_contrato_pax_reais', c.preco_contrato_pax_reais::text, 'filial = ' || f.preco_contrato_pax_reais,
         c.preco_contrato_pax_reais <> f.preco_contrato_pax_reais FROM cardapios_faturamento c JOIN filiais_pe f USING (id_filial)
) z WHERE falha;

-- G14 semaforos = faixas oficiais (CMV: <=32 verde, <=36 ambar; margem: >55 verde, >=30 ambar)
INSERT INTO quality_issues (tabela,id_registro,regra,severidade,coluna,valor,detalhe)
SELECT 'cardapios_faturamento', id_cardapio::text, r, 'ALERTA', c, v, d FROM (
  SELECT id_cardapio, 'G14_SEMAFORO_CMV_DIFERE' r, 'semaforo_cmv' c, semaforo_cmv v, 'cmv ' || cmv_percentual d,
         semaforo_cmv IS DISTINCT FROM CASE WHEN cmv_percentual <= 32 THEN 'verde' WHEN cmv_percentual <= 36 THEN 'ambar' ELSE 'vermelho' END falha FROM cardapios_faturamento WHERE cmv_percentual IS NOT NULL
  UNION ALL SELECT id_cardapio, 'G14_SEMAFORO_MARGEM_DIFERE', 'semaforo_margem', semaforo_margem, 'margem ' || margem_bruta_percentual,
         semaforo_margem IS DISTINCT FROM CASE WHEN margem_bruta_percentual > 55 THEN 'verde' WHEN margem_bruta_percentual >= 30 THEN 'ambar' ELSE 'vermelho' END FROM cardapios_faturamento WHERE margem_bruta_percentual IS NOT NULL
) z WHERE falha;

-- G15 resto-ingesta: g/PAX por PAX servido e custo zero (itens 5 e 7)
INSERT INTO quality_issues (tabela,id_registro,regra,severidade,coluna,valor,detalhe)
SELECT 'desperdicio_rdc216', id_registro::text, 'G15_RESTO_G_PAX_DIFERE','ALERTA','resto_ingesta_por_pax_gramas', resto_ingesta_por_pax_gramas::text,
       'peso*1000/servidas = ' || round(peso_kg * 1000 / refeicoes_servidas_pax, 2)
FROM desperdicio_rdc216
WHERE tipo_descarte LIKE 'Resto%' AND refeicoes_servidas_pax > 0
  AND abs(resto_ingesta_por_pax_gramas - peso_kg * 1000 / refeicoes_servidas_pax) > 0.05;
INSERT INTO quality_issues (tabela,id_registro,regra,severidade,coluna,valor,detalhe)
SELECT 'desperdicio_rdc216', id_registro::text, 'G15_RESTO_COM_CUSTO','ALERTA','custo_estimado_reais', custo_estimado_reais::text, 'resto-ingesta deve ter custo 0 (custo ja esta no CMV)'
FROM desperdicio_rdc216 WHERE tipo_descarte LIKE 'Resto%' AND custo_estimado_reais <> 0;

-- G16 termometria: conforme_rdc216 coerente com o limite (item 8)
INSERT INTO quality_issues (tabela,id_registro,regra,severidade,coluna,valor,detalhe)
SELECT 'termometria_rdc216', id_afericao::text, 'G16_CONFORMIDADE_INCOERENTE','ALERTA','conforme_rdc216', conforme_rdc216::text,
       temperatura_celsius || ' C x ' || limite_referencia
FROM termometria_rdc216
WHERE temperatura_celsius IS NOT NULL
  AND conforme_rdc216 IS DISTINCT FROM CASE limite_referencia WHEN '>= 60.0 C' THEN temperatura_celsius >= 60 WHEN '>= 65.0 C' THEN temperatura_celsius >= 65
                                                                WHEN '<= 4.0 C' THEN temperatura_celsius <= 4 WHEN '<= 5.0 C' THEN temperatura_celsius <= 5 END;
INSERT INTO quality_issues (tabela,id_registro,regra,severidade,coluna,valor,detalhe)
SELECT 'termometria_rdc216', id_afericao::text, 'G16_NAO_CONFORME_SEM_ACAO','ALERTA','acao_corretiva', acao_corretiva, 'nao conforme sem acao corretiva'
FROM termometria_rdc216 WHERE conforme_rdc216 = false AND acao_corretiva = 'Nenhuma';

-- G17 lotes e validade (P06)
INSERT INTO quality_issues (tabela,id_registro,regra,severidade,coluna,valor,detalhe)
SELECT t, id, r, 'ALERTA', c, v, d FROM (
  SELECT 'estoque_lotes' t, id_lote id, 'G17_VALIDADE_ANTES_DO_RECEBIMENTO' r, 'data_validade' c, data_validade::text v, 'recebimento ' || data_recebimento d FROM estoque_lotes WHERE data_validade < data_recebimento
  UNION ALL SELECT 'estoque_lotes', id_lote, 'G17_VALOR_LOTE_DIFERE', 'valor_total_lote_reais', valor_total_lote_reais::text, 'saldo x custo = ' || (saldo_lote * custo_unitario_reais)
         FROM estoque_lotes WHERE abs(valor_total_lote_reais - saldo_lote * custo_unitario_reais) > 0.01
  UNION ALL SELECT 'estoque_lotes', id_lote, 'G17_STATUS_VENCIDO_INCOERENTE', 'status_estoque', status_estoque, 'dias_para_vencer ' || dias_para_vencer
         FROM estoque_lotes WHERE (status_estoque = 'vencido') <> (dias_para_vencer < 0)
  UNION ALL SELECT 'requisicoes_compras', lote, 'G17_VALIDADE_ANTES_DA_SOLICITACAO', 'data_validade', data_validade::text, 'solicitacao ' || data_solicitacao
         FROM requisicoes_compras WHERE data_validade < data_solicitacao
) z;

-- G18 unidade de medida (P03)
INSERT INTO quality_issues (tabela,id_registro,regra,severidade,coluna,valor,detalhe)
SELECT t, id, 'G18_UNIDADE_FORA_DO_DOMINIO','ERRO','unidade_medida', u, 'dominio: KG, UN, GL'
FROM (SELECT 'requisicoes_compras' t, lote id, unidade_medida u FROM requisicoes_compras
      UNION ALL SELECT 'estoque_lotes', id_lote, unidade_medida FROM estoque_lotes) x
WHERE u IS NULL OR u NOT IN ('KG','UN','GL');
INSERT INTO quality_issues (tabela,id_registro,regra,severidade,coluna,valor,detalhe)
SELECT 'requisicoes_compras', lote, 'G18_AZEITE_FRACIONADO','INFO','unidade_medida', unidade_medida, 'embalagem: ' || capacidade_embalagem_desc || ' (CESIC: UN = frasco 500 ml)'
FROM requisicoes_compras WHERE nome_item = 'Azeite Composto' AND unidade_medida <> 'GL';

-- G19 datas dentro da janela 18/06 a 14/12/2026
INSERT INTO quality_issues (tabela,id_registro,regra,severidade,coluna,valor,detalhe)
SELECT t, id, 'G19_DATA_FORA_DA_JANELA','ERRO', c, d::text, 'janela 2026-06-18 a 2026-12-14'
FROM (SELECT 'consumo_cmv' t, id_consumo::text id, 'data_competencia' c, data_competencia d FROM consumo_cmv
      UNION ALL SELECT 'desperdicio_rdc216', id_registro::text, 'data_registro', data_registro FROM desperdicio_rdc216
      UNION ALL SELECT 'cardapios_faturamento', id_cardapio::text, 'data_competencia', data_competencia FROM cardapios_faturamento
      UNION ALL SELECT 'processamento_proteinas', coalesce(lote, data_processamento::text), 'data_processamento', data_processamento FROM processamento_proteinas
      UNION ALL SELECT 'requisicoes_compras', lote, 'data_solicitacao', data_solicitacao FROM requisicoes_compras
      UNION ALL SELECT 'termometria_rdc216', id_afericao::text, 'data_registro', data_registro FROM termometria_rdc216) x
WHERE d IS NULL OR d NOT BETWEEN DATE '2026-06-18' AND DATE '2026-12-14';

-- G20 PAX unico por data + filial + turno (regra 4 do projeto)
INSERT INTO quality_issues (tabela,id_registro,regra,severidade,coluna,valor,detalhe)
SELECT 'desperdicio_rdc216', data_registro || '|' || id_filial || '|' || turno, 'G20_PAX_VARIA_NO_TURNO','ALERTA','refeicoes_produzidas_pax/servidas_pax',
       array_to_string(array_agg(DISTINCT refeicoes_produzidas_pax), ',') || ' / ' || array_to_string(array_agg(DISTINCT refeicoes_servidas_pax), ','),
       'mais de um PAX no mesmo data + filial + turno'
FROM desperdicio_rdc216 GROUP BY data_registro, id_filial, turno
HAVING count(DISTINCT refeicoes_produzidas_pax) > 1 OR count(DISTINCT refeicoes_servidas_pax) > 1;
INSERT INTO quality_issues (tabela,id_registro,regra,severidade,coluna,valor,detalhe)
SELECT 'desperdicio_rdc216', d.data_registro || '|' || d.id_filial || '|' || d.turno, 'G20_PAX_DIFERE_DO_CARDAPIO','ALERTA','refeicoes_produzidas_pax/servidas_pax',
       d.refeicoes_produzidas_pax || ' / ' || d.refeicoes_servidas_pax, 'cardapio: ' || c.pax_previsto || ' / ' || c.pax_servido
FROM (SELECT DISTINCT data_registro, id_filial, turno, refeicoes_produzidas_pax, refeicoes_servidas_pax FROM desperdicio_rdc216) d
JOIN cardapios_faturamento c ON c.data_competencia = d.data_registro AND c.id_filial = d.id_filial AND c.turno = d.turno
WHERE c.pax_previsto IS DISTINCT FROM d.refeicoes_produzidas_pax OR c.pax_servido IS DISTINCT FROM d.refeicoes_servidas_pax;

COMMIT;

-- Resumo e veredito (depois do COMMIT: o resultado fica gravado mesmo se reprovar)
SELECT severidade, count(*) AS ocorrencias FROM silver_v2.quality_issues GROUP BY 1 ORDER BY 1;
DO $$
DECLARE n_erro int;
BEGIN
  SELECT count(*) INTO n_erro FROM silver_v2.quality_issues WHERE severidade = 'ERRO';
  IF n_erro > 0 THEN
    RAISE EXCEPTION 'GATE V2 REPROVADO: % ocorrencias de severidade ERRO (ver silver_v2.quality_issues)', n_erro;
  END IF;
  RAISE NOTICE 'GATE V2 APROVADO: nenhuma ocorrencia de severidade ERRO';
END $$;
