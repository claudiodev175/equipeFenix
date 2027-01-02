\set ON_ERROR_STOP on
\if :{?aplicar}
\else
  \set aplicar off
\endif
-- Uma sessão psql nova por execução. A sessão descarta as tabelas temporárias ao sair.
BEGIN ISOLATION LEVEL REPEATABLE READ;
SET LOCAL search_path = pg_catalog, pg_temp;
SET LOCAL lock_timeout = '10s';
SET LOCAL statement_timeout = '120s';
-- Antes do primeiro SELECT e da reserva de SKs. Leitores da Gold continuam livres.
LOCK TABLE analytics.dim_unidade, analytics.dim_tempo, analytics.fato_cmv,
    analytics.fato_desperdicio, analytics.fato_termometria
    IN SHARE ROW EXCLUSIVE MODE NOWAIT;
LOCK TABLE silver_v2.filiais_pe, silver_v2.consumo_cmv, silver_v2.cardapios_faturamento,
    silver_v2.desperdicio_rdc216, silver_v2.termometria_rdc216,
    silver_v2.processamento_proteinas, silver_v2.requisicoes_compras,
    silver_v2.estoque_lotes IN SHARE MODE;
SELECT current_database() AS banco, current_user AS executor, clock_timestamp() AS inicio,
       pg_backend_pid() AS sessao, :'aplicar'::boolean AS aplicar;

-- A Silver entrega um snapshot. Ausência não autoriza apagar dados.
DO $check$
BEGIN
    IF EXISTS (SELECT id_filial FROM silver_v2.filiais_pe GROUP BY 1
               HAVING id_filial IS NULL OR count(*) > 1)
       OR EXISTS (SELECT id_filial FROM analytics.dim_unidade
                  EXCEPT SELECT id_filial FROM silver_v2.filiais_pe) THEN
        RAISE EXCEPTION 'Filial nula, duplicada ou ausente no snapshot Silver';
    END IF;
    IF EXISTS (SELECT id_consumo FROM silver_v2.consumo_cmv GROUP BY 1
               HAVING id_consumo IS NULL OR count(*) > 1) THEN
        RAISE EXCEPTION 'Identificador de consumo nulo ou duplicado';
    END IF;
END $check$;

-- dim_unidade: projeção do instalador 01_instalar_gold_v2.sql
CREATE TEMP TABLE src_dim_unidade AS
SELECT COALESCE(g.unidade_sk,
        ((SELECT COALESCE(max(unidade_sk), 0) FROM analytics.dim_unidade)
         + count(*) FILTER (WHERE g.unidade_sk IS NULL)
           OVER (ORDER BY s.id_filial))::integer) AS unidade_sk,
       s.id_filial,
       s.codigo_unidade,
       s.codigo_erp_unidade,
       s.nome_unidade,
       s.regiao,
       s.cidade,
       s.uf,
       s.tipo_operacao,
       s.capacidade_refeicoes_dia,
       s.meta_cmv_percentual,
       s.segmento_uan,
       s.status_operacional
FROM silver_v2.filiais_pe s
LEFT JOIN analytics.dim_unidade g USING (id_filial);

INSERT INTO analytics.dim_unidade AS g (
    unidade_sk,
    id_filial,
    codigo_unidade,
    codigo_erp_unidade,
    nome_unidade,
    regiao,
    cidade,
    uf,
    tipo_operacao,
    capacidade_refeicoes_dia,
    meta_cmv_percentual,
    segmento_uan,
    status_operacional
)
SELECT * FROM src_dim_unidade
ON CONFLICT (id_filial) DO UPDATE SET
    codigo_unidade = EXCLUDED.codigo_unidade,
    codigo_erp_unidade = EXCLUDED.codigo_erp_unidade,
    nome_unidade = EXCLUDED.nome_unidade,
    regiao = EXCLUDED.regiao,
    cidade = EXCLUDED.cidade,
    uf = EXCLUDED.uf,
    tipo_operacao = EXCLUDED.tipo_operacao,
    capacidade_refeicoes_dia = EXCLUDED.capacidade_refeicoes_dia,
    meta_cmv_percentual = EXCLUDED.meta_cmv_percentual,
    segmento_uan = EXCLUDED.segmento_uan,
    status_operacional = EXCLUDED.status_operacional
