# Relatório de Data Quality - GastroCore (Sprint 1)

- Data de referência: **2026-11-29**
- Tabelas analisadas: **5** (consumo_cmv [20 linhas], desperdicio_rdc216 [30 linhas], filiais_pe [5 linhas], processamento_proteinas [18 linhas], requisicoes_compras [18 linhas])
- Ocorrências: **94** (ERROR 36 | WARNING 49 | INFO 9 | CONFIG 0)

## 1. Regras obrigatórias do Sprint 1

| Regra | Descrição | Status | Ocorrências |
|---|---|---|---|
| `PB>=PL` | Peso bruto >= peso pós-descongelamento >= peso limpo | **PASSOU** | 0 |
| `FC>=1` | Fator de correção >= 1 | **PASSOU** | 0 |
| `VENCIDO` | Insumo/lote com validade anterior a hoje | **N/A** | 0 |
| `RUPTURA` | Ruptura de estoque (current_stock <= min_stock ou proxy) | **ALERTA** | 4 |
| `CHAVE_ORFA` | Chave estrangeira sem registro pai | **FALHOU** | 36 |

> **VENCIDO**: nenhum CSV tem coluna de validade/vencimento/lote. A regra só pode ser testada nas tabelas de lote/insumo do schema.sql (sem CSV neste conjunto).

> **RUPTURA**: os CSVs não têm min_stock; aplicado PROXY em requisicoes_compras (saldo_estoque <= 0 ou requisição/transferência com qtd_pendente > 0). A regra current_stock <= min_stock exata depende da tabela de insumos do schema.sql.

- Chaves estrangeiras verificadas: 4 | puladas por falta de CSV: 0

## 2. Demais regras de qualidade

| Regra | Descrição | Status | Ocorrências |
|---|---|---|---|
| `ESTRUTURA` | Colunas esperadas presentes / arquivo não vazio | PASSOU | 0 |
| `SEM_PK` | Tabela sem coluna identificadora (PK) | ALERTA | 2 |
| `NULO_OBRIGATORIO` | Valor nulo em coluna obrigatória | PASSOU | 0 |
| `DUPLICADO` | Chave primária ou chave natural duplicada | PASSOU | 0 |
| `TIPO_INVALIDO` | Valor não numérico/data onde se espera número/data | PASSOU | 0 |
| `FORA_FAIXA` | Valor fora da faixa plausível (negativo, zero indevido, % > 100...) | PASSOU | 0 |
| `DATA_FUTURA` | Data posterior a hoje | PASSOU | 0 |
| `DOMINIO_INVALIDO` | Valor fora do domínio de categorias esperado | PASSOU | 0 |
| `PADRONIZACAO` | Grafias diferentes para o mesmo valor (turno, unidade de medida) | ALERTA | 17 |
| `FORMATO_INVALIDO` | Formato de código/identificador fora do padrão | PASSOU | 0 |
| `CALCULO_INCONSISTENTE` | Coluna derivada diverge do valor recalculado | PASSOU | 0 |
| `BALANCO_MASSA` | Balanço de massa (bruto, perdas, limpo) não fecha | PASSOU | 0 |
| `STATUS_INCONSISTENTE` | Status/flag diverge das colunas numéricas que o geram | PASSOU | 0 |
| `ABC_INCONSISTENTE` | Classe ABC sobreposta (faixas de CMV orçado não monotônicas) | PASSOU | 0 |
| `DENORMALIZACAO_DIVERGENTE` | Nome denormalizado difere da tabela de origem | PASSOU | 0 |
| `SENTINELA_ZERO` | Zero usado como 'não medido' / custo não valorado | ALERTA | 26 |
| `PAX_INVALIDO` | PAX nulo, <= 0 ou não inteiro | PASSOU | 0 |
| `PAX_INCONSISTENTE` | PAX diferente entre linhas do mesmo (data, filial, turno) | PASSOU | 0 |
| `PAX_ACIMA_CAPACIDADE` | PAX do dia acima da capacidade da filial | PASSOU | 0 |
| `PAX_DUPLA_CONTAGEM` | PAX repetido por linha: somar a coluna superconta | INFO | 1 |
| `COBERTURA_PAX` | Consumo (data, filial) sem PAX correspondente em desperdício | PASSOU | 0 |
| `JANELA_TEMPORAL` | Período coberto por tabela e sobreposição entre tabelas | INFO | 1 |
| `DESVIO_CMV_ALTO` | Desvio de CMV acima do limite de alerta | INFO | 7 |

