# Fenix GastroCore — Pipeline Silver V2

## 1. Objetivo

O Pipeline Silver V2 executa a limpeza conservadora, a padronização, a tipagem e os controles complementares de qualidade dos cinco arquivos CSV da camada Bronze do projeto Fenix GastroCore.

A versão V2 mantém a validação obrigatória de integridade SHA-256 e as regras de tratamento da V1. Acrescenta verificações de consistência aritmética e indicadores derivados de qualidade, sem corrigir ou apagar valores de origem.

O processamento preserva os arquivos Bronze e mantém os registros com conflitos de chave ou violações de regras para análise posterior. Somente linhas integralmente duplicadas são removidas automaticamente.

## 2. Estrutura do projeto

A execução deve ocorrer a partir da pasta `projeto_fenix_gastrocore`, considerando a seguinte estrutura:

```text
projeto_fenix_gastrocore/
│
├── gastrocore_consumo_cmv.csv
├── gastrocore_desperdicio_rdc216.csv
├── gastrocore_filiais_pe.csv
├── gastrocore_processamento_proteinas.csv
├── gastrocore_requisicoes_compras.csv
│
├── pipeline/
│   ├── silver_pipeline.py
│   ├── README_execucao_silver_v2.md
│   └── requirements_silver.txt
│
└── data/
    ├── silver/
    └── quality_reports/
        └── manifesto_integridade_bronze.csv
```

Os cinco arquivos CSV Bronze devem permanecer na raiz do projeto. O manifesto de integridade deve estar em `data/quality_reports/`.

## 3. Pré-requisitos

- Python 3.10 ou superior.
- Pip (gerenciador de pacotes Python).
- Os cinco arquivos CSV da camada Bronze.
- O manifesto `manifesto_integridade_bronze.csv`.

### Instalação das dependências

No PowerShell, a partir da raiz do projeto:

```powershell
python -m pip install -r .\pipeline\requirements_silver.txt
```

O arquivo de dependências especifica:

```text
pandas>=2.0,<4.0
```

## 4. Execução do pipeline

A partir da pasta `projeto_fenix_gastrocore`, execute no PowerShell:

```powershell
python .\pipeline\silver_pipeline.py `
    --input-dir "." `
    --output-dir ".\data\silver"
```

O pipeline utiliza os seguintes caminhos:

| Parâmetro | Caminho |
|---|---|
| `--input-dir` | Raiz do projeto, onde estão os cinco CSVs Bronze |
| `--output-dir` | `data/silver` |
| `--manifest` | `data/quality_reports/manifesto_integridade_bronze.csv` |

O parâmetro `--manifest` é opcional quando o manifesto está no caminho padrão. Para indicar outro local, utilize:

```powershell
python .\pipeline\silver_pipeline.py `
    --input-dir "." `
    --output-dir ".\data\silver" `
    --manifest ".\data\quality_reports\manifesto_integridade_bronze.csv"
