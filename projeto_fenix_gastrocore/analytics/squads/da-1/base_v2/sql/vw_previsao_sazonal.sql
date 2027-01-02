CREATE SCHEMA IF NOT EXISTS analytics;

-- S3-08 / #31 | 2026-12-28 | Base v2 | Previsao condicional em kg.
-- Executar em transacao conjunta com estoque e testes. Instalacao idempotente.
CREATE OR REPLACE VIEW analytics.vw_previsao_sazonal AS
WITH diario AS (
 SELECT id_filial, nome_insumo, data_competencia,
        SUM(qtd_real_kg) AS consumo_kg,
        COUNT(*) FILTER (WHERE qtd_real_kg IS NULL OR qtd_real_kg < 0
                         OR id_consumo IN (1641,1649,3981)) AS invalidos
 FROM silver_v2.consumo_cmv
 WHERE data_competencia BETWEEN DATE '2026-06-18' AND DATE '2026-12-14'
 GROUP BY 1,2,3
), validos AS (
 SELECT *, EXTRACT(ISODOW FROM data_competencia)::int AS dia_semana_iso
 FROM diario WHERE invalidos=0
), simples AS (
 SELECT id_filial,nome_insumo, AVG(consumo_kg) AS media_simples_kg
 FROM validos GROUP BY 1,2
)
SELECT v.id_filial,v.nome_insumo,v.dia_semana_iso,
       COUNT(*) AS dias_observados,
       AVG(v.consumo_kg) AS previsao_sazonal_kg,
       s.media_simples_kg,
       DATE '2026-06-18' AS inicio_historico,
       DATE '2026-12-14' AS fim_historico
FROM validos v JOIN simples s USING(id_filial,nome_insumo)
GROUP BY 1,2,3,s.media_simples_kg;
COMMENT ON VIEW analytics.vw_previsao_sazonal IS 'S3-08: media semanal condicional aos dias observados; base sintetica v2; sem integracao com estoque.';
