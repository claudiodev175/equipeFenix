CREATE SCHEMA IF NOT EXISTS analytics;

-- S3-08 / #31 | 2026-12-28 | Snapshot candidato de 2026-12-14.
CREATE OR REPLACE VIEW analytics.vw_estoque_utilizavel AS
WITH classificados AS (
 SELECT e.*, DATE '2026-12-14' AS data_referencia,
        data_validade - DATE '2026-12-14' AS dias_recalculados,
        data_validade < DATE '2026-12-14' AS vencido_pela_data,
        CASE WHEN data_validade IS NULL OR data_recebimento IS NULL
                    OR data_validade < data_recebimento
                    OR data_recebimento > DATE '2026-12-14' THEN 'DATA_INCONSISTENTE'
             WHEN saldo_lote IS NULL OR saldo_lote < 0 THEN 'SALDO_INCONSISTENTE'
             WHEN data_validade < DATE '2026-12-14' THEN 'VENCIDO'
             WHEN unidade_medida IS NULL OR unidade_medida NOT IN ('KG','UN','GL') THEN 'UNIDADE_INCONSISTENTE'
             ELSE 'UTILIZAVEL' END AS classificacao_estoque
 FROM silver_v2.estoque_lotes e
)
SELECT c.*, CASE WHEN classificacao_estoque='UTILIZAVEL' THEN saldo_lote ELSE 0::numeric END AS saldo_utilizavel
FROM classificados c;
COMMENT ON VIEW analytics.vw_estoque_utilizavel IS 'S3-08: saldo candidato por lote e unidade em 14/12/2026 (referencia inferida); nao representa inventario fisico atual.';
