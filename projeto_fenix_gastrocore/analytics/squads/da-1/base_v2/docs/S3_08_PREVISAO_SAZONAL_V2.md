# S3-08 — Previsão sazonal e estoque utilizável (v2)

Issue #31 | 28/12/2026 | Entrega parcial proposta, não homologada.

## Fontes e método

PostgreSQL: silver_v2.consumo_cmv (8.640 registros, 12 insumos, 5 filiais, 18/06–14/12/2026) e silver_v2.estoque_lotes (130 lotes). Base sintética. Cada combinação insumo/filial tem 60 dias observados, não 180. Ausência não significa zero. Somar turnos por dia antes de calcular médias. Segregar o dia inteiro se houver quantidade negativa/nula ou IDs 1641, 1649, 3981 (chave repetida e turno isolado, sem correção homologada). Manter zero. Quatro grupos diários segregados na simulação. IDs específicos da versão auditada, não regra universal.

## Evidência de simulação informada pelo responsável

Treino 18/06–02/11: 2.756 grupos diários; validação 03/11–14/12: 840; 420 grupos sazonais testados, mínimo de cinco observações de treino, nenhuma previsão ausente. Consumo real 107.750,80 kg.

| Método | Previsto kg | MAE kg | WAPE % | Viés % |
|---|---:|---:|---:|---:|
| Simples | 109166,51 | 46,9661 | 36,6137 | 1,3139 |
| Semanal | 109308,31 | 35,3683 | 27,5723 | 1,4455 |

Redução relativa do MAE ~24,69%; WAPE -9,0414 pontos percentuais. Resultado condicional aos dias observados, não previsão de demanda de calendário, nem economia comprovada. Janela de 42 dias escolhida após auditoria de cobertura; não há validação externa ou meta de erro homologada. A view final usa todo o histórico válido (3.596 grupos diários esperados), não as médias do teste.

## Estoque

Referência inferida 14/12/2026 (128/130 registros concordam). Validade igual à referência considerada válida, convenção pendente. Prioridade: datas inconsistentes, saldo inconsistente, vencido, unidade inconsistente, utilizável. 119 utilizáveis, 7 vencidos exclusivos, 2 datas inconsistentes (também vencidos), 2 saldos negativos. Nove vencidos pela data. Saldos candidatos: 5.425 KG, 695,20 UN, 60,30 GL; não somar unidades. Segregar negativos pode elevar saldo líquido, sem comprovar inventário físico. Zero na coluna saldo_utilizavel significa contribuição excluída, não estoque físico zero.

## Bloqueios e aceite

Diagnóstico inicial: 0/60 correspondências diretas por nome e filial. A integração provisória posterior foi autorizada internamente apenas para arroz e feijão em KG. P06 tecnicamente encaminhada quanto à fonte de estoque, sem homologação formal. Não estimar compras automaticamente. Nenhuma alteração Bronze/Silver.

## Instalação e testes

As views utilizam CREATE OR REPLACE VIEW. Executar os testes pelo instalador integrado após a integração dos PRs. A transação é controlada pelo próprio executor, com ON_ERROR_STOP. Duas instalações foram aprovadas no PostgreSQL isolado. Os testes são específicos da base auditada e não reexecutam o backtest.


## Evidencias da instalacao local

Data da validacao: 28/12/2026.

As duas views foram instaladas no PostgreSQL local em uma
unica transacao, com os tres testes de regressao aprovados.

| Indicador | Resultado |
|---|---:|
| Views instaladas | 2 |
| teste_previsao | 1 |
| teste_medias | 1 |
| teste_estoque | 1 |
| Grupos sazonais | 420 |
| Filiais | 5 |
| Insumos | 12 |
| Observacoes diarias validas | 3596 |
| Menor amostra sazonal final | 7 |
| Maior amostra sazonal final | 10 |
| Lotes classificados | 130 |
| Lotes utilizaveis candidatos | 119 |
| Lotes vencidos pela data | 9 |
| Vencidos com saldo utilizavel | 0 |
| Saldo utilizavel KG | 5425.00 |
| Saldo utilizavel UN | 695.20 |
| Saldo utilizavel GL | 60.30 |
| Registros Silver de consumo | 8640 |
| Registros Silver de estoque | 130 |

A consulta independente posterior confirmou a existencia
das duas views e os resultados esperados.

A integridade da Silver foi conferida por contagem de
registros, sem comparacao integral dos valores.

Na instalação inicial das duas views, a integração permanecia bloqueada. A complementação posterior estabeleceu integração provisória de cobertura parcial. A validação formal das equivalências continua pendente.

A resolução interna da P06, quanto à definição da fonte de estoque e à validade, está registrada na complementação técnica abaixo. A confirmação formal da P06 e dos critérios atualizados, bem como a homologação pela CESIC, permanecem pendentes.

Esta entrega e parcial e nao implica encerramento da
Issue #31.
## Complementacao tecnica - 28/12/2026

Esta secao atualiza o status das evidencias anteriores.
As anotacoes historicas de pendencias devem ser
interpretadas conforme a etapa em que foram registradas.

As views vw_previsao_sazonal e vw_estoque_utilizavel
ja foram instaladas e validadas no PostgreSQL local.

A complementacao acrescenta:

- analytics.vw_depara_insumos
- analytics.vw_previsao_estoque_integrada

A validacao controlada das novas views apresentou
17 de 17 verificacoes aprovadas, incluindo idempotencia.

Foram preservados 420 grupos sazonais, dos quais 70
possuem integracao provisoria de estoque em KG.

O saldo integrado corresponde a 2036,00 kg de arroz
e feijao, sem duplicacao entre dias da semana.

A P06 foi resolvida internamente quanto a definicao
da fonte de estoque e validade, sem homologacao CESIC.

A documentacao complementar, as evidencias e as
limitacoes encontram-se em:

[S3_08_INTEGRACAO_ESTOQUE_V2.md](S3_08_INTEGRACAO_ESTOQUE_V2.md)

A Issue #31 continua aberta, com cobertura parcial
das equivalencias e homologacao externa nao realizada.

## Atualizacao tecnica - Pacote 02

As views de previsao e estoque utilizam
CREATE OR REPLACE VIEW.

Os testes booleanos integram o executor
sql/09_instalar_validar_views_v2.sql.

A integracao provisoria de arroz e feijao foi
validada internamente, restrita a KG.

As limitacoes de equivalencia, validade e
representatividade historica permanecem.

O saldo de estoque nao deve ser somado entre
dias da semana.
