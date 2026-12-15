-- Fenix GastroCore | DA-1 | Views dos indicadores IND-01 a IND-06 no schema analytics
-- Segunda via de conferencia do indicadores_silver.py (le a Silver do PostgreSQL).
-- So cria views: nao altera, nao apaga e nao copia dados. Reexecutavel (CREATE OR REPLACE).
-- Rodar PRIMEIRO no banco de teste; no banco oficial so com autorizacao do Well.
-- Regras: PAX 1x por data + filial + turno; nada de imputacao; cada indicador usa um so periodo.

BEGIN;

-- PAX do turno (1x por data + filial + turno)
CREATE OR REPLACE VIEW analytics.vw_pax_turno AS
SELECT data_registro, id_filial, turno,
       MAX(refeicoes_produzidas_pax) AS pax,
       COUNT(DISTINCT refeicoes_produzidas_pax) AS valores_pax_distintos  -- deve ser 1
FROM silver.gastrocore_desperdicio_rdc216_silver
GROUP BY data_registro, id_filial, turno;

-- IND-01 Sobra limpa por refeicao, por filial (linha GLOBAL com id_filial nulo)
CREATE OR REPLACE VIEW analytics.vw_ind01_sobra_limpa AS
WITH t AS (
  SELECT d.data_registro, d.id_filial, d.turno,
         SUM(d.peso_kg) AS peso_kg, SUM(d.custo_estimado_reais) AS custo_reais
  FROM silver.gastrocore_desperdicio_rdc216_silver d
  WHERE d.tipo_descarte LIKE 'Sobra Limpa%'
  GROUP BY d.data_registro, d.id_filial, d.turno
)
SELECT t.id_filial::text AS id_filial, COUNT(*) AS turnos, SUM(p.pax) AS pax,
       SUM(t.peso_kg) AS peso_kg, SUM(t.custo_reais) AS custo_reais,
       SUM(t.peso_kg) * 1000 / SUM(p.pax) AS g_por_pax,
       SUM(t.custo_reais) * 1000 / SUM(p.pax) AS reais_por_1000_pax
FROM t JOIN analytics.vw_pax_turno p USING (data_registro, id_filial, turno)
GROUP BY GROUPING SETS ((t.id_filial), ());

-- IND-02 Resto-ingesta por refeicao (meta CESIC <= 35 g/PAX), por turno
CREATE OR REPLACE VIEW analytics.vw_ind02_resto_ingesta_turno AS
SELECT d.data_registro, d.id_filial, d.turno, SUM(d.peso_kg) AS peso_kg, p.pax,
       SUM(d.peso_kg) * 1000 / p.pax AS g_por_pax,
       SUM(d.peso_kg) * 1000 / p.pax > 35 AS acima_meta
FROM silver.gastrocore_desperdicio_rdc216_silver d
JOIN analytics.vw_pax_turno p USING (data_registro, id_filial, turno)
WHERE d.tipo_descarte LIKE 'Resto Ingesta%'
GROUP BY d.data_registro, d.id_filial, d.turno, p.pax;

CREATE OR REPLACE VIEW analytics.vw_ind02_resto_ingesta AS
SELECT id_filial::text AS id_filial, COUNT(*) AS turnos,
       COUNT(*) FILTER (WHERE acima_meta) AS turnos_acima_35g,
       SUM(pax) AS pax, SUM(peso_kg) AS peso_kg,
       SUM(peso_kg) * 1000 / SUM(pax) AS g_por_pax
FROM analytics.vw_ind02_resto_ingesta_turno
GROUP BY GROUPING SETS ((id_filial), ());

-- IND-03 Custo do desperdicio registrado por tipo
CREATE OR REPLACE VIEW analytics.vw_ind03_custo_desperdicio AS
SELECT tipo_descarte, COUNT(*) AS registros, SUM(peso_kg) AS peso_kg,
       SUM(custo_estimado_reais) AS custo_reais,
       100 * SUM(custo_estimado_reais) / SUM(SUM(custo_estimado_reais)) OVER () AS participacao_custo_pct
FROM silver.gastrocore_desperdicio_rdc216_silver
GROUP BY tipo_descarte;

-- IND-04 Curva ABC do desvio de CMV por insumo (A ate cruzar 80 %, B ate cruzar 95 %)
CREATE OR REPLACE VIEW analytics.vw_ind04_abc_desvio_cmv AS
WITH i AS (
  SELECT nome_insumo, SUM(desvio_cmv_reais) AS desvio_cmv_reais
  FROM silver.gastrocore_consumo_cmv_silver GROUP BY nome_insumo
), a AS (
  SELECT nome_insumo, desvio_cmv_reais,
         100 * SUM(desvio_cmv_reais) OVER (ORDER BY desvio_cmv_reais DESC, nome_insumo)
             / SUM(desvio_cmv_reais) OVER () AS acumulado_pct
  FROM i
)
SELECT nome_insumo, desvio_cmv_reais, acumulado_pct,
       CASE WHEN COALESCE(LAG(acumulado_pct) OVER (ORDER BY acumulado_pct), 0) < 80 THEN 'A'
            WHEN LAG(acumulado_pct) OVER (ORDER BY acumulado_pct) < 95 THEN 'B'
            ELSE 'C' END AS classe
FROM a;

-- IND-05 IAFC = FC real / FC teorico - 1, ponderado pela quantidade prevista
CREATE OR REPLACE VIEW analytics.vw_ind05_iafc AS
WITH c AS (
  SELECT categoria_insumo, qtd_prevista_kg, desvio_cmv_reais,
         qtd_prevista_kg * (fator_correcao_real / fator_correcao_teorico - 1) AS kg_x_iafc,
         qtd_prevista_kg * (fator_correcao_real / fator_correcao_teorico - 1) * custo_unitario_kg AS custo_rendimento_reais
  FROM silver.gastrocore_consumo_cmv_silver
)
SELECT categoria_insumo, SUM(qtd_prevista_kg) AS qtd_prevista_kg,
       SUM(custo_rendimento_reais) AS custo_rendimento_reais,
       SUM(desvio_cmv_reais) AS desvio_cmv_reais,
       100 * SUM(kg_x_iafc) / SUM(qtd_prevista_kg) AS iafc_ponderado_pct
FROM c
GROUP BY GROUPING SETS ((categoria_insumo), ());

-- IND-06 Perda de proteina excedente ao limite de cada registro (kg)
CREATE OR REPLACE VIEW analytics.vw_ind06_perda_proteina AS
WITH p AS (
  SELECT unidade_codigo, peso_bruto_kg, perda_total_kg,
         limite_perda_pct / 100 * peso_bruto_kg AS perda_permitida_kg,
         GREATEST(0, perda_total_kg - limite_perda_pct / 100 * peso_bruto_kg) AS excedente_kg
  FROM silver.gastrocore_processamento_proteinas_silver
)
SELECT unidade_codigo, COUNT(*) AS registros,
       COUNT(*) FILTER (WHERE excedente_kg > 0) AS registros_acima,
       SUM(peso_bruto_kg) AS peso_bruto_kg, SUM(perda_total_kg) AS perda_total_kg,
       SUM(perda_permitida_kg) AS perda_permitida_kg, SUM(excedente_kg) AS excedente_kg,
       100 * SUM(excedente_kg) / SUM(perda_total_kg) AS excedente_sobre_perda_pct
FROM p
GROUP BY GROUPING SETS ((unidade_codigo), ());

COMMIT;
