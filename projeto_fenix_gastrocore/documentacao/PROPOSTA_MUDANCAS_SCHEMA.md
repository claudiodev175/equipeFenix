# Mudanças propostas para o schema (sem número de versão)

**Projeto:** Fênix GastroCore · **Autor:** DA-1 (Well) · **Data:** 13/12/2026
**Status:** PROPOSTA para a equipe e a CESIC. Não é o "schema v0.4.0": o conteúdo dessa versão ainda não foi definido (ver `REGISTRO_ENTREGA_SPRINT_2_DA1.md`, linhas 109 e 126). Nenhuma alteração foi aplicada ao `schema.sql` (v0.3.0) nem ao banco.

## 1. Pergunta para a equipe e a CESIC
O que define o "schema v0.4.0"? É uma evolução do `schema.sql` (13 tabelas do ERP) ou o modelo das tabelas Silver/Gold do pipeline? A resposta decide onde as mudanças abaixo entram.

## 2. Mudanças propostas, com evidência

| # | Mudança | Evidência | Tipo | Decisor |
|---|---|---|---|---|
| M1 | Colunas monetárias da Silver de `double precision` para `numeric(14,2)` (ex.: `cmv_orcado_reais`, `cmv_realizado_reais`, `desvio_cmv_reais`, `custo_estimado_reais`, `valor_unit_estimado`, `valor_total_estimado`) | Validação do dicionário (PR #22): o tipo "decimal" do dicionário virou `double precision` no banco. Ponto flutuante binário gera erro de arredondamento em somas de dinheiro | Técnica | Equipe |
| M2 | Chave única em `requisicoes_compras` e `processamento_proteinas` na Silver | Matriz, critério C15, e Gate `SEM_PK` = 2 alertas | Técnica (a coluna-chave depende do negócio) | Equipe + CESIC |
| M3 | Tabela oficial de correspondência FIL-* ↔ IND/HOSP/ESC, seguida de FK | Gate: 36 CHAVE_ORFA (IND-01 = 18, HOSP-02 = 10, ESC-03 = 8) em proteínas e compras; matriz C07 | Negócio | CESIC (P04) |
| M4 | Colunas de lote e validade nas tabelas de insumos/estoque | Matriz C09 "não verificável"; Gate VENCIDO = N/A (sem coluna de validade) | Negócio | CESIC |
| M5 | Equivalência de unidades de medida (KG, UNI, UND, GL) antes de qualquer soma | Matriz C04 "parcial"; regra 5 do projeto | Negócio | CESIC (P03) |
| M6 | Interpretação do zero em temperatura (ausente × medido) | Matriz C08: 13 registros de Resto Ingesta | Negócio | CESIC |

## 3. Fora do escopo desta proposta
- Não converter zero em nulo, não imputar valores e não unificar códigos sem a P04 (regras 2 e 3 do projeto).
- Não altera a Bronze.
- A Gold de proteínas e compras depende de M3 e M5.

## 4. Próximo passo sugerido
Depois das respostas: escrever a migração versionada (`ALTER TABLE ...`), testar no PostgreSQL descartável, rodar a suíte do star schema (PR #21) e o Gate, e só então propor o PR do schema.
