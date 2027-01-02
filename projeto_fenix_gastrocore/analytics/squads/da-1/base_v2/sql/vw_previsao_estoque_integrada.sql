CREATE SCHEMA IF NOT EXISTS analytics;

-- #31: saldo snapshot repetido por dia da semana; medida nao aditiva.
CREATE OR REPLACE VIEW analytics.vw_previsao_estoque_integrada AS
WITH estoque AS (
 SELECT id_filial,nome_item,data_referencia,
 SUM(saldo_utilizavel) AS saldo_estoque_candidato_kg,
 COUNT(*) AS lotes_kg_validos
 FROM analytics.vw_estoque_utilizavel
 WHERE unidade_medida='KG' AND classificacao_estoque='UTILIZAVEL'
 AND vencido_pela_data IS FALSE AND data_referencia=DATE '2026-12-14'
 GROUP BY 1,2,3
)
SELECT p.*,d.nome_item AS item_estoque_candidato,d.status_equivalencia,
 e.data_referencia AS data_referencia_estoque,e.saldo_estoque_candidato_kg,
 e.lotes_kg_validos,
 CASE WHEN d.status_equivalencia <> 'PROVISORIA' THEN d.status_equivalencia
 WHEN e.lotes_kg_validos IS NULL THEN 'SEM_SALDO_VALIDADO'
 ELSE 'INTEGRACAO_PROVISORIA' END AS status_integracao
FROM analytics.vw_previsao_sazonal p
LEFT JOIN analytics.vw_depara_insumos d USING(nome_insumo)
LEFT JOIN estoque e ON e.id_filial=p.id_filial AND e.nome_item=d.nome_item
 AND d.status_equivalencia='PROVISORIA' AND d.unidade_autorizada='KG';
COMMENT ON VIEW analytics.vw_previsao_estoque_integrada IS 'Integracao experimental; saldo snapshot nao aditivo por dia da semana; nao recomenda compras nem comprova equivalencia fisica.';
