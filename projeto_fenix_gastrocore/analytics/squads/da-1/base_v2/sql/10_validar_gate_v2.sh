#!/usr/bin/env bash
set -euo pipefail

# Regressao exclusiva da base v2 auditada.
# Nao utilizar como aprovacao geral de qualidade.

CONTAINER="${1:?Informe o container de teste}"

case "$CONTAINER" in
    fenix-pacote02-teste) ;;
    *)
        echo "Container nao autorizado para este teste."
        exit 1
        ;;
esac

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG="$(mktemp)"
trap 'rm -f "$LOG"' EXIT

PSQL=(
    docker exec -i "$CONTAINER"
    psql -X -U gastrocore -d gastrocore
    -v ON_ERROR_STOP=1
)

RC=0

"${PSQL[@]}" \
    < "$DIR/07_gate_v2.sql" \
    > "$LOG" 2>&1 || RC=$?

cat "$LOG"

if [ "$RC" -ne 3 ]; then
    echo "FALHA: codigo de saida inesperado: $RC"
    exit 1
fi

if [ "$(grep -c '^ERROR:' "$LOG" || true)" -ne 1 ]; then
    echo "FALHA: quantidade inesperada de erros SQL."
    exit 1
fi

if ! grep -Fxq \
    'ERROR:  GATE V2 REPROVADO: 36 ocorrencias de severidade ERRO (ver silver_v2.quality_issues)' \
    "$LOG"; then
    echo "FALHA: mensagem de reprovação inesperada."
    exit 1
fi

if ! grep -Fxq 'COMMIT' "$LOG"; then
    echo "FALHA: persistencia nao confirmada."
    exit 1
fi

CONTAGENS="$("${PSQL[@]}" -Atc "
SELECT count(*) || '|' ||
       count(*) FILTER (WHERE severidade='ERRO') || '|' ||
       count(*) FILTER (WHERE severidade='ALERTA') || '|' ||
       count(*) FILTER (WHERE severidade='INFO')
FROM silver_v2.quality_issues;
")"

if [ "$CONTAGENS" != "97|36|49|12" ]; then
    echo "FALHA: ocorrencias divergentes: $CONTAGENS"
    exit 1
fi

echo "GATE: REPROVACAO DE QUALIDADE ESPERADA"
echo "REGRESSAO TECNICA DO GATE: APROVADA"
echo "97 ocorrencias persistidas."