## 3. Ocorrências por tabela

| Tabela | ERROR | WARNING | INFO |
|---|---|---|---|
| consumo_cmv | 0 | 4 | 7 |
| desperdicio_rdc216 | 0 | 36 | 1 |
| processamento_proteinas | 18 | 1 | 0 |
| requisicoes_compras | 18 | 8 | 0 |
| todas | 0 | 0 | 1 |

## 4. Detalhe (até 4 exemplos por regra e tabela)

### `CHAVE_ORFA` (ERROR) - 36 ocorrência(s)
- **processamento_proteinas** (18):
  - linha 2: processamento_proteinas.unidade_codigo='IND-01' não existe em filiais_pe.codigo_unidade
  - linha 3: processamento_proteinas.unidade_codigo='IND-01' não existe em filiais_pe.codigo_unidade
  - linha 4: processamento_proteinas.unidade_codigo='HOSP-02' não existe em filiais_pe.codigo_unidade
  - linha 5: processamento_proteinas.unidade_codigo='ESC-03' não existe em filiais_pe.codigo_unidade
- **requisicoes_compras** (18):
  - linha 2: requisicoes_compras.unidade_codigo='IND-01' não existe em filiais_pe.codigo_unidade
  - linha 3: requisicoes_compras.unidade_codigo='IND-01' não existe em filiais_pe.codigo_unidade
  - linha 4: requisicoes_compras.unidade_codigo='IND-01' não existe em filiais_pe.codigo_unidade
  - linha 5: requisicoes_compras.unidade_codigo='HOSP-02' não existe em filiais_pe.codigo_unidade

### `PADRONIZACAO` (WARNING) - 17 ocorrência(s)
- **consumo_cmv** (4):
  - linha 8: 'Cozinha Satelite Complexo Suape' difere de filiais_pe.nome_unidade 'Cozinha Satélite Complexo Suape' só por acento (join por nome falha)
  - linha 9: 'Cozinha Satelite Complexo Suape' difere de filiais_pe.nome_unidade 'Cozinha Satélite Complexo Suape' só por acento (join por nome falha)
  - linha 16: 'Cozinha Satelite Complexo Suape' difere de filiais_pe.nome_unidade 'Cozinha Satélite Complexo Suape' só por acento (join por nome falha)
  - linha 20: 'Cozinha Satelite Complexo Suape' difere de filiais_pe.nome_unidade 'Cozinha Satélite Complexo Suape' só por acento (join por nome falha)
- **desperdicio_rdc216** (10):
  - linha 5: 'Cozinha Satelite Complexo Suape' difere de filiais_pe.nome_unidade 'Cozinha Satélite Complexo Suape' só por acento (join por nome falha)
  - linha 6: 'Cozinha Satelite Complexo Suape' difere de filiais_pe.nome_unidade 'Cozinha Satélite Complexo Suape' só por acento (join por nome falha)
  - linha 13: 'Cozinha Satelite Complexo Suape' difere de filiais_pe.nome_unidade 'Cozinha Satélite Complexo Suape' só por acento (join por nome falha)
  - linha 14: 'Cozinha Satelite Complexo Suape' difere de filiais_pe.nome_unidade 'Cozinha Satélite Complexo Suape' só por acento (join por nome falha)
