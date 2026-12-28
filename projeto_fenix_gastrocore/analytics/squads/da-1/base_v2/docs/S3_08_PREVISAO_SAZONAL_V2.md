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

0/60 correspondências diretas insumo/filial entre fontes. P06 parcialmente superada pela presença da tabela de lotes, resolução formal não comprovada. De-para, unidades, referência temporal e escopo atualizado pendentes de confirmação. Não integrar, não estimar compras, não encerrar issue. Nenhuma alteração Bronze/Silver.

## Instalação e testes

Executar os dois scripts CREATE VIEW e o script de testes em uma única transação psql com ON_ERROR_STOP e --single-transaction. CREATE VIEW sem OR REPLACE protege objetos existentes. Testes de regressão específicos da base auditada, não reexecutam o backtest. Resultados de instalação ainda pendentes; scripts preparados, não executados no PostgreSQL local do responsável. Não publicar sem autorização.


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

A integracao entre previsao e estoque permanece bloqueada
pela ausencia de equivalencias validadas entre os insumos.

A resolucao formal da P06, o alinhamento dos criterios
atualizados e a homologacao pela CESIC permanecem pendentes.

Esta entrega e parcial e nao implica encerramento da
Issue #31.
