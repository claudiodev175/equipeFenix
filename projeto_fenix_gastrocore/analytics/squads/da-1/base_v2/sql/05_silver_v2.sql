\set ON_ERROR_STOP on
-- Fenix GastroCore - Silver v2 (le bronze_v2, grava silver_v2). NAO toca bronze, silver nem bronze_v2.
-- Regras (todas sem imputacao e sem corrigir valor suspeito):
--  R1 texto: espacos nas pontas e repetidos removidos; '', null, none, nan, n/a, na, nat -> NULL (mesma politica da Silver v1)
--  R2 numero: so aceita -999.99 (ponto decimal); fora disso -> NULL e aparece como FALHA na conferencia 06
--  R3 data: aceita AAAA-MM-DD e DD/MM/AAAA (padrao brasileiro); data impossivel -> NULL e FALHA
--  R4 booleano: true/false (sem diferenciar caixa); outro valor -> NULL e FALHA
--  R5 turno: caixa padronizada (Almoco, Jantar, Ceia, Geral)
--  R6 unidade_medida: maiusculas; UNI e UND -> UN (equivalencia confirmada pela CESIC em 16/12, item 2)
--  R7 classificacao_abc: 'Curva A' | 'Curva B' | 'Curva C' (aceita 'a', 'B', 'curva c'); outro valor fica como veio
--  R8 duplicatas integralmente identicas sao removidas (SELECT DISTINCT; mesma politica da Silver v1). Nada mais e removido.
--  Valores negativos, zeros, outliers e codigos divergentes FICAM: quem sinaliza e o Quality Gate.
-- Recarga transacional: staging temporaria e DELETE + INSERT.
-- Preserva as tabelas existentes e suas views dependentes.
-- Estruturas incompativeis interrompem a transacao.
-- Idempotencia operacional desconsidera _processed_at.

BEGIN;
CREATE SCHEMA IF NOT EXISTS silver_v2;
COMMENT ON SCHEMA silver_v2 IS 'Silver v2: base CESIC 6 meses tipada e padronizada a partir de bronze_v2';

