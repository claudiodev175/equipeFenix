-- Executar com ON_ERROR_STOP=1, na mesma transacao da instalacao.
WITH v AS (SELECT * FROM analytics.vw_previsao_estoque_integrada),
s AS (SELECT DISTINCT id_filial,nome_insumo,saldo_estoque_candidato_kg FROM v WHERE status_integracao='INTEGRACAO_PROVISORIA'),
checks AS (
 SELECT 'grao_previsao' AS teste, (SELECT count(*)=420 AND count(DISTINCT (id_filial,nome_insumo,dia_semana_iso))=420 FROM v) AS ok,'420 grupos unicos' AS detalhe
 UNION ALL SELECT 'previsao_preservada', NOT EXISTS (SELECT id_filial,nome_insumo,dia_semana_iso,dias_observados,previsao_sazonal_kg,media_simples_kg,inicio_historico,fim_historico FROM analytics.vw_previsao_sazonal EXCEPT SELECT id_filial,nome_insumo,dia_semana_iso,dias_observados,previsao_sazonal_kg,media_simples_kg,inicio_historico,fim_historico FROM v),'sem perda de grupos ou valores'
 UNION ALL SELECT 'depara', (SELECT count(*)=12 AND count(*) FILTER(WHERE status_equivalencia='PROVISORIA')=2 AND count(*) FILTER(WHERE status_equivalencia='PENDENTE')=3 FROM analytics.vw_depara_insumos),'12 insumos, 2 provisorios, 3 pendentes'
 UNION ALL SELECT 'cobertura', (SELECT count(*) FILTER(WHERE status_integracao='INTEGRACAO_PROVISORIA')=70 AND count(*) FILTER(WHERE saldo_estoque_candidato_kg IS NULL)=350 FROM v),'70 grupos integrados, 350 sem saldo'
 UNION ALL SELECT 'saldo_sem_duplicacao', (SELECT count(*)=10 AND sum(saldo_estoque_candidato_kg)=2036 FROM s),'10 pares, 2036 KG sem repetir dias'
 UNION ALL SELECT 'escopo', NOT EXISTS (SELECT 1 FROM v WHERE saldo_estoque_candidato_kg IS NOT NULL AND (nome_insumo NOT IN ('Arroz Parboilizado Tipo 1','Feijao Carioca Selecionado') OR status_equivalencia IS DISTINCT FROM 'PROVISORIA')),'somente arroz e feijao'
 UNION ALL SELECT 'saldo_por_filial', NOT EXISTS (SELECT 1 FROM s WHERE saldo_estoque_candidato_kg IS DISTINCT FROM (SELECT sum(e.saldo_lote) FROM analytics.vw_estoque_utilizavel e JOIN analytics.vw_depara_insumos d ON d.nome_item=e.nome_item WHERE d.nome_insumo=s.nome_insumo AND e.id_filial=s.id_filial AND e.unidade_medida='KG' AND e.classificacao_estoque='UTILIZAVEL' AND e.data_validade>=DATE '2026-12-14' AND e.data_referencia=DATE '2026-12-14')),'reconciliacao independente por filial e produto; exclui UN e vencidos'
 UNION ALL SELECT 'lote_EST_0038', EXISTS (SELECT 1 FROM silver_v2.estoque_lotes WHERE id_lote='EST-0038' AND unidade_medida='UN' AND saldo_lote=162),'unidade original preservada'
)
INSERT INTO pg_temp.aceite_resultados (teste, ok, detalhe)
SELECT teste, COALESCE(ok,false), detalhe FROM checks ORDER BY teste;
