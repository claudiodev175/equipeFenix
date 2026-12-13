# Validação técnica do dicionário de dados (Silver)

**Data:** 13/12/2026 · **Responsável:** DA-1 (Bronze/Silver) · **Tipo:** validação técnica (não é homologação de negócio)

## Escopo
- **Artefato validado:** `Data Quality/dicionario_dados.csv` (74 colunas, 5 tabelas)
- **Referência:** tabelas `silver.gastrocore_*_silver` geradas por `analytics/squads/da-1/python/silver.py --apply`
- **Ambiente:** PostgreSQL 16 descartável (container `fenix-teste`, porta 5433), Bronze carregada pelos scripts oficiais (91 registros, SHA-256 5/5)

## Resultado
| Nível | Pergunta | Resultado |
|---|---|---|
| 1. Estrutura | As colunas do dicionário existem na Silver, e vice-versa? | 74/74, 0 divergências |
| 2. Tipo | O tipo documentado é o tipo gravado? | 74/74, 0 divergências |
| 3. Perfil | Nulos %, distintos, mínimo e máximo batem com os dados? | 74/74 nas 4 medidas, 0 divergências |

| Tabela | Colunas |
|---|---|
| consumo_cmv | 17 |
| desperdicio_rdc216 | 16 |
| filiais_pe | 11 |
| processamento_proteinas | 17 |
| requisicoes_compras | 13 |

## Regras de comparação
- Equivalência de tipos: `texto` → `text`; `decimal` → `double precision`; `inteiro` → `bigint`; `data` → `date`.
- Nulos %: `100 × nulos / linhas`, com 1 casa decimal.
- Mínimo e máximo: comparados como número (colunas numéricas) ou data; não comparados em colunas de texto (o dicionário não os documenta).

## Limitações
- **Não substitui a homologação de negócio:** as colunas `descricao_proposta` e `regras_dq_aplicadas` precisam ser confirmadas pela equipe e pela CESIC (P01–P07). Por isso, `validado_pelo_time` **não** foi preenchida.
- Dados sintéticos (91 registros): o perfil vale para este conjunto; com dados novos, a validação deve ser executada de novo.

## Observação para o schema v0.4.0
Os valores monetários e as quantidades da Silver estão em `double precision` (ponto flutuante). Recomenda-se avaliar `numeric` para valores em R$, por ser exato.

## Como reproduzir
```bash
# com o fenix-teste no ar e a Silver carregada
docker cp "Data Quality/dicionario_dados.csv" fenix-teste:/tmp/dicionario_dados.csv
docker exec -i fenix-teste psql -U gastrocore -d gastrocore -X -q -v ON_ERROR_STOP=1 <<'SQL'
CREATE SCHEMA IF NOT EXISTS dq;
DROP TABLE IF EXISTS dq.dicionario;
CREATE TABLE dq.dicionario (tabela text, coluna text, tipo_inferido text, nulos_pct text, distintos text,
  minimo text, maximo text, exemplo text, descricao_proposta text, regras_dq_aplicadas text, validado_pelo_time text);
\copy dq.dicionario FROM '/tmp/dicionario_dados.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
SQL
docker exec -i fenix-teste psql -U gastrocore -d gastrocore -X -q -v ON_ERROR_STOP=1 < "Data Quality/validacao_dicionario_dados.sql"
```
Resultado esperado: os níveis 1 e 2 sem linhas; no nível 3, `74 | 74 | 74 | 74 | 74 | 74` e nenhuma divergência.

## Próximos passos para a equipe
| # | Ação | Responsável |
|---|---|---|
| 1 | Homologar as descrições (`descricao_proposta`) das 5 tabelas | Gustavo (@ghdss-science) |
| 2 | Homologar as regras de DQ (`regras_dq_aplicadas`) com o Quality Gate (#8) | Guilherme (@Guiferxz) |
| 3 | Decidir `numeric` × `double precision` para valores em R$ (schema v0.4.0) | Gustavo + Wellington |
| 4 | Preencher `validado_pelo_time` depois dos itens 1 e 2 | Wilson (@WilsonAgomes) |
| 5 | Avaliar o impacto na Gold | Cláudio (@claudiodev175) |
