#!/usr/bin/env bash
set -euo pipefail
umask 077
if [[ $# != 4 || ! $1 =~ ^(simular|aplicar)$ ]]; then
  echo "Uso: bash executar.sh simular|aplicar CONTAINER BANCO USUARIO" >&2
  exit 2
fi
cd "$(dirname "$0")"
dir=${GOLD_LOG_DIR:-"$HOME/.local/state/fenix_gold_v2"}
mkdir -p "$dir"
log=$(mktemp "$dir/$(date -u +%Y%m%dT%H%M%SZ)-$1-XXXXXX.log")
echo "Log: $log"
aplicar=off
if [[ $1 == aplicar ]]; then aplicar=on; fi
echo "$(date -u +%FT%TZ) modo=$1 container=$2 banco=$3 usuario=$4" >> "$log"
rc=0
docker exec -i "$2" psql -X -w -U "$4" -d "$3" -v ON_ERROR_STOP=1 -v aplicar="$aplicar" -f - < sincronizar.sql >> "$log" 2>&1 || rc=$?
echo "$(date -u +%FT%TZ) psql_rc=$rc" >> "$log"
cat "$log"
exit "$rc"