```

**Validação obrigatória:** antes de qualquer transformação, o pipeline verifica o manifesto, os cinco arquivos Bronze e seus hashes SHA-256. Se houver ausência, inconsistência ou divergência de integridade, o processamento é interrompido com código de saída 2.

## 5. Controles de qualidade adicionados na V2

### 5.1. Consumo CMV

São executadas verificações de consistência aritmética:

- Quantidade prevista × custo unitário = CMV orçado (tolerância de R$ 0,01).
- Quantidade real × custo unitário = CMV realizado (tolerância de R$ 0,01).
- CMV realizado − CMV orçado = desvio em reais (tolerância de R$ 0,01).
- Desvio em reais ÷ CMV orçado × 100 = desvio percentual (tolerância de 0,01 ponto percentual).

Essas verificações são exploratórias e não substituem a validação formal das regras de negócio pela CESIC.

### 5.2. Desperdício RDC 216

São adicionados indicadores derivados:

- `indicador_temperatura_zero`;
- `indicador_temperatura_abaixo_60`;
- `status_validacao_temperatura`.

A temperatura igual a zero permanece preservada e recebe o status `ZERO_PENDENTE_INTERPRETACAO`.

O indicador de temperatura abaixo de 60 °C é aplicado somente aos registros classificados como `Sobra Limpa (Nao Distribuida)`. O limite não é aplicado indiscriminadamente a todos os tipos de descarte.

A interpretação das temperaturas iguais a 0,0 °C, inclusive sua relação com a existência de viagem, permanece pendente de confirmação pela CESIC, pois o conjunto de dados não possui campo específico para identificar viagem.

### 5.3. Processamento de proteínas

O pipeline executa verificações relacionadas a:

- Peso bruto maior ou igual ao peso limpo (PB ≥ PL).
- Fator de correção real e teórico maior ou igual a 1, quando os campos estão disponíveis.
- Comparação de `perda_pct` com `limite_perda_pct`.

São adicionados os campos:

- `comparacao_limite_perda`, com os valores `ACIMA_DO_LIMITE`, `ABAIXO_DO_LIMITE` ou `NO_LIMITE`;
- `diferenca_limite_perda_pp`.

O campo original `status_perda` é preservado e não é alterado automaticamente.

### 5.4. Requisições de compras

São realizadas verificações de consistência:

- Quantidade solicitada = quantidade entregue + quantidade pendente.
- Quantidade solicitada × valor unitário estimado = valor total estimado (tolerância de R$ 0,01).

As ocorrências são registradas para revisão, sem correção automática dos valores.

## 6. Regras preservadas da V1

- Validação SHA-256 obrigatória antes de qualquer transformação.
- Padronização conservadora dos cabeçalhos.
- Remoção de espaços periféricos e repetidos nos textos, preservando acentos e rótulos.
- Tipagem explícita de datas e números.
- Remoção somente de linhas integralmente duplicadas.
- Identificação e reporte de conflitos de chave.
- Identificação de valores ausentes e erros de conversão.
- Ausência de imputação automática.
- Ausência de correção automática de valores suspeitos.
- Preservação integral dos arquivos originais da camada Bronze.

## 7. Saídas geradas

### Arquivos Silver

Os cinco arquivos tratados são gerados em:

`data/silver/`

Os nomes seguem o padrão:

- `gastrocore_consumo_cmv_silver.csv`
- `gastrocore_desperdicio_rdc216_silver.csv`
- `gastrocore_filiais_pe_silver.csv`
- `gastrocore_processamento_proteinas_silver.csv`
- `gastrocore_requisicoes_compras_silver.csv`

### Relatórios de qualidade

Os relatórios são gerados em:

`data/quality_reports/`

Arquivos:

- `relatorio_quality_silver.md`
- `relatorio_quality_silver.json`

O relatório Markdown apresenta os resultados de forma legível. O relatório JSON disponibiliza os resultados estruturados para consultas e integrações posteriores.

## 8. Política de tratamento e interpretação

O pipeline adota uma abordagem conservadora de qualidade de dados.

As verificações identificam inconsistências, ausências e situações que exigem revisão. Uma ocorrência sinalizada não representa, automaticamente, um erro operacional confirmado.

Os campos originais são preservados, e os indicadores derivados servem para apoiar a análise e a validação das informações.

Nenhuma regra de negócio pendente de aprovação da CESIC deve ser tratada como regra definitiva apenas por ter sido identificada pelo pipeline.

## 9. Limitações e pendências

A interpretação dos resultados deve considerar as limitações identificadas na Sprint 1:

- Significado das temperaturas iguais a 0,0 °C ainda depende de validação.
- Regra de temperatura relacionada a viagem depende de informação não disponível nos arquivos atuais.
- Equivalência entre as unidades UNI, UND e GL depende de confirmação.
- Códigos de unidades operacionais e registros órfãos dependem de validação cadastral.
- Fórmulas oficiais de processamento de proteínas dependem de confirmação da CESIC.
- Informações de lote e validade dependem de fonte complementar.
- A regra DA-1 permanece pendente de definição.

Os controles implementados devem ser interpretados dentro do escopo dos cinco arquivos disponíveis, sem extrapolar conclusões para toda a operação GastroCore.

## 10. Considerações finais

O Pipeline Silver V2 consolida uma etapa de tratamento e validação de dados com rastreabilidade, preservação da origem e controles complementares de qualidade.

A validação SHA-256 assegura a conferência da integridade dos arquivos Bronze antes do processamento. A camada Silver disponibiliza os dados tratados e os indicadores necessários para apoiar as análises posteriores.

A evolução para novas regras, integrações e camadas analíticas deverá considerar as validações de negócio ainda pendentes.