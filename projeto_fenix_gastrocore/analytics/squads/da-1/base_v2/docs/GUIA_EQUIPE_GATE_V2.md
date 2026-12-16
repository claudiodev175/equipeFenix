# Quality Gate v2: por que ele REPROVA e o que fazer

**Para:** Equipe Fênix (Gustavo, Cláudio, Guilherme e Wilson) · **De:** Well (DA-1) · **Data:** 16/12/2026
**Status:** orientação da DA-1. A revisão do Gate é do Guilherme (#8); as decisões sobre a Gold são de quem é dono das issues #10–#16.

---

## 1. Resumo em 30 segundos

- Quando você roda o `07_gate_v2.sql` na base v2, ele termina com **erro e código de saída 3**. A mensagem é:
  `GATE V2 REPROVADO: 36 ocorrencias de severidade ERRO (ver silver_v2.quality_issues)`
- **Isso é o esperado.** A CESIC colocou sujeira de propósito na base v2 e disse que construir a camada de qualidade faz parte do trabalho da turma. O Gate existe para achar essa sujeira, e achou.
- O resultado **fica gravado** mesmo com a reprovação: o script grava (`COMMIT`) antes de dar o veredito. Tudo está em `silver_v2.quality_issues`.
- **Não corrija nada na Bronze nem na Silver.** O tratamento acontece na camada de análise (Gold ou views do Power BI).

## 2. Resultado esperado (referência)

Ensaio refeito do zero em 16/12 (PostgreSQL 16 novo, CSVs copiados de novo dos originais, scripts 01 → 08 na ordem, sem ajuste manual) e igual ao banco de teste do Well:

| Severidade | O que significa | Ocorrências | Linhas distintas |
|---|---|---:|---:|
| **ERRO** | Dado fisicamente impossível. Bloqueia a Gold. | **36** | **28** |
| **ALERTA** | Inconsistência que precisa de revisão. | **49** | 42 |
| **INFO** | Registro para conhecimento; não é defeito. | **12** | 9 |
| **TOTAL** | | **97** | |

- **Impressão digital do Gate:** `e5d887a641433c81e4689098c53d0c5f`
- **Código de saída do psql:** `3` (reprovado por haver ERRO). Sem ERRO, o script mostraria `GATE V2 APROVADO`.
- **Ocorrência ≠ linha.** Uma linha pode quebrar mais de uma regra. Os 36 ERRO caem em **28 linhas**, porque 4 lotes de proteína (PROT-2607-053, PROT-2608-170, PROT-2610-330 e PROT-2611-478) têm 3 erros cada: perda negativa, PB < PL e FC < 1. Para calcular percentuais, use as linhas, não as ocorrências.

> ⚠️ **Coincidência, não comparação.** O Gate v1 (91 registros) deu 36 ERRO e 49 ALERTA (94 no total). O Gate v2 deu de novo 36 e 49, **por acaso**. As regras são outras e os registros são outros (a base v2 não contém nenhum dos 91 registros da v1). Não diga que "os erros da v1 continuam" nem compare v1 × v2 por esses totais.

## 3. As regras e o que cada uma encontrou

O Gate verifica **20 regras (G01–G20)**. Na base v2, **13 encontraram ocorrências**, que aparecem em **21 linhas** no resultado do `08_conferir_gate_v2.sql`, porque algumas regras têm sub-regras. As outras **7 deram zero**: G01 (filial inexistente), G02 (código ERP diverge), G03 (nome da filial), G09 (status da perda), G10 (aritmética de compras), G14 (semáforos) e G19 (datas fora da janela de 18/06 a 14/12/2026).

### 3.1 ERRO (36 ocorrências em 28 linhas)

| Regra | Ocorr. | O que encontrou |
|---|---:|---|
| G04 Valor negativo | 18 | `qtd_real_kg` (2), `peso_kg` do desperdício (3), `apara_kg` (2), `perda_total_kg` (4), `qtd_pendente` (3), `saldo_lote` (2), `tempo_rota_min` (1), `custo_total_realizado_reais` (1) |
| G05 Temperatura impossível (fora de −30 a 100 °C) | 6 | termometria: 685, −45, 999 e 720 °C; desperdício: 645 e 712 °C |
| G07 FC menor que 1 | 8 | 4 no consumo (0,85 a 0,94) e 4 na proteína (0,93). A regra oficial (SRS/P05) é FC ≥ 1,00 |
| G07 PB menor que PL | 4 | peso limpo maior que o bruto, nos mesmos 4 lotes de proteína acima |

ERRO por tabela (linhas distintas ÷ linhas da Silver v2):

| Tabela | Linhas com ERRO | Linhas na Silver | % |
|---|---:|---:|---:|
| cardapios_faturamento | 1 | 2.160 | 0,05 % |
| consumo_cmv | 6 | 8.640 | 0,07 % |
| desperdicio_rdc216 | 5 | 4.860 | 0,10 % |
| estoque_lotes | 2 | 130 | **1,54 %** |
| filiais_pe | 0 | 5 | 0,00 % |
| processamento_proteinas | 6 | 436 | **1,38 %** |
| requisicoes_compras | 3 | 436 | 0,69 % |
| termometria_rdc216 | 5 | 4.140 | 0,12 % |
| **Total** | **28** | **20.807** | **0,13 %** |

O total parece pequeno, mas em estoque e em proteínas o peso é dez vezes maior. Informe sempre o percentual **da tabela** que o indicador usa.

### 3.2 ALERTA (49 ocorrências)

| Regra | Ocorr. | O que significa |
|---|---:|---|
| G04B Custo unitário zero (consumo) | 3 | Custo 0 zera o CMV do item |
| G06 Campo obrigatório nulo | 14 | Valor ausente em temperatura, custo, PAX servido, fornecedor, lote, validade ou custo do cardápio. **Ausente não é zero** |
| G08 PL ≠ PDescong − apara − rejeito | 6 | Fórmula oficial da proteína (P05) não fecha |
| G12 PAX servido = 0 | 2 | Turno com cardápio e nenhuma refeição servida |
| G12 PAX servido > previsto | 1 | Serviu mais do que o previsto |
| G13 Faturamento real ≠ servido × preço | 3 | Conta do faturamento não fecha |
| G13 CMV % ≠ custo ÷ faturamento | 1 | Conta do CMV % não fecha |
| G15 Resto-ingesta g/PAX ≠ peso × 1000 ÷ PAX servido | 1 | Conta do indicador não fecha |
| G16 Conformidade incoerente | 2 | `conforme_rdc216` contradiz a temperatura e o limite |
| G17 Validade antes do recebimento (estoque) | 2 | Lote recebido já vencido ou data trocada |
| G17 Valor do lote ≠ saldo × custo | 2 | Conta do estoque não fecha |
| G17 Validade antes da solicitação (compras) | 1 | Datas incoerentes |
| G20 PAX do desperdício ≠ PAX do cardápio | 8 | O mesmo turno tem dois PAX diferentes em fontes diferentes |
| G20 PAX varia no mesmo turno | 3 | Mais de um PAX para a mesma data + filial + turno |

### 3.3 INFO (12 ocorrências)

| Regra | Ocorr. | O que significa |
|---|---:|---|
| G11 CMV orçado ≠ previsto × custo | 3 | Diferença acima da tolerância de 1 % (linhas com custo zero ou quantidade negativa) |
| G11 CMV realizado ≠ real × custo | 6 | Idem |
| G18 Azeite em UN | 3 | A CESIC confirmou que UN = frasco de 500 ml. Não somar com GL (galão de 5 L) sem converter |

## 4. Como consultar o resultado

Tudo fica na tabela `silver_v2.quality_issues`. Colunas: `tabela`, `id_registro`, `regra`, `severidade`, `coluna`, `valor`, `detalhe`, `executado_em`.

```sql
-- 1) Resumo por regra (é o que o 08_conferir_gate_v2.sql mostra)
SELECT regra, severidade, count(*) AS ocorrencias
FROM silver_v2.quality_issues
GROUP BY 1, 2 ORDER BY 2, 1;

-- 2) Lista completa dos ERRO (a lista para levar à CESIC)
SELECT tabela, id_registro, regra, coluna, valor, detalhe
FROM silver_v2.quality_issues
WHERE severidade = 'ERRO'
ORDER BY regra, tabela, id_registro;

-- 3) Linhas distintas por severidade (para numerador e denominador)
SELECT severidade, count(*) AS ocorrencias,
       count(DISTINCT (tabela, id_registro)) AS linhas
FROM silver_v2.quality_issues GROUP BY 1;
```

O que é o `id_registro` em cada tabela:

| Tabela | `id_registro` |
|---|---|
| consumo_cmv, desperdicio_rdc216, cardapios_faturamento, termometria_rdc216 | o id da linha (`id_consumo`, `id_registro`, `id_cardapio`, `id_afericao`), como texto |
| estoque_lotes | `id_lote` |
| requisicoes_compras | `lote` |
| processamento_proteinas | `lote`; se o lote for nulo, a data de processamento (2 linhas têm lote nulo; nenhuma tem ERRO) |
| regras G20 (PAX) | `data|id_filial|turno`, porque a regra olha o turno, não a linha |

## 5. O que fazer com cada severidade

| Severidade | O que fazer | O que **não** fazer |
|---|---|---|
| **ERRO** | Excluir as linhas na camada de análise (Gold ou view do Power BI) e registrar numerador e denominador da tabela usada. Levar a lista à CESIC como achado de qualidade | Corrigir o valor (trocar −3,7 por 3,7, 712 por 71,2 etc.), apagar da Bronze ou da Silver |
| **ALERTA** | Avaliar caso a caso, com o dono do indicador, se a linha entra no cálculo. Registrar a decisão | Excluir tudo em bloco sem olhar; imputar o valor ausente |
| **INFO** | Conhecer e documentar. Não exclui a linha | Somar unidades diferentes (UN e GL) sem conversão |

Exemplo de consulta que deixa de fora as linhas com ERRO, sem alterar nada (pode virar view na Gold, se os donos da Gold aprovarem):

```sql
SELECT d.*
FROM silver_v2.desperdicio_rdc216 d
WHERE NOT EXISTS (
  SELECT 1 FROM silver_v2.quality_issues q
  WHERE q.tabela = 'desperdicio_rdc216'
    AND q.severidade = 'ERRO'
    AND q.id_registro = d.id_registro::text
);
-- Resultado esperado: 4.855 linhas (4.860 − 5).
-- Em processamento_proteinas, compare com coalesce(p.lote, p.data_processamento::text): 430 linhas (436 − 6).
```

**Atenção:** excluir a linha inteira tira dela **todas** as colunas. Por exemplo, a linha de desperdício com temperatura de 712 °C também tem peso e custo, que saem dos totais de desperdício. Por isso o numerador e o denominador precisam aparecer junto do indicador ("calculado sobre 4.855 de 4.860 registros; 5 excluídos por ERRO do Gate").

Para os ALERTA, um caminho prático:

1. G06 (nulos): a linha sai só dos cálculos que precisam do campo vazio. Ausente é desconhecido, não zero.
2. G11 e G18 (INFO): não excluem nada.
3. G08, G13, G15, G17 (contas que não fecham): decidir se o indicador usa o campo informado ou o recalculado e registrar a escolha.
4. G20 (PAX): é a base do g/PAX. Decidir com o Gustavo qual fonte de PAX vale (cardápio ou desperdício) antes de calcular o indicador, e levar a divergência à CESIC.

## 6. Se os seus números forem diferentes de 36 / 49 / 12

Não ajuste nada para "bater". Procure a causa nesta ordem:

| Passo | Como conferir | Esperado |
|---|---|---|
| 1. Os CSVs são os originais? | `sha256sum gastrocore_*.csv` e comparar com a tabela abaixo | 8 de 8 iguais |
| 2. A Bronze tem tudo? | `03_conferir_bronze_v2.sql` | 8 de 8 OK (5, 8.644, 4.864, 438, 438, 2.162, 130, 4.143 = 20.824) |
| 3. A Bronze é igual ao CSV? | `bash 04_conferir_csv_x_bronze.sh <pasta_dos_csvs> [container]` | `RESULTADO: APROVADO` |
| 4. A Silver está certa? | `06_conferir_silver_v2.sql` | 20.807 linhas, 0 falhas de conversão e as 8 impressões abaixo |
| 5. O Gate rodou na Silver atual? | rodar `07`, depois `08` | 36 / 49 / 12 e impressão `e5d887a641433c81e4689098c53d0c5f` |

**Hashes SHA-256 dos CSVs originais** (Portal APONTI, 16/12):

| Arquivo | SHA-256 |
|---|---|
| gastrocore_cardapios_faturamento.csv | `cf0b787d5dc7ec1e0cd6126c239e91c63970b00ac06a7c0bea77565848ae70cf` |
| gastrocore_consumo_cmv.csv (no portal: `gastrocore_consumo_cmv1.csv`) | `235d14d800a199b1510fd979a81109abc626b6aed0bca2d1a4134a1e5310dbbf` |
| gastrocore_desperdicio_rdc216.csv | `e13ba89dab80fca19b0c823e6d4a5c50f49ad0def509cdd8ac78ae1011415528` |
| gastrocore_estoque_lotes.csv | `f7f363bb3178783da74dce109f21ae6a4b0bee9188a9a3d1dddc318d22f98f8a` |
| gastrocore_filiais_pe.csv | `d644eebf8fcc8d7aa8b95c4e65f56fa2681cdefe577e83955a5bf717aaac8e44` |
| gastrocore_processamento_proteinas.csv | `7907226f6f86132f40e9dbd5baaf63b86e8889e2cbdd005899032f83ac3a33f8` |
| gastrocore_requisicoes_compras.csv | `3db224c26576e785c2e438a76498c7a54fdb6a88a9c8afb1049063d88d4ddd92` |
| gastrocore_termometria_rdc216.csv | `c2c06a4fae136d111b958eedc55763b6f3f7a32cdefda42c38b51822f43feb9e` |

**Impressões digitais da Silver v2** (saída do `06`):

| Tabela | Impressão |
|---|---|
| cardapios_faturamento | `232fbcae01c2e08126fd5c0d3783b9b3` |
| consumo_cmv | `c6f5ed632046e11a56afe7dd22b6b674` |
| desperdicio_rdc216 | `61c6860b4ba84b7a5157fc3a8e684815` |
| estoque_lotes | `f73a02e3b616cc2c38904d9103b4581a` |
| filiais_pe | `9524670e04f5cc51b90a7b4706a2a72d` |
| processamento_proteinas | `2f1bf45cecd500ef3b68d78bb080c88e` |
| requisicoes_compras | `4194f89d1416843a91d12e9644e4786a` |
| termometria_rdc216 | `02b67654bb3b0c28565875e0ff8beb0c` |

Causas comuns de diferença:

- **CSV aberto e salvo no Excel.** O Excel muda separador, acentos e fim de linha. O hash muda. Baixe de novo do portal.
- **Arquivo do consumo com o nome do portal.** O `02_load_bronze_v2.sql` procura `gastrocore_consumo_cmv.csv`. Renomeie a cópia (`gastrocore_consumo_cmv1.csv` → `gastrocore_consumo_cmv.csv`); o conteúdo e o hash continuam os mesmos.
- **Silver não refeita depois de recarregar a Bronze**, ou Gate rodado sobre uma Silver antiga. Rode de novo 05 → 06 → 07 → 08.
- **Script editado ou de outra versão.** Use os scripts da pasta `base_v2_cesic/` sem alteração.
- **Impressão diferente com contagens iguais:** confira se o seu `06` usa `COLLATE "C"` na impressão. Sem isso, servidores com collation diferente (ex.: `en_US.utf8`) ordenam o texto de outro jeito e geram outro md5 com o mesmo conteúdo.

Se, depois dos 5 passos, os números continuarem diferentes, mande a saída completa do `03`, do `04`, do `06` e do `08` para o Well e para o Guilherme. Não altere o Gate por conta própria.

## 7. Levar os ERRO à CESIC

Os 36 ERRO (28 linhas) são achados de qualidade da base que a CESIC publicou. Sugestão de envio: a saída da consulta 2 da seção 4, com uma frase por regra:

- **G04:** 18 valores negativos em quantidade, peso, custo ou tempo, que não podem ser negativos.
- **G05:** 6 temperaturas fora de −30 a 100 °C (até 999 °C).
- **G07:** 8 fatores de correção abaixo de 1,00 e 4 lotes com peso limpo maior que o bruto, contra a regra P05 homologada.
- **Pergunta:** a CESIC confirma que são sujeira proposital e que a exclusão na camada de análise é o tratamento esperado?

Quem envia e quando é decisão do Well.

## 8. Ordem dos scripts (referência)

| # | Script | Faz | Altera dados? |
|---|---|---|---|
| 01 | `bronze_v2/01_bronze_v2_tables.sql` | cria o schema `bronze_v2` e 8 tabelas | cria |
| 02 | `bronze_v2/02_load_bronze_v2.sql` | carrega os 8 CSVs (lê de `/dados`) | só `bronze_v2` |
| 03 | `bronze_v2/03_conferir_bronze_v2.sql` | contagens × esperado | não |
| 04 | `bronze_v2/04_conferir_csv_x_bronze.sh` | CSV × Bronze, valor a valor | não |
| 05 | `silver_v2/05_silver_v2.sql` | tipa e padroniza; remove 17 duplicatas exatas | só `silver_v2` |
| 06 | `silver_v2/06_conferir_silver_v2.sql` | contagens, falhas de tipo, domínios e impressões | não |
| 07 | `gate_v2/07_gate_v2.sql` | Gate v2; grava `silver_v2.quality_issues`; **exit 3 se houver ERRO** | só `quality_issues` |
| 08 | `gate_v2/08_conferir_gate_v2.sql` | resumo por regra e impressão do Gate | não |

Nenhum script toca a v1 (`bronze`, `silver`, `analytics`). Rodar o `07` duas vezes dá o mesmo resultado (ele apaga e regrava só a `quality_issues`).

Exemplo, no padrão do banco de teste (container com as pastas `/dados` e `/sql` montadas):

```bash
docker exec -i fenix-teste psql -U gastrocore -d gastrocore -f /sql/07_gate_v2.sql; echo "codigo de saida: $?"
docker exec -i fenix-teste psql -U gastrocore -d gastrocore -f /sql/08_conferir_gate_v2.sql
```

Resultado esperado: `codigo de saida: 3` no primeiro comando e a tabela de 21 linhas no segundo.

## 9. Limitações

- As severidades e a tolerância do G11 (1 % relativo) são propostas da DA-1. O Guilherme (#8) revisa e pode mudá-las.
- Os números valem para os CSVs de 16/12 com os hashes acima. Se a CESIC publicar outra versão, tudo muda.
- O Gate não verifica tudo. Achados de negócio, como proteína ACIMA_DO_LIMITE (113), CRITICO_DESCONGELAMENTO (33), não conformidade térmica (137) e lotes vencidos (7), não são erro de dado e não reprovam o Gate.
- Os dados são sintéticos. Os achados servem para treinar o processo de qualidade, não para concluir sobre uma operação real.

**Fontes:** `gate_v2/07_gate_v2.sql`, `08_conferir_gate_v2.sql`, `proposta_regras_gate_v2_2026-12-16.md`, `ensaio_claude_2026-12-16.md` e `ensaio_saida_08_2026-12-16.txt`; `silver_v2/` e `bronze_v2/`; `SHA256SUMS_claude.txt`. Contagens de linhas distintas e por tabela: ensaio de 16/12, 20h52 UTC, mesma impressão do Gate.
