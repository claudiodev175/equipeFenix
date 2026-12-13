#!/usr/bin/env bash
# Fenix GastroCore | Suite de integridade do Star Schema (banco DESCARTAVEL)
# Uso: tests/star_schema/run_star_schema_tests.sh  (venv ativo, POSTGRES_PORT=5433, container fenix-teste)
# Depende de analytics/squads/da-1/python/gold.py (entrega Gold da Sprint 2, ainda fora da main).
# Saida: 0 = todos os testes passaram e a diferenca entre as 2 execucoes e zero
set -Eeuo pipefail

CONTAINER="${CONTAINER:-fenix-teste}"
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CLONE="${CLONE:-$(cd "$DIR/../.." && pwd)}"          # raiz de projeto_fenix_gastrocore
GOLD_ROOT="${GOLD_ROOT:-$CLONE}"                      # onde esta analytics/squads/da-1/python/gold.py
OUT="${OUT_DIR:-$HOME/fenix_testes_saida}/saida_$(date +%Y%m%d_%H%M%S)"   # evidencias fora do repositorio

# --- Travas de seguranca: so roda no banco de teste ---
[ "${POSTGRES_PORT:-}" = "5433" ] || { echo "[ABORTADO] POSTGRES_PORT precisa ser 5433 (banco de teste)."; exit 2; }
docker ps --format '{{.Names}}' | grep -qx "$CONTAINER" || { echo "[ABORTADO] Container $CONTAINER nao esta rodando."; exit 2; }
python -c "import pandas, psycopg" 2>/dev/null || { echo "[ABORTADO] Ative o venv: source ~/venvs/fenix/bin/activate"; exit 2; }
[ -f "$GOLD_ROOT/analytics/squads/da-1/python/gold.py" ] || { echo "[ABORTADO] gold.py nao encontrado em $GOLD_ROOT (defina GOLD_ROOT)."; exit 2; }
mkdir -p "$OUT"

psqlt() { docker exec -i -e PGOPTIONS='-c client_min_messages=warning' "$CONTAINER" \
          psql -U gastrocore -d gastrocore -X -q -v ON_ERROR_STOP=1 "$@"; }

executar_pipeline() {
  local n="$1"
  echo "== Execucao $n: Bronze (scripts oficiais do clone)"
  for f in "$CLONE"/gastrocore_*.csv "$CLONE"/database/init/01_schemas.sql \
           "$CLONE"/database/bronze/01_bronze_tables.sql "$CLONE"/database/bronze/02_load_bronze.sql; do
    docker cp "$f" "$CONTAINER":/tmp/ >/dev/null
  done
  psqlt -f /tmp/01_schemas.sql -f /tmp/01_bronze_tables.sql -f /tmp/02_load_bronze.sql
  echo "== Execucao $n: Silver (silver.py --apply)"
  (cd "$CLONE" && python analytics/squads/da-1/python/silver.py --apply) > "$OUT/silver_$n.log" 2>&1
  echo "== Execucao $n: Gold (gold.py --apply)"
  (cd "$GOLD_ROOT" && python analytics/squads/da-1/python/gold.py --apply) > "$OUT/gold_$n.log" 2>&1
  psqlt -At -F ' | ' < "$DIR/snapshot.sql"       >  "$OUT/snapshot_$n.txt"
  psqlt -At -F ' | ' < "$DIR/quality_checks.sql" >> "$OUT/snapshot_$n.txt"
}

executar_pipeline 1
executar_pipeline 2

echo
echo "================ RESULTADOS ================"
psqlt -At -F ' | ' < "$DIR/quality_checks.sql" | tee "$OUT/testes.txt"

if diff -u "$OUT/snapshot_1.txt" "$OUT/snapshot_2.txt" > "$OUT/diferenca_execucoes.txt"; then
  echo "4_IDEMPOTENCIA | pipeline completo 2x: contagens, somas e md5 de $(grep -c '' "$OUT/snapshot_1.txt") linhas de metrica | OK | diferenca = 0"
  IDEM=0
else
  echo "4_IDEMPOTENCIA | pipeline completo 2x | FALHA | ver $OUT/diferenca_execucoes.txt"
  IDEM=1
fi

FALHAS=$(grep -c ' | FALHA | ' "$OUT/testes.txt" || true)
SEM_DADOS=$(grep -c ' | SEM_DADOS | ' "$OUT/testes.txt" || true)
echo "============================================"
echo "Falhas: $FALHAS | Idempotencia: $([ "$IDEM" = 0 ] && echo OK || echo FALHA) | Testes sem dados (nao conclusivos): $SEM_DADOS"
echo "Evidencias: $OUT"
[ "$FALHAS" = 0 ] && [ "$IDEM" = 0 ] && { echo "[APROVADO]"; exit 0; }
echo "[REPROVADO]"; exit 1
