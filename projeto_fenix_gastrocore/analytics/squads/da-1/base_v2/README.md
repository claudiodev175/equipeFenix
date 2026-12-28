# Base v2 da CESIC — Bronze v2, Silver v2 e Quality Gate v2 (squad DA-1)

16/12/2026 · Responsável: Well (DA-1) · Revisão: Guilherme (Quality Gate), Gustavo e Cláudio

## O que é

A CESIC publicou no Portal APONTI uma base nova: 6 meses (18/06 a 14/12/2026), 8 CSVs, `gastrocore_schema.json` v2.2.0. Esta pasta traz os scripts que carregam essa base no PostgreSQL **em schemas separados**, sem tocar na v1 (`bronze` e `silver`, 91 registros):

| Schema | Conteúdo | Linhas |
|---|---|---:|
| `bronze_v2` | 8 tabelas, todos os campos como TEXT, iguais aos CSVs | 20.824 |
| `silver_v2` | 8 tabelas tipadas e padronizadas (regras R1–R8 no topo do `05`) + `quality_issues` | 20.807 |

Os CSVs estão em `projeto_fenix_gastrocore/data/bronze_v2/` (hashes em `docs/SHA256SUMS_csv_v2.txt`; o `.gitattributes` impede o Git de mexer nas quebras de linha).

## Ordem de execução

Os scripts esperam os CSVs em `/dados` e os `.sql` em `/sql` **dentro do container**. Num banco de teste: `docker run ... -v <pasta_csv>:/dados:ro -v <pasta_sql>:/sql:ro postgres:16`. No container do compose: `docker cp <pasta_csv>/. fenix-gastrocore-db:/dados/` e o mesmo para `/sql`.

| # | Script | Faz | Resultado esperado |
|---|---|---|---|
| 00 | `00_foto_v1.sql` | Foto só leitura da v1 (contagem + impressão por tabela) | Rodar antes e depois: `diff` vazio |
| 01 | `01_bronze_v2_tables.sql` | Cria `bronze_v2` e 8 tabelas | 8 × CREATE TABLE |
| 02 | `02_load_bronze_v2.sql` | Carga em transação (TRUNCATE só de `bronze_v2` + `\copy`) | — |
| 03 | `03_conferir_bronze_v2.sql` | Contagem × schema.json | 8 × OK |
| 04 | `04_conferir_csv_x_bronze.sh <pasta_csv> [container]` | CSV × Bronze, valor a valor (SHA-256 ordenado) | 8 × IGUAL, APROVADO |
| 05 | `05_silver_v2.sql` | Recarga transacional com staging temporaria, preservando tabelas e dependencias | 20.807 linhas |
| 06 | `06_conferir_silver_v2.sql` | Contagens, falhas de tipo, domínios, impressões | 8 × OK, 0 falhas |
| 07 | `07_gate_v2.sql` | Gate v2: 20 regras → `silver_v2.quality_issues` | 36 ERRO, 49 ALERTA, 12 INFO; **exit 3 = REPROVADO (esperado)** |
| 08 | `08_conferir_gate_v2.sql` | Ocorrências por regra + impressão | TOTAL 97, impressão `e5d887a6…` |

Comando base: `docker exec <container> psql -U gastrocore -d gastrocore -v ON_ERROR_STOP=1 -f /sql/<script>`. A recarga da Silver preserva as tabelas existentes
e suas views dependentes. As oito transformacoes originais
sao executadas em staging temporaria, dentro de uma unica
transacao.

Estruturas incompativeis interrompem a recarga.
A idempotencia deve ser comprovada pela equivalencia
dos dados operacionais em duas execucoes, desconsiderando
o metadado temporal `_processed_at`.

O Gate deve ser executado e conferido separadamente.
O codigo 3 pode representar a reprovacao de qualidade
esperada, mas tambem pode indicar erro de script no psql.
Confirmar a mensagem final do Gate, a persistencia das
ocorrencias e as contagens pelo script 08 antes de
considerar a execucao tecnicamente concluida.

Impressões de referência da `silver_v2` (06): cardápios `232fbcae…`, consumo `c6f5ed63…`, desperdício `61c6860b…`, estoque `f73a02e3…`, filiais `9524670e…`, proteínas `2f1bf45c…`, compras `4194f89d…`, termometria `02b67654…`.

## Por que o Gate reprova

A CESIC avisou que a sujeira é proposital (negativos, temperaturas de 712 °C e 999 °C, PB < PL, FC < 1…). A Silver **não corrige** nada sem regra aprovada; o Gate marca. Detalhes: `docs/GUIA_EQUIPE_GATE_V2.md` e `docs/proposta_regras_gate_v2_2026-12-16.md`. Para o Power BI e demais camadas analiticas, aplicar a RN03: tratar os erros conforme a finalidade do indicador, preservando valores validos e documentando as exclusoes e sinalizacoes.

## Evidências (`evidencias/`)

Saídas reais no banco de teste (`fenix-teste`) e no banco oficial (`fenix-gastrocore-db`), 16/12/2026. Observação: `silver_v2_conf_exec1/2.txt` (teste) têm impressões de uma versão anterior do `06`, que ordenava pela collation do banco; a versão atual usa `COLLATE "C"` (ver `silver_v2_impressoes_collate_c.txt`). Backup do banco oficial feito antes da carga (fora do Git).

## Limites

- Dados sintéticos da CESIC; 6 meses; não comparáveis com a v1 (nenhum registro da v1 reaparece igual).
- O dicionário de dados da CESIC (PDF v0.4.0) não descreve as colunas novas; o significado vem das respostas da CESIC de 16/12.
- Severidades e tolerâncias do Gate são propostas da DA-1, a validar com a equipe.

## Validacao tecnica do Pacote 01

A recarga transacional da Silver v2 foi validada
em PostgreSQL 16 isolado.

- 20824 registros Bronze.
- 20807 registros Silver.
- 17 duplicidades removidas.
- Zero falhas de conversao.
- 14 objetos preservados.
- 26 de 26 resultados de aceite aprovados.
- Zero divergencias operacionais.
- 97 ocorrencias do Quality Gate reproduzidas.

A comparacao desconsidera o metadado _processed_at.

[Evidencias da validacao](evidencias/VALIDACAO_PACOTE01_PR45.md)

Aprovacao tecnica interna, sem homologacao CESIC.