CREATE OR REPLACE FUNCTION silver_v2.f_txt(x text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN v IS NULL OR lower(v) IN ('','null','none','nan','n/a','na','nat') THEN NULL ELSE v END
  FROM (SELECT btrim(regexp_replace(x, '\s+', ' ', 'g')) AS v) s $$;
CREATE OR REPLACE FUNCTION silver_v2.f_num(x text) RETURNS numeric LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN silver_v2.f_txt(x) ~ '^-?[0-9]+(\.[0-9]+)?$' THEN silver_v2.f_txt(x)::numeric END $$;
CREATE OR REPLACE FUNCTION silver_v2.f_int(x text) RETURNS integer LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN silver_v2.f_num(x) = trunc(silver_v2.f_num(x)) THEN silver_v2.f_num(x)::integer END $$;
CREATE OR REPLACE FUNCTION silver_v2.f_bool(x text) RETURNS boolean LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE lower(silver_v2.f_txt(x)) WHEN 'true' THEN true WHEN 'false' THEN false END $$;
CREATE OR REPLACE FUNCTION silver_v2.f_data(x text) RETURNS date LANGUAGE plpgsql IMMUTABLE AS $$
DECLARE v text := silver_v2.f_txt(x);
BEGIN
  IF v ~ '^\d{4}-\d{2}-\d{2}$' THEN RETURN v::date; END IF;
  IF v ~ '^\d{2}/\d{2}/\d{4}$' THEN RETURN make_date(substr(v,7,4)::int, substr(v,4,2)::int, substr(v,1,2)::int); END IF;
  RETURN NULL;
EXCEPTION WHEN others THEN RETURN NULL;
END $$;
CREATE OR REPLACE FUNCTION silver_v2.f_hora(x text) RETURNS time LANGUAGE plpgsql IMMUTABLE AS $$
BEGIN
  IF silver_v2.f_txt(x) ~ '^\d{1,2}:\d{2}(:\d{2})?$' THEN RETURN silver_v2.f_txt(x)::time; END IF;
  RETURN NULL;
EXCEPTION WHEN others THEN RETURN NULL;
END $$;
CREATE OR REPLACE FUNCTION silver_v2.f_turno(x text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT initcap(lower(silver_v2.f_txt(x))) $$;
CREATE OR REPLACE FUNCTION silver_v2.f_unidade(x text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN upper(silver_v2.f_txt(x)) IN ('UNI','UND') THEN 'UN' ELSE upper(silver_v2.f_txt(x)) END $$;
CREATE OR REPLACE FUNCTION silver_v2.f_abc(x text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN upper(silver_v2.f_txt(x)) ~ '^(CURVA )?[ABC]$' THEN 'Curva ' || right(upper(silver_v2.f_txt(x)),1)
              ELSE silver_v2.f_txt(x) END $$;

-- Preparacao transacional: filiais_pe
CREATE TEMP TABLE stg_filiais_pe ON COMMIT DROP AS
SELECT d.*, 'gastrocore_filiais_pe.csv'::text AS _source_file, now() AS _processed_at
FROM (SELECT DISTINCT
    silver_v2.f_int(id_filial)::integer AS id_filial,
    silver_v2.f_txt(codigo_unidade)::text AS codigo_unidade,
    silver_v2.f_txt(nome_unidade)::text AS nome_unidade,
    silver_v2.f_txt(regiao)::text AS regiao,
    silver_v2.f_txt(cidade)::text AS cidade,
    silver_v2.f_txt(uf)::text AS uf,
    silver_v2.f_txt(tipo_operacao)::text AS tipo_operacao,
    silver_v2.f_int(capacidade_refeicoes_dia)::integer AS capacidade_refeicoes_dia,
    silver_v2.f_num(meta_cmv_percentual)::numeric AS meta_cmv_percentual,
    silver_v2.f_txt(responsavel_tecnica)::text AS responsavel_tecnica,
    silver_v2.f_txt(status_operacional)::text AS status_operacional,
    silver_v2.f_txt(codigo_erp_unidade)::text AS codigo_erp_unidade,
    silver_v2.f_txt(segmento_uan)::text AS segmento_uan,
    silver_v2.f_num(preco_contrato_pax_reais)::numeric AS preco_contrato_pax_reais,
    silver_v2.f_bool(recebe_transporte_hotbox)::boolean AS recebe_transporte_hotbox
  FROM bronze_v2.filiais_pe) d;

CREATE TABLE IF NOT EXISTS silver_v2.filiais_pe
(LIKE pg_temp.stg_filiais_pe INCLUDING ALL);

-- Confere nomes, ordem e tipos antes da recarga.
DO $check$
BEGIN
    IF EXISTS (
        (
            SELECT attnum, attname, atttypid, atttypmod
            FROM pg_attribute
            WHERE attrelid = 'silver_v2.filiais_pe'::regclass
              AND attnum > 0 AND NOT attisdropped
            EXCEPT
            SELECT attnum, attname, atttypid, atttypmod
            FROM pg_attribute
            WHERE attrelid = 'pg_temp.stg_filiais_pe'::regclass
              AND attnum > 0 AND NOT attisdropped
        )
        UNION ALL
        (
            SELECT attnum, attname, atttypid, atttypmod
            FROM pg_attribute
            WHERE attrelid = 'pg_temp.stg_filiais_pe'::regclass
              AND attnum > 0 AND NOT attisdropped
            EXCEPT
            SELECT attnum, attname, atttypid, atttypmod
            FROM pg_attribute
            WHERE attrelid = 'silver_v2.filiais_pe'::regclass
              AND attnum > 0 AND NOT attisdropped
        )
    ) THEN
        RAISE EXCEPTION
            'Estrutura incompativel: silver_v2.filiais_pe';
    END IF;
END
$check$;

LOCK TABLE silver_v2.filiais_pe IN ACCESS EXCLUSIVE MODE;

DELETE FROM silver_v2.filiais_pe;

INSERT INTO silver_v2.filiais_pe
SELECT * FROM pg_temp.stg_filiais_pe;


-- Preparacao transacional: consumo_cmv
CREATE TEMP TABLE stg_consumo_cmv ON COMMIT DROP AS
SELECT d.*, 'gastrocore_consumo_cmv.csv'::text AS _source_file, now() AS _processed_at
FROM (SELECT DISTINCT
    silver_v2.f_int(id_consumo)::integer AS id_consumo,
    silver_v2.f_data(data_competencia)::date AS data_competencia,
    silver_v2.f_int(id_filial)::integer AS id_filial,
    silver_v2.f_txt(nome_filial)::text AS nome_filial,
    silver_v2.f_txt(categoria_insumo)::text AS categoria_insumo,
    silver_v2.f_txt(nome_insumo)::text AS nome_insumo,
    silver_v2.f_num(qtd_prevista_kg)::numeric AS qtd_prevista_kg,
    silver_v2.f_num(qtd_real_kg)::numeric AS qtd_real_kg,
    silver_v2.f_num(custo_unitario_kg)::numeric AS custo_unitario_kg,
    silver_v2.f_num(cmv_orcado_reais)::numeric AS cmv_orcado_reais,
    silver_v2.f_num(cmv_realizado_reais)::numeric AS cmv_realizado_reais,
    silver_v2.f_num(desvio_cmv_reais)::numeric AS desvio_cmv_reais,
    silver_v2.f_num(desvio_cmv_percentual)::numeric AS desvio_cmv_percentual,
    silver_v2.f_abc(classificacao_abc)::text AS classificacao_abc,
    silver_v2.f_num(fator_correcao_teorico)::numeric AS fator_correcao_teorico,
    silver_v2.f_num(fator_correcao_real)::numeric AS fator_correcao_real,
    silver_v2.f_txt(motivo_desvio)::text AS motivo_desvio,
    silver_v2.f_txt(codigo_erp_unidade)::text AS codigo_erp_unidade,
    silver_v2.f_turno(turno)::text AS turno,
    silver_v2.f_num(faturamento_turno_reais)::numeric AS faturamento_turno_reais,
    silver_v2.f_num(cmv_percentual_realizado)::numeric AS cmv_percentual_realizado
  FROM bronze_v2.consumo_cmv) d;

CREATE TABLE IF NOT EXISTS silver_v2.consumo_cmv
(LIKE pg_temp.stg_consumo_cmv INCLUDING ALL);

-- Confere nomes, ordem e tipos antes da recarga.
DO $check$
BEGIN
    IF EXISTS (
        (
            SELECT attnum, attname, atttypid, atttypmod
            FROM pg_attribute
            WHERE attrelid = 'silver_v2.consumo_cmv'::regclass
              AND attnum > 0 AND NOT attisdropped
            EXCEPT
            SELECT attnum, attname, atttypid, atttypmod
            FROM pg_attribute
            WHERE attrelid = 'pg_temp.stg_consumo_cmv'::regclass
              AND attnum > 0 AND NOT attisdropped
        )
        UNION ALL
        (
            SELECT attnum, attname, atttypid, atttypmod
            FROM pg_attribute
            WHERE attrelid = 'pg_temp.stg_consumo_cmv'::regclass
              AND attnum > 0 AND NOT attisdropped
            EXCEPT
            SELECT attnum, attname, atttypid, atttypmod
            FROM pg_attribute
            WHERE attrelid = 'silver_v2.consumo_cmv'::regclass
              AND attnum > 0 AND NOT attisdropped
        )
    ) THEN
        RAISE EXCEPTION
            'Estrutura incompativel: silver_v2.consumo_cmv';
    END IF;
END
$check$;

LOCK TABLE silver_v2.consumo_cmv IN ACCESS EXCLUSIVE MODE;

DELETE FROM silver_v2.consumo_cmv;

INSERT INTO silver_v2.consumo_cmv
SELECT * FROM pg_temp.stg_consumo_cmv;


-- Preparacao transacional: desperdicio_rdc216
CREATE TEMP TABLE stg_desperdicio_rdc216 ON COMMIT DROP AS
SELECT d.*, 'gastrocore_desperdicio_rdc216.csv'::text AS _source_file, now() AS _processed_at
FROM (SELECT DISTINCT
    silver_v2.f_int(id_registro)::integer AS id_registro,
    silver_v2.f_data(data_registro)::date AS data_registro,
    silver_v2.f_int(id_filial)::integer AS id_filial,
    silver_v2.f_txt(nome_filial)::text AS nome_filial,
    silver_v2.f_turno(turno)::text AS turno,
    silver_v2.f_txt(tipo_descarte)::text AS tipo_descarte,
    silver_v2.f_num(peso_kg)::numeric AS peso_kg,
    silver_v2.f_num(custo_estimado_reais)::numeric AS custo_estimado_reais,
    silver_v2.f_int(refeicoes_produzidas_pax)::integer AS refeicoes_produzidas_pax,
    silver_v2.f_num(resto_ingesta_por_pax_gramas)::numeric AS resto_ingesta_por_pax_gramas,
    silver_v2.f_num(temp_afericao_celsius)::numeric AS temp_afericao_celsius,
    silver_v2.f_txt(status_sanitario)::text AS status_sanitario,
    silver_v2.f_txt(motivo_declarado)::text AS motivo_declarado,
    silver_v2.f_txt(codigo_erp_unidade)::text AS codigo_erp_unidade,
    silver_v2.f_int(refeicoes_servidas_pax)::integer AS refeicoes_servidas_pax,
    silver_v2.f_txt(nome_prato)::text AS nome_prato,
    silver_v2.f_txt(causa_padronizada)::text AS causa_padronizada,
    silver_v2.f_bool(houve_transporte)::boolean AS houve_transporte,
    silver_v2.f_int(qtd_cubas_gn)::integer AS qtd_cubas_gn,
    silver_v2.f_txt(grupo_alimentar)::text AS grupo_alimentar
  FROM bronze_v2.desperdicio_rdc216) d;

CREATE TABLE IF NOT EXISTS silver_v2.desperdicio_rdc216
(LIKE pg_temp.stg_desperdicio_rdc216 INCLUDING ALL);

-- Confere nomes, ordem e tipos antes da recarga.
DO $check$
BEGIN
    IF EXISTS (
        (
            SELECT attnum, attname, atttypid, atttypmod
            FROM pg_attribute
            WHERE attrelid = 'silver_v2.desperdicio_rdc216'::regclass
              AND attnum > 0 AND NOT attisdropped
            EXCEPT
            SELECT attnum, attname, atttypid, atttypmod
            FROM pg_attribute
            WHERE attrelid = 'pg_temp.stg_desperdicio_rdc216'::regclass
              AND attnum > 0 AND NOT attisdropped
        )
        UNION ALL
        (
            SELECT attnum, attname, atttypid, atttypmod
            FROM pg_attribute
            WHERE attrelid = 'pg_temp.stg_desperdicio_rdc216'::regclass
              AND attnum > 0 AND NOT attisdropped
            EXCEPT
            SELECT attnum, attname, atttypid, atttypmod
            FROM pg_attribute
            WHERE attrelid = 'silver_v2.desperdicio_rdc216'::regclass
              AND attnum > 0 AND NOT attisdropped
        )
    ) THEN
        RAISE EXCEPTION
            'Estrutura incompativel: silver_v2.desperdicio_rdc216';
    END IF;
END
$check$;

LOCK TABLE silver_v2.desperdicio_rdc216 IN ACCESS EXCLUSIVE MODE;

DELETE FROM silver_v2.desperdicio_rdc216;

INSERT INTO silver_v2.desperdicio_rdc216
SELECT * FROM pg_temp.stg_desperdicio_rdc216;


-- Preparacao transacional: processamento_proteinas
CREATE TEMP TABLE stg_processamento_proteinas ON COMMIT DROP AS
SELECT d.*, 'gastrocore_processamento_proteinas.csv'::text AS _source_file, now() AS _processed_at
FROM (SELECT DISTINCT
    silver_v2.f_data(data_processamento)::date AS data_processamento,
    silver_v2.f_txt(unidade_codigo)::text AS unidade_codigo,
    silver_v2.f_turno(turno)::text AS turno,
    silver_v2.f_txt(tipo_proteina)::text AS tipo_proteina,
    silver_v2.f_txt(nome_proteina)::text AS nome_proteina,
    silver_v2.f_num(peso_bruto_kg)::numeric AS peso_bruto_kg,
    silver_v2.f_num(peso_pos_descong_kg)::numeric AS peso_pos_descong_kg,
    silver_v2.f_num(apara_kg)::numeric AS apara_kg,
    silver_v2.f_num(rejeito_kg)::numeric AS rejeito_kg,
    silver_v2.f_num(peso_limpo_kg)::numeric AS peso_limpo_kg,
    silver_v2.f_num(perda_total_kg)::numeric AS perda_total_kg,
    silver_v2.f_num(perda_pct)::numeric AS perda_pct,
    silver_v2.f_num(fator_correcao_real)::numeric AS fator_correcao_real,
    silver_v2.f_num(limite_perda_pct)::numeric AS limite_perda_pct,
    silver_v2.f_txt(status_perda)::text AS status_perda,
    silver_v2.f_int(id_filial)::integer AS id_filial,
    silver_v2.f_txt(nome_filial)::text AS nome_filial,
    silver_v2.f_txt(fornecedor)::text AS fornecedor,
    silver_v2.f_txt(lote)::text AS lote
  FROM bronze_v2.processamento_proteinas) d;

CREATE TABLE IF NOT EXISTS silver_v2.processamento_proteinas
(LIKE pg_temp.stg_processamento_proteinas INCLUDING ALL);

-- Confere nomes, ordem e tipos antes da recarga.
DO $check$
BEGIN
    IF EXISTS (
        (
            SELECT attnum, attname, atttypid, atttypmod
            FROM pg_attribute
            WHERE attrelid = 'silver_v2.processamento_proteinas'::regclass
              AND attnum > 0 AND NOT attisdropped
            EXCEPT
            SELECT attnum, attname, atttypid, atttypmod
            FROM pg_attribute
            WHERE attrelid = 'pg_temp.stg_processamento_proteinas'::regclass
              AND attnum > 0 AND NOT attisdropped
        )
        UNION ALL
        (
            SELECT attnum, attname, atttypid, atttypmod
            FROM pg_attribute
            WHERE attrelid = 'pg_temp.stg_processamento_proteinas'::regclass
              AND attnum > 0 AND NOT attisdropped
            EXCEPT
            SELECT attnum, attname, atttypid, atttypmod
            FROM pg_attribute
            WHERE attrelid = 'silver_v2.processamento_proteinas'::regclass
              AND attnum > 0 AND NOT attisdropped
        )
    ) THEN
        RAISE EXCEPTION
            'Estrutura incompativel: silver_v2.processamento_proteinas';
    END IF;
END
$check$;

LOCK TABLE silver_v2.processamento_proteinas IN ACCESS EXCLUSIVE MODE;

DELETE FROM silver_v2.processamento_proteinas;

INSERT INTO silver_v2.processamento_proteinas
SELECT * FROM pg_temp.stg_processamento_proteinas;


-- Preparacao transacional: requisicoes_compras
CREATE TEMP TABLE stg_requisicoes_compras ON COMMIT DROP AS
SELECT d.*, 'gastrocore_requisicoes_compras.csv'::text AS _source_file, now() AS _processed_at
FROM (SELECT DISTINCT
    silver_v2.f_txt(tipo_movimento)::text AS tipo_movimento,
    silver_v2.f_data(data_solicitacao)::date AS data_solicitacao,
    silver_v2.f_txt(unidade_codigo)::text AS unidade_codigo,
    silver_v2.f_turno(turno)::text AS turno,
    silver_v2.f_txt(categoria_item)::text AS categoria_item,
    silver_v2.f_txt(nome_item)::text AS nome_item,
    silver_v2.f_unidade(unidade_medida)::text AS unidade_medida,
    silver_v2.f_num(saldo_estoque)::numeric AS saldo_estoque,
    silver_v2.f_num(qtd_solicitada)::numeric AS qtd_solicitada,
    silver_v2.f_num(qtd_entregue)::numeric AS qtd_entregue,
    silver_v2.f_num(qtd_pendente)::numeric AS qtd_pendente,
    silver_v2.f_num(valor_unit_estimado)::numeric AS valor_unit_estimado,
    silver_v2.f_num(valor_total_estimado)::numeric AS valor_total_estimado,
    silver_v2.f_int(id_filial)::integer AS id_filial,
    silver_v2.f_txt(nome_filial)::text AS nome_filial,
    silver_v2.f_num(estoque_minimo)::numeric AS estoque_minimo,
    silver_v2.f_txt(lote)::text AS lote,
    silver_v2.f_data(data_validade)::date AS data_validade,
    silver_v2.f_txt(capacidade_embalagem_desc)::text AS capacidade_embalagem_desc
  FROM bronze_v2.requisicoes_compras) d;

CREATE TABLE IF NOT EXISTS silver_v2.requisicoes_compras
(LIKE pg_temp.stg_requisicoes_compras INCLUDING ALL);

-- Confere nomes, ordem e tipos antes da recarga.
DO $check$
BEGIN
    IF EXISTS (
        (
            SELECT attnum, attname, atttypid, atttypmod
            FROM pg_attribute
            WHERE attrelid = 'silver_v2.requisicoes_compras'::regclass
              AND attnum > 0 AND NOT attisdropped
            EXCEPT
            SELECT attnum, attname, atttypid, atttypmod
            FROM pg_attribute
            WHERE attrelid = 'pg_temp.stg_requisicoes_compras'::regclass
              AND attnum > 0 AND NOT attisdropped
        )
        UNION ALL
        (
            SELECT attnum, attname, atttypid, atttypmod
            FROM pg_attribute
            WHERE attrelid = 'pg_temp.stg_requisicoes_compras'::regclass
              AND attnum > 0 AND NOT attisdropped
            EXCEPT
            SELECT attnum, attname, atttypid, atttypmod
            FROM pg_attribute
            WHERE attrelid = 'silver_v2.requisicoes_compras'::regclass
              AND attnum > 0 AND NOT attisdropped
        )
    ) THEN
        RAISE EXCEPTION
            'Estrutura incompativel: silver_v2.requisicoes_compras';
    END IF;
END
$check$;

LOCK TABLE silver_v2.requisicoes_compras IN ACCESS EXCLUSIVE MODE;

DELETE FROM silver_v2.requisicoes_compras;

INSERT INTO silver_v2.requisicoes_compras
SELECT * FROM pg_temp.stg_requisicoes_compras;


-- Preparacao transacional: cardapios_faturamento
CREATE TEMP TABLE stg_cardapios_faturamento ON COMMIT DROP AS
SELECT d.*, 'gastrocore_cardapios_faturamento.csv'::text AS _source_file, now() AS _processed_at
FROM (SELECT DISTINCT
    silver_v2.f_int(id_cardapio)::integer AS id_cardapio,
    silver_v2.f_data(data_competencia)::date AS data_competencia,
    silver_v2.f_txt(dia_semana)::text AS dia_semana,
    silver_v2.f_int(id_filial)::integer AS id_filial,
    silver_v2.f_txt(codigo_erp_unidade)::text AS codigo_erp_unidade,
    silver_v2.f_txt(nome_filial)::text AS nome_filial,
    silver_v2.f_txt(segmento_uan)::text AS segmento_uan,
    silver_v2.f_turno(turno)::text AS turno,
    silver_v2.f_txt(prato_principal)::text AS prato_principal,
    silver_v2.f_txt(guarnicao)::text AS guarnicao,
    silver_v2.f_txt(salada)::text AS salada,
    silver_v2.f_txt(sobremesa)::text AS sobremesa,
    silver_v2.f_int(pax_previsto)::integer AS pax_previsto,
    silver_v2.f_int(pax_servido)::integer AS pax_servido,
    silver_v2.f_num(preco_contrato_pax_reais)::numeric AS preco_contrato_pax_reais,
    silver_v2.f_num(faturamento_previsto_reais)::numeric AS faturamento_previsto_reais,
    silver_v2.f_num(faturamento_real_reais)::numeric AS faturamento_real_reais,
    silver_v2.f_num(custo_total_realizado_reais)::numeric AS custo_total_realizado_reais,
    silver_v2.f_num(cmv_percentual)::numeric AS cmv_percentual,
    silver_v2.f_num(margem_bruta_percentual)::numeric AS margem_bruta_percentual,
    silver_v2.f_txt(semaforo_cmv)::text AS semaforo_cmv,
    silver_v2.f_txt(semaforo_margem)::text AS semaforo_margem
  FROM bronze_v2.cardapios_faturamento) d;

CREATE TABLE IF NOT EXISTS silver_v2.cardapios_faturamento
(LIKE pg_temp.stg_cardapios_faturamento INCLUDING ALL);

-- Confere nomes, ordem e tipos antes da recarga.
DO $check$
BEGIN
    IF EXISTS (
        (
            SELECT attnum, attname, atttypid, atttypmod
            FROM pg_attribute
            WHERE attrelid = 'silver_v2.cardapios_faturamento'::regclass
              AND attnum > 0 AND NOT attisdropped
            EXCEPT
            SELECT attnum, attname, atttypid, atttypmod
            FROM pg_attribute
            WHERE attrelid = 'pg_temp.stg_cardapios_faturamento'::regclass
              AND attnum > 0 AND NOT attisdropped
        )
        UNION ALL
        (
            SELECT attnum, attname, atttypid, atttypmod
            FROM pg_attribute
            WHERE attrelid = 'pg_temp.stg_cardapios_faturamento'::regclass
              AND attnum > 0 AND NOT attisdropped
            EXCEPT
            SELECT attnum, attname, atttypid, atttypmod
            FROM pg_attribute
            WHERE attrelid = 'silver_v2.cardapios_faturamento'::regclass
              AND attnum > 0 AND NOT attisdropped
        )
    ) THEN
        RAISE EXCEPTION
            'Estrutura incompativel: silver_v2.cardapios_faturamento';
    END IF;
END
$check$;

LOCK TABLE silver_v2.cardapios_faturamento IN ACCESS EXCLUSIVE MODE;

DELETE FROM silver_v2.cardapios_faturamento;

INSERT INTO silver_v2.cardapios_faturamento
SELECT * FROM pg_temp.stg_cardapios_faturamento;


-- Preparacao transacional: estoque_lotes
CREATE TEMP TABLE stg_estoque_lotes ON COMMIT DROP AS
SELECT d.*, 'gastrocore_estoque_lotes.csv'::text AS _source_file, now() AS _processed_at
FROM (SELECT DISTINCT
    silver_v2.f_txt(id_lote)::text AS id_lote,
    silver_v2.f_int(id_filial)::integer AS id_filial,
    silver_v2.f_txt(codigo_erp_unidade)::text AS codigo_erp_unidade,
    silver_v2.f_txt(nome_filial)::text AS nome_filial,
    silver_v2.f_txt(categoria_item)::text AS categoria_item,
    silver_v2.f_txt(nome_item)::text AS nome_item,
    silver_v2.f_unidade(unidade_medida)::text AS unidade_medida,
    silver_v2.f_txt(capacidade_embalagem_desc)::text AS capacidade_embalagem_desc,
    silver_v2.f_txt(lote)::text AS lote,
    silver_v2.f_txt(fornecedor)::text AS fornecedor,
    silver_v2.f_data(data_recebimento)::date AS data_recebimento,
    silver_v2.f_data(data_validade)::date AS data_validade,
    silver_v2.f_int(dias_para_vencer)::integer AS dias_para_vencer,
    silver_v2.f_num(saldo_lote)::numeric AS saldo_lote,
    silver_v2.f_num(estoque_minimo)::numeric AS estoque_minimo,
    silver_v2.f_num(custo_unitario_reais)::numeric AS custo_unitario_reais,
    silver_v2.f_num(valor_total_lote_reais)::numeric AS valor_total_lote_reais,
    silver_v2.f_txt(status_estoque)::text AS status_estoque
  FROM bronze_v2.estoque_lotes) d;

CREATE TABLE IF NOT EXISTS silver_v2.estoque_lotes
(LIKE pg_temp.stg_estoque_lotes INCLUDING ALL);

-- Confere nomes, ordem e tipos antes da recarga.
DO $check$
BEGIN
    IF EXISTS (
        (
            SELECT attnum, attname, atttypid, atttypmod
            FROM pg_attribute
            WHERE attrelid = 'silver_v2.estoque_lotes'::regclass
              AND attnum > 0 AND NOT attisdropped
            EXCEPT
            SELECT attnum, attname, atttypid, atttypmod
            FROM pg_attribute
            WHERE attrelid = 'pg_temp.stg_estoque_lotes'::regclass
              AND attnum > 0 AND NOT attisdropped
        )
        UNION ALL
        (
            SELECT attnum, attname, atttypid, atttypmod
            FROM pg_attribute
            WHERE attrelid = 'pg_temp.stg_estoque_lotes'::regclass
              AND attnum > 0 AND NOT attisdropped
            EXCEPT
            SELECT attnum, attname, atttypid, atttypmod
            FROM pg_attribute
            WHERE attrelid = 'silver_v2.estoque_lotes'::regclass
              AND attnum > 0 AND NOT attisdropped
        )
    ) THEN
        RAISE EXCEPTION
            'Estrutura incompativel: silver_v2.estoque_lotes';
    END IF;
END
$check$;

LOCK TABLE silver_v2.estoque_lotes IN ACCESS EXCLUSIVE MODE;

DELETE FROM silver_v2.estoque_lotes;

INSERT INTO silver_v2.estoque_lotes
SELECT * FROM pg_temp.stg_estoque_lotes;


-- Preparacao transacional: termometria_rdc216
CREATE TEMP TABLE stg_termometria_rdc216 ON COMMIT DROP AS
SELECT d.*, 'gastrocore_termometria_rdc216.csv'::text AS _source_file, now() AS _processed_at
FROM (SELECT DISTINCT
    silver_v2.f_int(id_afericao)::integer AS id_afericao,
    silver_v2.f_data(data_registro)::date AS data_registro,
    silver_v2.f_hora(hora_afericao)::time AS hora_afericao,
    silver_v2.f_int(id_filial)::integer AS id_filial,
    silver_v2.f_txt(codigo_erp_unidade)::text AS codigo_erp_unidade,
    silver_v2.f_txt(nome_filial)::text AS nome_filial,
    silver_v2.f_turno(turno)::text AS turno,
    silver_v2.f_txt(equipamento)::text AS equipamento,
    silver_v2.f_txt(cadeia_termica)::text AS cadeia_termica,
    silver_v2.f_bool(houve_transporte)::boolean AS houve_transporte,
    silver_v2.f_int(tempo_rota_min)::integer AS tempo_rota_min,
    silver_v2.f_num(temperatura_celsius)::numeric AS temperatura_celsius,
    silver_v2.f_txt(limite_referencia)::text AS limite_referencia,
    silver_v2.f_bool(conforme_rdc216)::boolean AS conforme_rdc216,
    silver_v2.f_txt(acao_corretiva)::text AS acao_corretiva
  FROM bronze_v2.termometria_rdc216) d;

CREATE TABLE IF NOT EXISTS silver_v2.termometria_rdc216
(LIKE pg_temp.stg_termometria_rdc216 INCLUDING ALL);

-- Confere nomes, ordem e tipos antes da recarga.
DO $check$
BEGIN
    IF EXISTS (
        (
            SELECT attnum, attname, atttypid, atttypmod
            FROM pg_attribute
            WHERE attrelid = 'silver_v2.termometria_rdc216'::regclass
              AND attnum > 0 AND NOT attisdropped
            EXCEPT
            SELECT attnum, attname, atttypid, atttypmod
            FROM pg_attribute
            WHERE attrelid = 'pg_temp.stg_termometria_rdc216'::regclass
              AND attnum > 0 AND NOT attisdropped
        )
        UNION ALL
        (
            SELECT attnum, attname, atttypid, atttypmod
            FROM pg_attribute
            WHERE attrelid = 'pg_temp.stg_termometria_rdc216'::regclass
              AND attnum > 0 AND NOT attisdropped
            EXCEPT
            SELECT attnum, attname, atttypid, atttypmod
            FROM pg_attribute
            WHERE attrelid = 'silver_v2.termometria_rdc216'::regclass
              AND attnum > 0 AND NOT attisdropped
        )
    ) THEN
        RAISE EXCEPTION
            'Estrutura incompativel: silver_v2.termometria_rdc216';
    END IF;
END
$check$;

LOCK TABLE silver_v2.termometria_rdc216 IN ACCESS EXCLUSIVE MODE;

DELETE FROM silver_v2.termometria_rdc216;

INSERT INTO silver_v2.termometria_rdc216
SELECT * FROM pg_temp.stg_termometria_rdc216;


COMMIT;