WHERE g.* IS DISTINCT FROM EXCLUDED.*;
\echo dim_unidade linhas_inseridas_ou_alteradas :ROW_COUNT

-- dim_tempo: projeção do instalador 01_instalar_gold_v2.sql
CREATE TEMP TABLE src_dim_tempo AS
WITH datas AS (
    SELECT data FROM analytics.dim_tempo
    UNION ALL
    SELECT data_competencia AS data
    FROM silver_v2.consumo_cmv
    UNION ALL
    SELECT data_competencia
    FROM silver_v2.cardapios_faturamento
    UNION ALL
    SELECT data_registro
    FROM silver_v2.desperdicio_rdc216
    UNION ALL
    SELECT data_registro
    FROM silver_v2.termometria_rdc216
    UNION ALL
    SELECT data_processamento
    FROM silver_v2.processamento_proteinas
    UNION ALL
    SELECT data_solicitacao
    FROM silver_v2.requisicoes_compras
    UNION ALL
    SELECT data_recebimento
    FROM silver_v2.estoque_lotes
),
limites AS (
    SELECT
        MIN(data) AS inicio,
        MAX(data) AS fim
    FROM datas
)
SELECT
    TO_CHAR(d, 'YYYYMMDD')::integer AS tempo_sk,
    d::date AS data,
    EXTRACT(YEAR FROM d)::integer AS ano,
    EXTRACT(MONTH FROM d)::integer AS mes,
    TO_CHAR(d, 'YYYY-MM') AS competencia,
    EXTRACT(QUARTER FROM d)::integer AS trimestre,
    EXTRACT(ISODOW FROM d)::integer AS dia_semana_iso,
    CASE EXTRACT(ISODOW FROM d)::integer
        WHEN 1 THEN 'Segunda-feira'
        WHEN 2 THEN 'Terca-feira'
        WHEN 3 THEN 'Quarta-feira'
        WHEN 4 THEN 'Quinta-feira'
        WHEN 5 THEN 'Sexta-feira'
        WHEN 6 THEN 'Sabado'
        WHEN 7 THEN 'Domingo'
    END AS dia_semana,
    EXTRACT(ISODOW FROM d) IN (6,7) AS fim_semana,
    (SELECT feriado FROM analytics.dim_tempo WHERE data = d::date) AS feriado
FROM limites
CROSS JOIN LATERAL generate_series(
    inicio::timestamp,
    fim::timestamp,
    INTERVAL '1 day'
) AS serie(d);

INSERT INTO analytics.dim_tempo AS g (
    tempo_sk,
    data,
    ano,
    mes,
    competencia,
    trimestre,
    dia_semana_iso,
    dia_semana,
    fim_semana,
    feriado
)
SELECT * FROM src_dim_tempo
ON CONFLICT (data) DO UPDATE SET
    ano = EXCLUDED.ano,
    mes = EXCLUDED.mes,
    competencia = EXCLUDED.competencia,
    trimestre = EXCLUDED.trimestre,
    dia_semana_iso = EXCLUDED.dia_semana_iso,
    dia_semana = EXCLUDED.dia_semana,
    fim_semana = EXCLUDED.fim_semana
WHERE g.* IS DISTINCT FROM EXCLUDED.*;
\echo dim_tempo linhas_inseridas_ou_alteradas :ROW_COUNT

