#!/usr/bin/env bash
# Fenix GastroCore - Bronze v2: conferencia CSV x Bronze, valor a valor (so leitura).
# Exporta cada tabela de bronze_v2 (so as colunas de origem, sem _loaded_at/_source_file)
# para CSV e compara com o arquivo original, as duas versoes ordenadas (LC_ALL=C).
# Hash igual = mesmo conteudo, linha a linha e byte a byte (ordem das linhas ignorada).
# Uso: bash 04_conferir_csv_x_bronze.sh <pasta_dos_csvs> [container]   (padrao: fenix-teste)
set -euo pipefail
DIR="${1:?informe a pasta dos CSVs originais}"
CONT="${2:-fenix-teste}"
PSQL="${PSQL:-docker exec -i $CONT psql -U gastrocore -d gastrocore -q -v ON_ERROR_STOP=1}"
export LC_ALL=C
falhas=0
printf "%-24s %-14s %-14s %s\n" tabela sha_csv sha_bronze resultado
for t in filiais_pe consumo_cmv desperdicio_rdc216 processamento_proteinas requisicoes_compras cardapios_faturamento estoque_lotes termometria_rdc216; do
  f="$DIR/gastrocore_$t.csv"
  cols=$(head -1 "$f" | tr -d '\r')
  a=$(sort "$f" | sha256sum | cut -c1-12)
  b=$($PSQL -c "\copy (SELECT $cols FROM bronze_v2.$t) TO STDOUT WITH (FORMAT CSV, HEADER TRUE)" | sort | sha256sum | cut -c1-12)
  if [ "$a" = "$b" ]; then r=IGUAL; else r=DIFERENTE; falhas=$((falhas+1)); fi
  printf "%-24s %-14s %-14s %s\n" "$t" "$a" "$b" "$r"
done
echo "RESULTADO: $([ $falhas -eq 0 ] && echo APROVADO || echo "REPROVADO ($falhas tabelas)")"
exit $falhas
