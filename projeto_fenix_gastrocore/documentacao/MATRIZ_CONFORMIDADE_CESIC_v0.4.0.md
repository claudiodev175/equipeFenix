# MATRIZ DE CONFORMIDADE CESIC
**Projeto:** Fenix GastroCore
**Camada:** Silver
**Versão:** 0.4.0
**Status:** Documento técnico de trabalho — pendente de validação da CESIC

## 1. Objetivo

Consolidar os resultados das verificações realizadas sobre os dados da camada Silver, relacionando os critérios técnicos e de negócio às evidências disponíveis.

Esta matriz não representa homologação das regras de negócio. Os itens que dependem de interpretação ou confirmação da CESIC permanecem identificados como pendentes.

## 2. Matriz de conformidade

| ID | Critério | Resultado | Evidência / Observação |
|---|---|---|---|
| C01 | Preservação dos dados Bronze | Conforme | Os cinco arquivos foram comparados com seus correspondentes Silver. |
| C02 | Higienização e padronização | Conforme tecnicamente | Pipeline aplica padronização de cabeçalhos, textos e tratamento de marcadores de ausência. |
| C03 | Conversão e validação de datas | Conforme | Campos de data avaliados apresentaram valores válidos. |
| C04 | Padronização de unidades | Parcial | Existem unidades que dependem de equivalência e interpretação da CESIC. |
| C05 | Fator de correção (FC ≥ 1) | Conforme nos campos testados | Verificações realizadas nos campos de fator de correção real e teórico. |
| C06 | Peso bruto ≥ peso limpo | Conforme | Relação verificada nos registros de processamento de proteínas. |
| C07 | Integridade referencial | Parcial | Relações avaliadas não apresentaram chaves órfãs; cobertura das relações ainda não é integral. |
| C08 | Interpretação de temperatura igual a zero | Pendente | Os 13 registros com temperatura zero precisam de interpretação operacional. |
| C09 | Controle de lotes vencidos | Não verificável | Os arquivos analisados não apresentam informações suficientes de lote e validade. |
| C10 | Regra DA-1 | Parcial | Necessita confirmação da definição e dos critérios oficiais. |
| C11 | Preservação dos campos originais | Conforme | Comparação de 69 campos originais, sem divergências de valores nos cinco datasets. |
| C12 | Consistência aritmética do CMV | Conforme nos testes realizados | Fórmulas e relações aritméticas implementadas foram verificadas. |
| C13 | Consistência aritmética de compras | Conforme nos testes realizados | Quantidade solicitada = entregue + pendente; valor total compatível com quantidade e valor unitário, conforme tolerância aplicada. |
| C14 | Comparação entre perda e limite de perda | Conforme tecnicamente | Indicador descritivo de comparação foi produzido, sem caracterizar automaticamente não conformidade. |
| C15 | Unicidade das chaves internas | Parcial | A pipeline declara chaves para CMV, desperdício e filiais, mas não implementa validação de unicidade para compras e processamento de proteínas. |

## 3. Evidências quantitativas

### 3.1 Integridade dos arquivos

| Dataset | Bronze | Silver | Campos originais divergentes |
|---|---:|---:|---:|
| CMV | 20 | 20 | 0 |
| Desperdício | 30 | 30 | 0 |
| Filiais | 5 | 5 | 0 |
| Processamento de proteínas | 18 | 18 | 0 |
| Requisições de compras | 18 | 18 | 0 |
| **Total** | **91** | **91** | **0** |

Foram preservados os registros e valores originais comparados. A camada Silver acrescentou cinco campos derivados: três relacionados à temperatura e dois relacionados à perda no processamento de proteínas.

### 3.2 Temperatura — desperdício

Foram identificados 30 registros:

| Classificação técnica atual | Quantidade |
|---|---:|
| ZERO_PENDENTE_INTERPRETACAO | 13 |
| ABAIXO_60C_REVISAR | 2 |
| SEM_ALERTA_NA_REGRA_APLICADA | 13 |
| NAO_APLICAVEL | 2 |
| **Total** | **30** |

Os 13 registros com temperatura zero correspondem a registros de Resto Ingesta. A interpretação operacional do valor zero ainda depende de confirmação.

Foram identificados dois registros de Sobra Limpa abaixo de 60°C:
- ID 4: 58,4°C.
- ID 17: 56,9°C.

Esses resultados representam alertas para revisão, não uma conclusão automática sobre a causa ou a responsabilidade pelo ocorrido.

### 3.3 Processamento de proteínas

A comparação entre perda percentual e limite de perda apresentou:

| Resultado da comparação | Quantidade |
|---|---:|
| Acima do limite | 8 |
| Abaixo do limite | 8 |
| No limite | 2 |
| **Total** | **18** |

A classificação é descritiva. A interpretação de conformidade depende da regra oficial aplicável ao produto e ao processo.

## 4. Limitações técnicas identificadas

A inspeção do código publicado da pipeline V2 identificou pontos que precisam de complementação:

1. Não há validação explícita automatizada para a soma de peso pós-descongelamento, aparas e rejeitos em relação ao peso limpo.
2. Não há validação explícita automatizada para perda total = peso bruto − peso limpo.
3. Não há validação explícita automatizada para percentual de perda = perda total / peso bruto × 100.
4. Compras e processamento de proteínas ainda não possuem validação de unicidade de chaves na configuração atual.
5. Algumas comparações numéricas utilizam igualdade direta, podendo ser aprimoradas com tolerâncias numéricas.
6. A integridade referencial ainda precisa contemplar todas as relações e domínios relevantes.