-- fato_cmv: projeção do instalador 01_instalar_gold_v2.sql
CREATE TEMP TABLE src_fato_cmv AS
WITH agrupado AS (
    SELECT
        data_competencia,
        id_filial,
        nome_insumo,
        CASE
            WHEN COUNT(DISTINCT categoria_insumo) = 1
             AND COUNT(categoria_insumo) = COUNT(*)
            THEN MIN(categoria_insumo)
        END AS categoria_insumo,
        COUNT(*) AS linhas_origem,
        SUM(qtd_prevista_kg) AS qtd_prevista_kg,
        SUM(qtd_real_kg) AS qtd_real_kg,
        SUM(cmv_orcado_reais) AS cmv_orcado_reais,
        SUM(cmv_realizado_reais) AS cmv_realizado_reais,
        COUNT(*) FILTER (
            WHERE qtd_real_kg IS NULL
               OR qtd_real_kg < 0
        ) AS linhas_quantidade_sinalizada
    FROM silver_v2.consumo_cmv
    GROUP BY
        data_competencia,
        id_filial,
        nome_insumo
)
SELECT
    t.tempo_sk,
    u.unidade_sk,
    a.*,
    a.cmv_realizado_reais -
        a.cmv_orcado_reais AS desvio_cmv_reais,
    100.0 * (
        a.cmv_realizado_reais -
        a.cmv_orcado_reais
    ) / NULLIF(a.cmv_orcado_reais, 0)
        AS desvio_cmv_percentual
FROM agrupado a
LEFT JOIN analytics.dim_tempo t
    ON t.data = a.data_competencia
LEFT JOIN analytics.dim_unidade u
    ON u.id_filial = a.id_filial;

DO $guard$
BEGIN
    IF EXISTS (SELECT FROM src_fato_cmv WHERE tempo_sk IS NULL OR unidade_sk IS NULL) THEN
        RAISE EXCEPTION 'fato_cmv: dimensão não resolvida';
    END IF;
    IF EXISTS (SELECT tempo_sk, unidade_sk, nome_insumo FROM analytics.fato_cmv
               EXCEPT SELECT tempo_sk, unidade_sk, nome_insumo FROM src_fato_cmv)
       OR EXISTS (SELECT FROM analytics.fato_cmv g JOIN src_fato_cmv s
                  USING (tempo_sk, unidade_sk, nome_insumo)
                  WHERE s.linhas_origem < g.linhas_origem) THEN
        RAISE EXCEPTION 'fato_cmv: chave ausente ou redução de linhas. Revisar snapshot antes de prosseguir';
    END IF;
END $guard$;

INSERT INTO analytics.fato_cmv AS g (
    tempo_sk,
    unidade_sk,
    data_competencia,
    id_filial,
    nome_insumo,
    categoria_insumo,
    linhas_origem,
    qtd_prevista_kg,
    qtd_real_kg,
    cmv_orcado_reais,
    cmv_realizado_reais,
    linhas_quantidade_sinalizada,
    desvio_cmv_reais,
    desvio_cmv_percentual
)
SELECT * FROM src_fato_cmv
ON CONFLICT (tempo_sk, unidade_sk, nome_insumo) DO UPDATE SET
    data_competencia = EXCLUDED.data_competencia,
    id_filial = EXCLUDED.id_filial,
    categoria_insumo = EXCLUDED.categoria_insumo,
    linhas_origem = EXCLUDED.linhas_origem,
    qtd_prevista_kg = EXCLUDED.qtd_prevista_kg,
    qtd_real_kg = EXCLUDED.qtd_real_kg,
    cmv_orcado_reais = EXCLUDED.cmv_orcado_reais,
    cmv_realizado_reais = EXCLUDED.cmv_realizado_reais,
    linhas_quantidade_sinalizada = EXCLUDED.linhas_quantidade_sinalizada,
    desvio_cmv_reais = EXCLUDED.desvio_cmv_reais,
    desvio_cmv_percentual = EXCLUDED.desvio_cmv_percentual
WHERE g.* IS DISTINCT FROM EXCLUDED.*;
\echo fato_cmv linhas_inseridas_ou_alteradas :ROW_COUNT

