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
| C07 | Integridade referencial | Não conforme (depende da P04) | O Data Quality Gate (`data_quality_gate.py`, executado em 13/12/2026 sobre a Silver exportada do PostgreSQL) aponta 36 ocorrências CHAVE_ORFA (ERROR): códigos IND/HOSP/ESC de `processamento_proteinas` e `requisicoes_compras` não existem em `filiais_pe` (FIL-*). A correspondência depende da tabela oficial (P04); nenhum código foi unificado. A redação anterior desta linha afirmava ausência de chaves órfãs e foi corrigida. |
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
