#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
# Nunca aceita um contêiner existente. A conexão usa o socket interno.
cid=$(docker run --pull=never --rm -d --network none --tmpfs /var/lib/postgresql/data -e POSTGRES_HOST_AUTH_METHOD=trust postgres:16 -c listen_addresses=)
trap 'docker stop -t 2 "$cid" >/dev/null' EXIT
sql() { docker exec -i "$cid" psql -X -qAt -v ON_ERROR_STOP=1 -U postgres -d postgres "$@"; }
for i in {1..60}; do
  if docker exec "$cid" sh -c 'test "$(cat /proc/1/comm)" = postgres && pg_isready -U postgres' >/dev/null; then break; fi
  sleep 1
done
sql -c 'SHOW server_version'
sql < laboratorio.sql
run() { bash executar.sh "$1" "$cid" postgres postgres; }
fingerprint() {
  sql <<'SQL'
SELECT 'dim_unidade',md5(string_agg(row_to_json(g)::text || g.xmin::text, ',' ORDER BY row_to_json(g)::text)) FROM analytics.dim_unidade g;
SELECT 'dim_tempo',md5(string_agg(row_to_json(g)::text || g.xmin::text, ',' ORDER BY row_to_json(g)::text)) FROM analytics.dim_tempo g;
SELECT 'fato_cmv',md5(string_agg(row_to_json(g)::text || g.xmin::text, ',' ORDER BY row_to_json(g)::text)) FROM analytics.fato_cmv g;
SELECT 'fato_desperdicio',md5(string_agg(row_to_json(g)::text || g.xmin::text, ',' ORDER BY row_to_json(g)::text)) FROM analytics.fato_desperdicio g;
SELECT 'fato_termometria',md5(string_agg(row_to_json(g)::text || g.xmin::text, ',' ORDER BY row_to_json(g)::text)) FROM analytics.fato_termometria g;
SQL
}
fail_expected() {
  local output
  if output=$(run aplicar); then echo "Sucesso inesperado"; exit 1; fi
  grep -F "$1" <<< "$output"
  [[ $(fingerprint) == "$before" ]]
}
before=$(fingerprint)
run simular
[[ $(fingerprint) == "$before" ]]
echo 'OK simulação'
run aplicar
sql <<'SQL'
DO $test$
BEGIN
 IF (SELECT array_agg(unidade_sk ORDER BY id_filial) FROM analytics.dim_unidade) IS DISTINCT FROM ARRAY[2,1,3]
 OR NOT EXISTS(SELECT FROM analytics.dim_unidade WHERE id_filial=20 AND nome_unidade='Centro atualizado')
 OR (SELECT count(*) FROM analytics.dim_tempo)<>5
 OR NOT EXISTS(SELECT FROM analytics.dim_tempo WHERE tempo_sk=20260102 AND feriado)
 OR NOT EXISTS(SELECT FROM analytics.fato_cmv WHERE unidade_sk=1 AND linhas_origem=2 AND categoria_insumo IS NULL AND qtd_real_kg=2 AND linhas_quantidade_sinalizada=1 AND desvio_cmv_percentual IS NULL)
 OR NOT EXISTS(SELECT FROM analytics.fato_cmv WHERE unidade_sk=2 AND tempo_sk=20260104 AND nome_insumo='Feijao')
 OR NOT EXISTS(SELECT FROM analytics.fato_desperdicio WHERE id_registro_origem=1 AND peso_kg=7)
 OR NOT EXISTS(SELECT FROM analytics.fato_desperdicio WHERE id_registro_origem=2 AND unidade_sk=2 AND tempo_sk=20260104)
 OR NOT EXISTS(SELECT FROM analytics.fato_termometria WHERE id_registro_origem=1 AND temperatura_celsius=65)
 OR NOT EXISTS(SELECT FROM analytics.fato_termometria WHERE id_registro_origem=2 AND unidade_sk=2 AND hora_afericao='09:10' AND temperatura_celsius IS NULL)
 THEN RAISE EXCEPTION 'Falha de conteúdo'; END IF;
 IF EXISTS (SELECT FROM analytics.fato_cmv f LEFT JOIN analytics.dim_unidade u USING(unidade_sk)
 LEFT JOIN analytics.dim_tempo d USING(tempo_sk) WHERE u.id_filial IS DISTINCT FROM f.id_filial OR d.data IS DISTINCT FROM f.data_competencia) THEN RAISE EXCEPTION 'Integridade fato_cmv'; END IF;
 IF EXISTS (SELECT FROM analytics.fato_desperdicio f LEFT JOIN analytics.dim_unidade u USING(unidade_sk)
 LEFT JOIN analytics.dim_tempo d USING(tempo_sk) WHERE u.id_filial IS DISTINCT FROM f.id_filial OR d.data IS DISTINCT FROM f.data_registro) THEN RAISE EXCEPTION 'Integridade fato_desperdicio'; END IF;
 IF EXISTS (SELECT FROM analytics.fato_termometria f LEFT JOIN analytics.dim_unidade u USING(unidade_sk)
 LEFT JOIN analytics.dim_tempo d USING(tempo_sk) WHERE u.id_filial IS DISTINCT FROM f.id_filial OR d.data IS DISTINCT FROM f.data_registro) THEN RAISE EXCEPTION 'Integridade fato_termometria'; END IF;
END $test$;
SQL
echo 'OK inclusões, alterações, chaves, granularidade, referências e nulos'
before=$(fingerprint)
run aplicar
[[ $(fingerprint) == "$before" ]]
echo 'OK idempotência incluindo xmin'
sql -c 'UPDATE silver_v2.consumo_cmv SET data_competencia=DATE $$2026-01-04$$ WHERE id_consumo=2'
fail_expected 'fato_cmv: chave ausente ou redução'
echo 'OK bloqueio de redução'
sql <<'SQL'
UPDATE silver_v2.consumo_cmv SET data_competencia='2026-01-02',qtd_real_kg=99 WHERE id_consumo=2;
UPDATE silver_v2.filiais_pe SET nome_unidade='Reverter';
INSERT INTO silver_v2.estoque_lotes(data_recebimento) VALUES ('2026-01-05');
UPDATE silver_v2.desperdicio_rdc216 SET peso_kg=99;
UPDATE silver_v2.termometria_rdc216 SET id_filial=999 WHERE id_afericao=2;
SQL
fail_expected 'fato_termometria: dimensão não resolvida'
echo 'OK rollback após mudanças em quatro tabelas'
sql -c 'BEGIN; LOCK analytics.dim_unidade IN SHARE ROW EXCLUSIVE MODE; SELECT pg_sleep(6); ROLLBACK' &
pid=$!
for i in {1..40}; do
  if [[ $(sql -c "SELECT EXISTS(SELECT FROM pg_locks WHERE relation='analytics.dim_unidade'::regclass AND mode='ShareRowExclusiveLock' AND granted)") == t ]]; then break; fi
  sleep .1
done
fail_expected 'could not obtain lock'
wait "$pid"
echo 'OK concorrência e preservação das cinco tabelas'
