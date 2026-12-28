CREATE SCHEMA IF NOT EXISTS analytics;

-- #31: decisao interna provisoria; nenhuma homologacao CESIC.
CREATE OR REPLACE VIEW analytics.vw_depara_insumos AS
WITH candidatos(nome_insumo,nome_item,status_equivalencia) AS (VALUES
 ('Arroz Parboilizado Tipo 1','Arroz Parboilizado 1kg','PROVISORIA'),
 ('Feijao Carioca Selecionado','Feijao Carioca','PROVISORIA'),
 ('Acem Bovino em Cubos','Acem Bovino Congelado','PENDENTE'),
 ('Peito de Frango Sem Osso','File de Frango Congelado','PENDENTE'),
 ('Coxa e Sobrecoxa Desossada','Coxa com Sobrecoxa','PENDENTE')
)
SELECT i.nome_insumo,c.nome_item,
 COALESCE(c.status_equivalencia,'SEM_CORRESPONDENCIA') AS status_equivalencia,
 CASE WHEN c.status_equivalencia='PROVISORIA' THEN 'KG'::text END AS unidade_autorizada
FROM (SELECT DISTINCT nome_insumo FROM silver_v2.consumo_cmv) i
LEFT JOIN candidatos c USING(nome_insumo);
COMMENT ON VIEW analytics.vw_depara_insumos IS 'Correspondencias analiticas internas; nao comprovam identidade fisica ou homologacao CESIC.';
