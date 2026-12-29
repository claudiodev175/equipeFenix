# Fênix GastroCore — Sprint 3 | S3-06

**Issue:** [#29 — vw_curva_abc (80/15/5)](https://github.com/claudiodev175/equipeFenix/issues/29)

**Data:** 28/12/2026

**Situação:** implementação e regressão validadas em PostgreSQL isolado; artefatos versionados no commit-base `e5014bf` da consolidação do PR #45. A publicação das novas correções documentais e a homologação pela CESIC permanecem pendentes.

## 1. Objetivo
Classificar os insumos pelo CMV realizado acumulado e identificar divergências com a classificação de origem, conciliando 100% do valor financeiro.

## 2. Justificativa técnica
A implementação da Curva ABC considera a base v2, disponibilizada pela CESIC após o levantamento de necessidades complementares de dados durante o desenvolvimento do projeto. A atualização amplia a cobertura operacional e permite realizar a classificação financeira por insumo, preservando a rastreabilidade dos lançamentos e a integridade dos valores. Os resultados da v1 permanecem documentados como referência histórica, enquanto a v2 passa a constituir a base de referência proposta para as novas entregas analíticas.

A adoção da v2 e a atualização dos critérios de aceite foram alinhadas e aprovadas pela equipe, conforme confirmação do responsável pela entrega em 28/12/2026. Isso não equivale à homologação formal pela CESIC.

## 3. Fonte e metodologia
- PostgreSQL, `silver_v2.consumo_cmv`, período 18/06/2026 a 14/12/2026; 8.640 lançamentos, 12 insumos, 5 filiais e 3 turnos.
- Agregar `cmv_realizado_reais` por `nome_insumo`; ordenar por valor decrescente e nome como desempate.
- Participação = CMV do insumo / CMV total × 100. Acumulado inclui o insumo atual. Classe A até 80%, B acima de 80% até 95%, C acima de 95%. Não arredondar antes da classificação.
- A regra anterior produziria 7/4/1 insumos e 1.441 divergências; a posterior produz 6/4/2 e 3 divergências. A escolha segue os limites literais, não apenas a concordância com a origem.
- Comparar cada lançamento com a classe global de seu insumo; normalizar os rótulos `Curva A/B/C` apenas na comparação.
- A v1 tinha referência histórica de 20 lançamentos, 9 A/5 B/6 C e 6 divergências, reproduzida por acumulado anterior por lançamento. Não comparar diretamente com a v2 por insumo.

## 4. Implementação
`analytics.vw_curva_abc`: uma linha por insumo, posição, quantidade de lançamentos, CMV, total, acumulado, percentuais e classe.

`analytics.vw_curva_abc_divergencias`: ID, data, filial, turno, insumo, classe original e calculada, CMV dos lançamentos divergentes.

Preservar Bronze, Silver e `analytics.vw_ind04_abc_desvio_cmv` (indicador distinto, desvio de CMV da v1).

## 5. Resultados observados no PostgreSQL local
| Classe | Insumos | Lançamentos | CMV (R$) | Participação (%) |
|---|---:|---:|---:|---:|
| A | 6 | 4320 | 6.051.225,53 | 79,7508 |
| B | 4 | 2880 | 1.027.920,13 | 13,5472 |
| C | 2 | 1440 | 508.525,20 | 6,7020 |
| Total | 12 | 8640 | 7.587.670,86 | 100,0000 |

CMV orçado: R$ 7.045.253,47; desvio registrado e recalculado: R$ 542.417,39; diferença de conciliação: R$ 0,00.

| ID | Data | Filial | Turno | Insumo | Origem | Calculada | CMV (R$) |
|---:|---|---:|---|---|---|---|---:|
| 511 | 2026-06-28 | 4 | Almoco | Batata Inglesa Lisa | Curva A | B | 798,32 |
| 1641 | 2026-07-22 | 2 | Ceia | Acem Bovino em Cubos | Curva B | A | 3.197,46 |
| 3981 | 2026-09-08 | 5 | Jantar | Coxa e Sobrecoxa Desossada | Curva C | A | 453,92 |

Total divergente: 3 registros (0,0347%); CMV associado R$ 4.449,70, não prejuízo. Concordância: 99,9653%.

## 6. Reprodução e testes
Pré-requisitos: Silver v2 carregada e permissões adequadas. O schema analytics é criado quando necessário. As views utilizam CREATE OR REPLACE VIEW. Os testes dependem da tabela temporária aceite_resultados e devem ser executados pelo instalador integrado após a integração dos PRs. Os valores fixos são referências de regressão, não metas universais.

Histórico: os testes anteriores retornavam 1. No Pacote 02, os testes booleanos retornaram true em duas instalações no PostgreSQL isolado. A idempotência e o rollback foram comprovados.

## 7. Limitações e entrega
A classificação é global; filtros de filial, turno e período não recalculam a classe. Concentração de CMV não implica desperdício. O diagnóstico refere-se à base fornecida, não à representatividade de toda a operação real. Não alterar a origem para eliminar divergências.

Próximo passo: publicar as correções no PR da equipe Fênix e integrar as branches dependentes. A entrega formal à CESIC permanece separada.

## Atualizacao tecnica - Pacote 02

As duas views ABC utilizam CREATE OR REPLACE VIEW.

Os testes retornam resultados booleanos no formato
teste, ok e detalhe, por meio da tabela temporaria
aceite_resultados criada pelo executor integrado.

A instalacao e os testes devem ser executados pelo
script sql/09_instalar_validar_views_v2.sql, quando
todos os componentes dos PRs estiverem integrados.

A validacao isolada confirmou duas instalacoes,
preservacao dos objetos e rollback diante de falha.
