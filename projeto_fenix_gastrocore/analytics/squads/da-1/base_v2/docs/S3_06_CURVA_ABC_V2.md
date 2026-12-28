# Fênix GastroCore — Sprint 3 | S3-06

**Issue:** [#29 — vw_curva_abc (80/15/5)](https://github.com/claudiodev175/equipeFenix/issues/29)

**Data:** 28/12/2026

**Situação:** implementação local validada; versionamento e homologação CESIC pendentes.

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
Pré-requisitos: schema `analytics`, tabela fonte v2 e permissões adequadas. Em ambiente novo, executar `psql -v ON_ERROR_STOP=1 -f vw_curva_abc.sql` com conexão ao banco correto; depois `psql -v ON_ERROR_STOP=1 -f test_vw_curva_abc.sql`. No banco local já instalado, executar somente o teste. O script de instalação não substitui views existentes e confirma sua própria transação; o teste separado é somente leitura. Os valores fixos são de regressão do recorte auditado, não metas universais.

Evidência informada pelo responsável: duas respostas `CREATE VIEW`, duas `COMMENT`, `teste_curva_abc = 1`, `teste_divergencias = 1` e `COMMIT`. Em 28/12/2026, o arquivo test_vw_curva_abc.sql foi executado independentemente no PostgreSQL local. Os testes retornaram teste_curva_abc = 1 e teste_divergencias = 1, com encerramento ROLLBACK. Todos os critérios de aceite atualizados foram atendidos. O script de instalação separado permanece não executado em ambiente novo, pois as views já existem no banco local.

## 7. Limitações e entrega
A classificação é global; filtros de filial, turno e período não recalculam a classe. Concentração de CMV não implica desperdício. O diagnóstico refere-se à base fornecida, não à representatividade de toda a operação real. Não alterar a origem para eliminar divergências.

Próximo passo: conferir os arquivos no ambiente local, versionar somente os arquivos aprovados e preparar PR para a branch `staging` do repositório CESIC, mediante autorização. Homologação formal pendente.
