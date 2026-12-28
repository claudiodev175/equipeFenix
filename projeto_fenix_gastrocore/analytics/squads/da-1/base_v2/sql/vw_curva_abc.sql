CREATE SCHEMA IF NOT EXISTS analytics;

-- Issue #29 | S3-06 | Fenix GastroCore | 2026-12-28
-- Fonte: silver_v2.consumo_cmv. Classificacao global por insumo.
-- Executar via psql -v ON_ERROR_STOP=1 -f <arquivo>.
-- Instalacao idempotente: preserva objetos compativeis.

CREATE OR REPLACE VIEW analytics.vw_curva_abc AS
WITH insumos AS (
    SELECT nome_insumo, COUNT(*) AS total_lancamentos,
           SUM(cmv_realizado_reais)::numeric AS cmv_realizado_reais
    FROM silver_v2.consumo_cmv GROUP BY nome_insumo
), acumulados AS (
    SELECT *, ROW_NUMBER() OVER (ORDER BY cmv_realizado_reais DESC, nome_insumo) AS posicao,
           SUM(cmv_realizado_reais) OVER () AS cmv_total_reais,
           SUM(cmv_realizado_reais) OVER (ORDER BY cmv_realizado_reais DESC, nome_insumo
               ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS cmv_acumulado_reais
    FROM insumos
)
SELECT posicao, nome_insumo, total_lancamentos, cmv_realizado_reais,
       cmv_total_reais, cmv_acumulado_reais,
       100 * cmv_realizado_reais / NULLIF(cmv_total_reais, 0) AS participacao_pct,
       100 * cmv_acumulado_reais / NULLIF(cmv_total_reais, 0) AS acumulado_pct,
       CASE WHEN cmv_acumulado_reais <= cmv_total_reais * 0.80 THEN 'A'
            WHEN cmv_acumulado_reais <= cmv_total_reais * 0.95 THEN 'B'
            ELSE 'C' END AS classificacao_abc_calculada
FROM acumulados;
CREATE OR REPLACE VIEW analytics.vw_curva_abc_divergencias AS
SELECT c.id_consumo, c.data_competencia, c.id_filial, c.turno, c.nome_insumo,
       c.classificacao_abc AS classificacao_abc_origem,
       a.classificacao_abc_calculada, c.cmv_realizado_reais
FROM silver_v2.consumo_cmv c
JOIN analytics.vw_curva_abc a ON c.nome_insumo = a.nome_insumo
WHERE UPPER(BTRIM(c.classificacao_abc)) IS DISTINCT FROM ('CURVA ' || a.classificacao_abc_calculada);
COMMENT ON VIEW analytics.vw_curva_abc IS
'Issue 29 - S3-06. Curva ABC do CMV realizado por insumo, base v2, acumulado posterior 80/15/5.';
COMMENT ON VIEW analytics.vw_curva_abc_divergencias IS
'Issue 29 - S3-06. Auditoria dos lancamentos divergentes entre a classificacao ABC original e a recalculada.';