**Observação:** as verificações descritas como realizadas em análises anteriores não devem ser confundidas com testes automatizados presentes no código publicado. A implementação deverá ser comprovada por código e relatório de execução.

## 5. Encaminhamento

A matriz deverá ser submetida à CESIC para validação das regras de negócio pendentes.

Após as respostas, recomenda-se:
- atualizar os critérios e seus respectivos status;
- revisar o dicionário de dados;
- implementar os testes aprovados na próxima versão da pipeline;
- executar novamente a validação da camada Silver;
- atualizar os relatórios de qualidade e o dossiê técnico.

**Status geral:** tecnicamente avaliado, com pendências de negócio e de automação. Não homologado pela CESIC.


## 6. Atualização incremental da conformidade - 29/12/2026

Escopo: Silver v2, views analíticas e validação local no Power BI.
Referência: revisão documental do PR #45, commit-base e5014bf.

Os critérios C01 a C15 e as evidências dos 91 registros da base
original foram preservados como histórico. Esta seção não
representa revalidação integral daqueles critérios.

### 6.1 Atualização dos critérios aplicáveis

| Critério | Situação técnica atual | Evidência e limitação |
|---|---|---|
| C04 | Parcial | KG, UN e GL reconciliados separadamente. Integração provisória limitada a arroz e feijão em KG. Equivalências formais pendentes. |
| C07 | Parcial | Filtros por cinco filiais, doze insumos e sete dias da semana reconciliados no Power BI. Não comprova cobertura integral de todas as relações Silver. |
| C09 | Parcial; tecnicamente verificável na v2 | 130 lotes classificados, nove vencidos pela data e nenhum vencido com saldo utilizável. Convenção de validade e homologação formal pendentes. |
| C10 | Parcial | Confirmação dos critérios oficiais pela CESIC permanece pendente. |

Demais critérios não foram reclassificados nesta atualização.

### 6.2 Views e documentação

| View | Colunas | Registros observados |
|---|---:|---:|
| vw_curva_abc | 9 | 12 |
| vw_curva_abc_divergencias | 8 | 3 |
| vw_depara_insumos | 4 | 12 |
| vw_estoque_utilizavel | 25 | 130 |
| vw_previsao_estoque_integrada | 14 | 420 |
| vw_previsao_sazonal | 8 | 420 |

O dicionário preserva os 74 campos originais e acrescenta 68
campos das seis views, totalizando 142 registros documentais.
Os tipos e perfis dos novos campos foram obtidos diretamente
do PostgreSQL. A validação formal do dicionário pelo time e pela
CESIC não foi presumida.

### 6.3 Auditorias e Power BI

| Apontamento | Situação local | Evidência |
|---|---|---|
| A06 | Correção documental realizada | Versionamento da Curva ABC esclarecido. |
| A09 | Correção documental realizada | Integração provisória e resolução interna da P06 distinguidas da homologação externa. |
| A12 | Validação técnica local aprovada | Saldo integrado de 2.036,00 KG, evitando soma bruta de 14.252,00 KG. |
| Power BI | Reconciliado localmente | 20 comparações por filial aprovadas; insumos e dias da semana reconciliados. |
| Agregação | Proteção preventiva confirmada | Duas colunas brutas ocultas e sem agregação padrão. As quatro medidas foram preservadas. |

### 6.4 Limitações e encaminhamento

A integração cobre somente dez pares válidos de filial/insumo,
correspondentes a 70 das 420 linhas integradas.

O saldo de referência não é aditivo entre dias da semana.
Valores ausentes não representam estoque físico zero.

As correções são locais e não autorizam estimativas automáticas
de compras, encerramento das issues ou homologação pela CESIC.
Não houve alteração de Bronze/Silver nesta atualização documental.

**Status atualizado:** validação técnica local concluída no escopo
descrito, com homologação formal e publicação das novas correções
documentais pendentes.

## Complemento técnico de 02/01/2027 — Gold v2 e S3-07

| Escopo | Referência em analytics/squads/da-1/base_v2 | Situação |
|---|---|---|
| Duas dimensões, três fatos e três views | docs/GOLD_V2.md e evidencias/ | Instalação histórica local documentada |
| Sincronização Silver → Gold | manutencao_gold_v2/ e evidencias/SIMULACAO_GOLD_V2.md | Laboratório e simulação com reversão. Sem aplicação definitiva |
| S3-07, Issue #30 | docs/S3_07_ANOMALIAS_ZSCORE_V2.md | View local validada anteriormente. Integração Power BI aprovada localmente. Regressão consolidada não reexecutada como arquivo independente |

A homologação da CESIC continua pendente. Os novos campos do dicionário registram tipos do PostgreSQL e descrições propostas. Perfis quantitativos e aprovação da equipe ficam em branco.

Evidências de suporte para revisão interna

- [Dimensões, fatos, views e registros de instalação](../analytics/squads/da-1/base_v2/docs/GOLD_V2.md).
- [Laboratório aprovado](../analytics/squads/da-1/base_v2/manutencao_gold_v2/resultado_testes.txt) e [simulação aprovada](../analytics/squads/da-1/base_v2/evidencias/SIMULACAO_GOLD_V2.md) em 02/01/2027. No banco vigente, 12.785 registros reconciliados, zero diferenças, ROLLBACK e cinco hashes SHA-256 preservados. Sem execução em modo aplicar. Acionamento manual.
- [S3-07 e evidências de integração](../analytics/squads/da-1/base_v2/docs/S3_07_ANOMALIAS_ZSCORE_V2.md). As contagens pertencem ao snapshot de 01/01/2027. O aceite local não encerra formalmente a Issue #30 nem substitui a homologação CESIC.