- **requisicoes_compras** (3):
  - linha 7: 'UNI' coexiste com outras grafias de 'unidade' ['UND', 'UNI']; padronizar para 'UN'
  - linha 15: 'UND' coexiste com outras grafias de 'unidade' ['UND', 'UNI']; padronizar para 'UN'
  - linha 19: 'UNI' coexiste com outras grafias de 'unidade' ['UND', 'UNI']; padronizar para 'UN'

### `RUPTURA` (WARNING) - 4 ocorrência(s)
- **requisicoes_compras** (4):
  - linha 5: PROXY: requisicao_estoque de 'Arroz Parboilizado 1kg' entregue parcialmente (pendente=10.0 KG)
  - linha 7: PROXY: transferencia_unidade de 'Extrato de Tomate 1kg' entregue parcialmente (pendente=5.0 UNI)
  - linha 15: PROXY: requisicao_estoque de 'Caldo de Galinha 1kg' entregue parcialmente (pendente=1.0 UND)
  - linha 17: PROXY: transferencia_unidade de 'Azeite Composto' entregue parcialmente (pendente=2.0 GL)

### `SEM_PK` (WARNING) - 2 ocorrência(s)
- **processamento_proteinas** (1):
  - tabela: tabela sem coluna identificadora; use a chave natural ['data_processamento', 'unidade_codigo', 'turno', 'nome_proteina'] para deduplicar/juntar
- **requisicoes_compras** (1):
  - tabela: tabela sem coluna identificadora; use a chave natural ['tipo_movimento', 'data_solicitacao', 'unidade_codigo', 'turno', 'nome_item'] para deduplicar/juntar

### `SENTINELA_ZERO` (WARNING) - 26 ocorrência(s)
- **desperdicio_rdc216** (26):
  - linha 3: temp=0.0 usada como 'não aferido' (deveria ser NULL; distorce médias e mínimos de temperatura)
  - linha 3: custo=0 com peso_kg=52.1 (Resto Ingesta (Descarte Prato)): desperdício não valorado subestima o custo por PAX
  - linha 6: temp=0.0 usada como 'não aferido' (deveria ser NULL; distorce médias e mínimos de temperatura)
  - linha 6: custo=0 com peso_kg=48.6 (Resto Ingesta (Descarte Prato)): desperdício não valorado subestima o custo por PAX

### `DESVIO_CMV_ALTO` (INFO) - 7 ocorrência(s)
- **consumo_cmv** (7):
  - linha 2: Acem Bovina em Cubos (filial 1): desvio 11.32% > 10.0%
  - linha 6: Batata Inglesa Lisa (filial 1): desvio 18.09% > 10.0%
  - linha 7: Tomate Longa Vida (filial 1): desvio 12.94% > 10.0%
  - linha 8: Acem Bovina em Cubos (filial 2): desvio 11.9% > 10.0%

### `JANELA_TEMPORAL` (INFO) - 1 ocorrência(s)
- **todas** (1):
  - tabela: períodos: consumo_cmv: 2026-03-01 a 2026-03-04; desperdicio_rdc216: 2026-03-01 a 2026-03-04; processamento_proteinas: 2026-11-02 a 2026-11-14; requisicoes_compras: 2026-11-02 a 2026-11-13. SEM datas em comum entre: consumo_cmv x processamento_proteinas, consumo_cmv x requisicoes_compras, desperdicio_rdc216 x processamento_proteinas, desperdicio_rdc216 x requisicoes_compras (join por data retorna vazio).

### `PAX_DUPLA_CONTAGEM` (INFO) - 1 ocorrência(s)
- **desperdicio_rdc216** (1):
  - tabela: 30 linhas para 16 turnos (data, filial, turno): somar a coluna dá 37900 PAX, mas o real é 18610 (+104%). Para custo/PAX use um registro por (data, filial, turno), nunca SUM direto.