-- fato_desperdicio: projeção do instalador 01_instalar_gold_v2.sql
CREATE TEMP TABLE src_fato_desperdicio AS
SELECT
    t.tempo_sk,
    u.unidade_sk,
    'desperdicio_rdc216'::text AS origem_registro,
    s.id_registro AS id_registro_origem,
    s.data_registro,
    s.id_filial,
    s.turno,
    s.tipo_descarte,
    s.nome_prato,
    s.peso_kg,
    s.custo_estimado_reais,
    s.refeicoes_produzidas_pax,
    s.refeicoes_servidas_pax,
    s.resto_ingesta_por_pax_gramas,
    s.causa_padronizada,
    s.temp_afericao_celsius,
    s.status_sanitario
FROM silver_v2.desperdicio_rdc216 s
LEFT JOIN analytics.dim_tempo t
    ON t.data = s.data_registro
LEFT JOIN analytics.dim_unidade u
    ON u.id_filial = s.id_filial;

DO $guard$
BEGIN
    IF EXISTS (SELECT FROM src_fato_desperdicio WHERE tempo_sk IS NULL OR unidade_sk IS NULL) THEN
        RAISE EXCEPTION 'fato_desperdicio: dimensão não resolvida';
    END IF;
    IF EXISTS (SELECT origem_registro, id_registro_origem FROM analytics.fato_desperdicio
               EXCEPT SELECT origem_registro, id_registro_origem FROM src_fato_desperdicio) THEN
        RAISE EXCEPTION 'fato_desperdicio: chave ausente ou redução de linhas. Revisar snapshot antes de prosseguir';
    END IF;
END $guard$;

INSERT INTO analytics.fato_desperdicio AS g (
    tempo_sk,
    unidade_sk,
    origem_registro,
    id_registro_origem,
    data_registro,
    id_filial,
    turno,
    tipo_descarte,
    nome_prato,
    peso_kg,
    custo_estimado_reais,
    refeicoes_produzidas_pax,
    refeicoes_servidas_pax,
    resto_ingesta_por_pax_gramas,
    causa_padronizada,
    temp_afericao_celsius,
    status_sanitario
)
SELECT * FROM src_fato_desperdicio
ON CONFLICT (origem_registro, id_registro_origem) DO UPDATE SET
    tempo_sk = EXCLUDED.tempo_sk,
    unidade_sk = EXCLUDED.unidade_sk,
    data_registro = EXCLUDED.data_registro,
    id_filial = EXCLUDED.id_filial,
    turno = EXCLUDED.turno,
    tipo_descarte = EXCLUDED.tipo_descarte,
    nome_prato = EXCLUDED.nome_prato,
    peso_kg = EXCLUDED.peso_kg,
    custo_estimado_reais = EXCLUDED.custo_estimado_reais,
    refeicoes_produzidas_pax = EXCLUDED.refeicoes_produzidas_pax,
    refeicoes_servidas_pax = EXCLUDED.refeicoes_servidas_pax,
    resto_ingesta_por_pax_gramas = EXCLUDED.resto_ingesta_por_pax_gramas,
    causa_padronizada = EXCLUDED.causa_padronizada,
    temp_afericao_celsius = EXCLUDED.temp_afericao_celsius,
    status_sanitario = EXCLUDED.status_sanitario
WHERE g.* IS DISTINCT FROM EXCLUDED.*;
\echo fato_desperdicio linhas_inseridas_ou_alteradas :ROW_COUNT

-- fato_termometria: projeção do instalador 01_instalar_gold_v2.sql
CREATE TEMP TABLE src_fato_termometria AS
SELECT
    t.tempo_sk,
    u.unidade_sk,
    'termometria_rdc216'::text AS origem_registro,
    s.id_afericao AS id_registro_origem,
    s.data_registro,
    s.hora_afericao,
    s.id_filial,
    s.turno,
    s.equipamento,
    s.cadeia_termica,
    s.houve_transporte,
    s.tempo_rota_min,
    s.temperatura_celsius,
    s.limite_referencia,
    s.conforme_rdc216 AS conformidade_origem,
    s.acao_corretiva
