# S3-08 — Integração experimental de previsão e estoque v2

Issue #31 / complemento ao PR #47. Decisão interna aprovada pelo responsável; P06 sem homologação formal. Base sintética, snapshot inferido de 14/12/2026.

## Evidências e decisões

- Consumo: 12 insumos, 5 filiais, 420 grupos sazonais. Estoque: 13 produtos. Compras: mesmos 13 nomes do estoque.
- Arroz e feijão: equivalência analítica provisória, exclusivamente KG, sem conversão ou fator de correção aplicado. Compras: 33 e 34 registros em KG, respectivamente. Identidade física e estágio bruto/líquido não comprovados.
- Arroz: 1.056 kg candidatos; feijão: 980 kg. Lote EST-0038: 162 UN, embalagem Fardo 30kg, excluído da integração, preservado na origem.
- Proteínas pendentes: acém, filé de frango e coxa/sobrecoxa. FC ponderado de processamento: 1,3002; 1,3195; 1,3042, respectivamente. Amostra: 119 de 120 registros passaram nos critérios exploratórios, em três filiais. Tolerância de balanço de massa de 0,05 kg não homologada. Não extrapolar nem aplicar FC à integração.
- Nenhuma correspondência exata por filial, produto e lote entre os 50 lotes candidatos e compras/processamento. Não implica inexistência de vínculo físico.
- Outros sete insumos sem correspondência identificada. Ausência de saldo validado é NULL, nunca zero imputado.

## Modelo e dependências

`analytics.vw_depara_insumos`: um registro por nome de insumo do CMV, status PROVISORIA, PENDENTE ou SEM_CORRESPONDENCIA. Depende de silver_v2.consumo_cmv.

`analytics.vw_previsao_estoque_integrada`: grão filial × insumo × dia ISO da semana; preserva previsão original e associa saldo candidato agregado por filial/produto/data de referência. Depende do de-para, vw_previsao_sazonal e vw_estoque_utilizavel. Somente lotes utilizáveis KG, não vencidos. Saldo repetido pelos dias da semana: não somar diretamente. Não calcula necessidade de compra, cobertura em dias ou economia.

## Aceite esperado (a executar)

420 grupos preservados; 70 integrados provisoriamente, 350 com saldo NULL; 10 pares filial/insumo (16,67% de 60); 2.036 kg sem repetição semanal. O teste verifica também reconciliação por filial, escopo e preservação do lote em UN. Resultados esperados derivados das consultas locais anteriores, não resultados de execução destes novos scripts.

A ordem de dependência é previsão, estoque, de-para e integração. O executor integrado controla a transação e os testes booleanos. A idempotência das seis views DA1 e o rollback foram comprovados no Pacote 02. A issue 32 permanece aberta para as demais views. Não alterar Bronze/Silver. Homologação CESIC pendente.
## Evidencias de validacao - 28/12/2026

A validacao controlada no PostgreSQL local apresentou:

- Primeira execucao: 8 de 8 testes aprovados.
- Segunda execucao: 8 de 8 testes aprovados.
- Idempotencia dos resultados: aprovada.
- Total: 17 de 17 verificacoes aprovadas.
- 12 insumos no de-para.
- 2 equivalencias provisorias.
- 3 equivalencias pendentes.
- 7 insumos sem correspondencia.
- 420 grupos sazonais preservados.
- 70 grupos com integracao provisoria.
- 105 grupos com equivalencia pendente.
- 245 grupos sem correspondencia.
- 350 grupos sem saldo integrado.
- Arroz: 1056,00 kg em cinco filiais.
- Feijao: 980,00 kg em cinco filiais.
- Total integrado: 2036,00 kg, sem duplicacao semanal.
- Lote EST-0038: 162 UN preservadas, sem conversao.
- Silver: 8640 registros de consumo e 130 de estoque.
- Validacao experimental encerrada com ROLLBACK.

A instalacao local posterior foi autorizada pelo
responsavel tecnico e executada em transacao com
validacoes obrigatorias antes do COMMIT PostgreSQL.

As contagens da Silver foram preservadas. Essa evidencia
nao equivale a uma comparacao integral de seu conteudo.

## Resolucao tecnica interna da P06

Status: RESOLVIDA INTERNAMENTE QUANTO A FONTE DE DADOS.

A equipe adota silver_v2.estoque_lotes como fonte de
estoque, lote e validade para o escopo da Sprint 3.

A data de referencia e 14/12/2026, inferida da base.

Lotes vencidos nao integram o saldo utilizavel.
Saldos negativos e datas inconsistentes sao segregados.

Arroz e feijao possuem equivalencias analiticas
provisorias aprovadas internamente, exclusivamente em KG.

As tres proteinas permanecem pendentes de equivalencia.
Os outros sete insumos nao possuem correspondencia.

Nao foi demonstrada rastreabilidade por lote entre
estoque, compras e processamento.

A P06 deixa de bloquear tecnicamente o desenvolvimento
interno. A homologacao externa pela CESIC nao foi
realizada devido ao recesso.

Esta decisao nao constitui aprovacao externa das
equivalencias nem autoriza recomendacoes automaticas
de compras.

A base e sintetica. O saldo de estoque nao deve ser
somado entre os sete dias da semana.

A Issue #31 permanece aberta. Nenhum encerramento,
merge ou homologacao externa foi realizado.

## Resultado da validacao - Pacote 02

Os oito testes da integracao foram aprovados
nas duas instalacoes realizadas.

Foram preservados 420 grupos de previsao,
70 grupos com integracao provisoria e
2036 KG em dez pares filial-insumo.

Os testes dependem da tabela temporaria
aceite_resultados criada pelo executor integrado.

O rollback das views foi confirmado.

A integracao continua experimental e nao
representa homologacao das equivalencias.


## Reconciliação Power BI e prevenção de agregações indevidas - 29/12/2026

Validação técnica local entre PostgreSQL e Power BI Desktop.
Data de referência do estoque: 14/12/2026.

- Cinco filiais, doze insumos e sete dias da semana reconciliados.
- Vinte comparações por filial aprovadas, sem divergências.
- 420 linhas integradas, sendo 70 com integração provisória.
- Dez pares válidos de filial/insumo/data de referência.
- Arroz Parboilizado Tipo 1: 1.056,00 KG.
- Feijão Carioca Selecionado: 980,00 KG.
- Demais dez insumos: NULL/BLANK, sem integração válida.
- Soma bruta indevida: 14.252,00 KG.
- Saldo deduplicado: 2.036,00 KG.
- Fator de duplicação: 7.
- Zero candidatos compartilhados entre insumos.
- Zero pares com múltiplos candidatos.
- Zero registros incompletos entre as linhas integradas válidas.

| Medida reconciliada | Resultado |
|---|---:|
| Estoque Utilizável KG | 5.425,00 |
| Estoque Utilizável UN | 695,20 |
| Estoque Utilizável GL | 60,30 |
| Estoque Integrado Provisório KG | 2.036,00 |

Proteções confirmadas por consulta de metadados DAX:

- vw_estoque_utilizavel[saldo_utilizavel]:
  IsHidden=True; SummarizeBy=None.
- vw_previsao_estoque_integrada[saldo_estoque_candidato_kg]:
  IsHidden=True; SummarizeBy=None.
- As quatro medidas originais foram preservadas e reconciliadas.

O estoque integrado é não aditivo entre dias da semana.
A ocultação constitui proteção preventiva de uso, não
controle de segurança.

A entrega permanece parcial e provisória, sem autorização
para estimativas automáticas de compras, encerramento da
Issue #31 ou declaração de homologação pela CESIC.