FROM silver_v2.termometria_rdc216 s
LEFT JOIN analytics.dim_tempo t
    ON t.data = s.data_registro
LEFT JOIN analytics.dim_unidade u
    ON u.id_filial = s.id_filial;

DO $guard$
BEGIN
    IF EXISTS (SELECT FROM src_fato_termometria WHERE tempo_sk IS NULL OR unidade_sk IS NULL) THEN
        RAISE EXCEPTION 'fato_termometria: dimensão não resolvida';
    END IF;
    IF EXISTS (SELECT origem_registro, id_registro_origem FROM analytics.fato_termometria
               EXCEPT SELECT origem_registro, id_registro_origem FROM src_fato_termometria) THEN
        RAISE EXCEPTION 'fato_termometria: chave ausente ou redução de linhas. Revisar snapshot antes de prosseguir';
    END IF;
END $guard$;

INSERT INTO analytics.fato_termometria AS g (
    tempo_sk,
    unidade_sk,
    origem_registro,
    id_registro_origem,
    data_registro,
    hora_afericao,
    id_filial,
    turno,
    equipamento,
    cadeia_termica,
    houve_transporte,
    tempo_rota_min,
    temperatura_celsius,
    limite_referencia,
    conformidade_origem,
    acao_corretiva
)
SELECT * FROM src_fato_termometria
ON CONFLICT (origem_registro, id_registro_origem) DO UPDATE SET
    tempo_sk = EXCLUDED.tempo_sk,
    unidade_sk = EXCLUDED.unidade_sk,
    data_registro = EXCLUDED.data_registro,
    hora_afericao = EXCLUDED.hora_afericao,
    id_filial = EXCLUDED.id_filial,
    turno = EXCLUDED.turno,
    equipamento = EXCLUDED.equipamento,
    cadeia_termica = EXCLUDED.cadeia_termica,
    houve_transporte = EXCLUDED.houve_transporte,
    tempo_rota_min = EXCLUDED.tempo_rota_min,
    temperatura_celsius = EXCLUDED.temperatura_celsius,
    limite_referencia = EXCLUDED.limite_referencia,
    conformidade_origem = EXCLUDED.conformidade_origem,
    acao_corretiva = EXCLUDED.acao_corretiva
WHERE g.* IS DISTINCT FROM EXCLUDED.*;
\echo fato_termometria linhas_inseridas_ou_alteradas :ROW_COUNT

-- Igualdade bidirecional inclusive multiplicidade e nulos. PKs e FKs permanecem ativas.
SET CONSTRAINTS ALL IMMEDIATE;
DO $reconcile$
BEGIN
    IF EXISTS (
        (TABLE src_dim_unidade EXCEPT ALL SELECT unidade_sk, id_filial, codigo_unidade, codigo_erp_unidade, nome_unidade, regiao, cidade, uf, tipo_operacao, capacidade_refeicoes_dia, meta_cmv_percentual, segmento_uan, status_operacional FROM analytics.dim_unidade)
        UNION ALL
        (SELECT unidade_sk, id_filial, codigo_unidade, codigo_erp_unidade, nome_unidade, regiao, cidade, uf, tipo_operacao, capacidade_refeicoes_dia, meta_cmv_percentual, segmento_uan, status_operacional FROM analytics.dim_unidade EXCEPT ALL TABLE src_dim_unidade)
    ) THEN
        RAISE EXCEPTION 'Reconciliação divergente em dim_unidade';
    END IF;
    IF EXISTS (
        (TABLE src_dim_tempo EXCEPT ALL SELECT tempo_sk, data, ano, mes, competencia, trimestre, dia_semana_iso, dia_semana, fim_semana, feriado FROM analytics.dim_tempo)
        UNION ALL
        (SELECT tempo_sk, data, ano, mes, competencia, trimestre, dia_semana_iso, dia_semana, fim_semana, feriado FROM analytics.dim_tempo EXCEPT ALL TABLE src_dim_tempo)
    ) THEN
        RAISE EXCEPTION 'Reconciliação divergente em dim_tempo';
    END IF;
    IF EXISTS (
        (TABLE src_fato_cmv EXCEPT ALL SELECT tempo_sk, unidade_sk, data_competencia, id_filial, nome_insumo, categoria_insumo, linhas_origem, qtd_prevista_kg, qtd_real_kg, cmv_orcado_reais, cmv_realizado_reais, linhas_quantidade_sinalizada, desvio_cmv_reais, desvio_cmv_percentual FROM analytics.fato_cmv)
        UNION ALL
        (SELECT tempo_sk, unidade_sk, data_competencia, id_filial, nome_insumo, categoria_insumo, linhas_origem, qtd_prevista_kg, qtd_real_kg, cmv_orcado_reais, cmv_realizado_reais, linhas_quantidade_sinalizada, desvio_cmv_reais, desvio_cmv_percentual FROM analytics.fato_cmv EXCEPT ALL TABLE src_fato_cmv)
    ) THEN
        RAISE EXCEPTION 'Reconciliação divergente em fato_cmv';
    END IF;
    IF EXISTS (
        (TABLE src_fato_desperdicio EXCEPT ALL SELECT tempo_sk, unidade_sk, origem_registro, id_registro_origem, data_registro, id_filial, turno, tipo_descarte, nome_prato, peso_kg, custo_estimado_reais, refeicoes_produzidas_pax, refeicoes_servidas_pax, resto_ingesta_por_pax_gramas, causa_padronizada, temp_afericao_celsius, status_sanitario FROM analytics.fato_desperdicio)
        UNION ALL
        (SELECT tempo_sk, unidade_sk, origem_registro, id_registro_origem, data_registro, id_filial, turno, tipo_descarte, nome_prato, peso_kg, custo_estimado_reais, refeicoes_produzidas_pax, refeicoes_servidas_pax, resto_ingesta_por_pax_gramas, causa_padronizada, temp_afericao_celsius, status_sanitario FROM analytics.fato_desperdicio EXCEPT ALL TABLE src_fato_desperdicio)
    ) THEN
        RAISE EXCEPTION 'Reconciliação divergente em fato_desperdicio';
    END IF;
    IF EXISTS (
        (TABLE src_fato_termometria EXCEPT ALL SELECT tempo_sk, unidade_sk, origem_registro, id_registro_origem, data_registro, hora_afericao, id_filial, turno, equipamento, cadeia_termica, houve_transporte, tempo_rota_min, temperatura_celsius, limite_referencia, conformidade_origem, acao_corretiva FROM analytics.fato_termometria)
        UNION ALL
        (SELECT tempo_sk, unidade_sk, origem_registro, id_registro_origem, data_registro, hora_afericao, id_filial, turno, equipamento, cadeia_termica, houve_transporte, tempo_rota_min, temperatura_celsius, limite_referencia, conformidade_origem, acao_corretiva FROM analytics.fato_termometria EXCEPT ALL TABLE src_fato_termometria)
    ) THEN
        RAISE EXCEPTION 'Reconciliação divergente em fato_termometria';
    END IF;
    IF (SELECT coalesce(sum(linhas_origem),0) FROM analytics.fato_cmv)
        <> (SELECT count(*) FROM silver_v2.consumo_cmv)
       OR (SELECT count(*) FROM analytics.fato_desperdicio)
        <> (SELECT count(*) FROM silver_v2.desperdicio_rdc216)
       OR (SELECT count(*) FROM analytics.fato_termometria)
        <> (SELECT count(*) FROM silver_v2.termometria_rdc216) THEN
        RAISE EXCEPTION 'Cobertura divergente entre fatos e Silver';
    END IF;
END $reconcile$;
\if :aplicar
    COMMIT;
    \echo GOLD_V2_COMMIT_OK
\else
    ROLLBACK;
    \echo GOLD_V2_SIMULACAO_OK
\endif
