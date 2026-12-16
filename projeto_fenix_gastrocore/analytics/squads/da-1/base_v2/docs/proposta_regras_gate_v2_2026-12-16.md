# Proposta de regras do Quality Gate para a base v2

16/12/2026 · De: Well (DA-1) · Para: Guilherme (dono da issue #8) · Status: **proposta**, a implementação e a decisão final são do Guilherme

## Contexto

- A CESIC publicou a base v2 (6 meses, 8 CSVs, schema.json v2.2.0) e respondeu às pendências P01–P07. Ela avisou que a sujeira é proposital: montar o Gate é parte do trabalho.
- No banco de teste (`fenix-teste`) já existem `bronze_v2` (20.824 linhas, igual aos CSVs, carga idempotente) e `silver_v2` (20.807 linhas: tipada, padronizada, 17 duplicatas exatas removidas, idempotente). A v1 (`bronze`/`silver`, 91 registros) não foi tocada.
- A Silver v2 **não corrige** valores suspeitos: só tipa e padroniza (texto, turno, unidade UNI/UND→UN, curva ABC, datas DD/MM/AAAA). Marcar o resto é papel do Gate.
- Contagens abaixo: ensaio do Claude na `silver_v2`, idêntica à do fenix-teste (impressões digitais 8/8 iguais). Consulta usada: `consulta_apoio_regras_gate_v2.sql`.

## Mudanças em relação ao Gate v1

| Regra v1 | Proposta para a v2 | Motivo |
|---|---|---|
| CHAVE_ORFA por código FIL × IND/HOSP/ESC (36 erros) | Chave = `id_filial` contra `filiais_pe`; código ERP vira checagem de coerência (G01, G02) | P04 respondida: FIL 1, 2 e 5 = IND-01; `id_filial` presente em todos os arquivos |
| Temperatura 0,0 "pendente de interpretação" | Temperatura nula no resto-ingesta é **esperada** (não é erro); nula em outros tipos é alerta | P01 respondida: 0,0 era falta de medição |
| Resto-ingesta g/PAX por PAX produzido | Conferir contra **PAX servido** | Item 5 da CESIC e KPI RESTO_INGESTA_PAX do schema.json |

## Regras propostas (G01–G20)

Severidade proposta: **ERRO** = dado impossível ou chave quebrada (bloqueia Gold); **ALERTA** = inconsistência a revisar; **INFO** = registrar, não é defeito.

| ID | Regra | Ocorrências v2 | Severidade proposta | Base |
|---|---|---:|---|---|
| G01 | `id_filial` existe em filiais_pe (7 arquivos) | 0 | ERRO | P04 |
| G02 | código ERP do arquivo = ERP da filial (`unidade_codigo` em proteínas e compras) | 0 | ERRO | P04 |
| G03 | nome_filial = nome do cadastro (após trim) | 0 | ALERTA | — |
| G04 | Quantidades negativas: qtd_real_kg (2), peso_kg (3), apara_kg (2), perda_total_kg (4), qtd_pendente (3), saldo_lote (2), tempo_rota_min (1), custo_total_realizado (1) | 18 | ERRO | física |
| G04b | custo_unitario_kg = 0 no consumo | 3 | ALERTA | — |
| G05 | Temperatura fora de −30 a 100 °C (712, 999, −45…): termometria 4, desperdício 2 | 6 | ERRO | física |
| G06 | Nulos em campos de cálculo: temperatura da termometria 3, custo do desperdício 2, PAX servido 2, fornecedor/lote 3, validade 2, custo do cardápio 1 | 13 | ALERTA | item 6 CESIC: ausente ≠ zero |
| G07 | PB < PL (4) e FC real < 1 (proteínas 4, consumo 4) | 12 | ERRO | P05 / SRS: FC ≥ 1,00 |
| G08 | Fórmulas de proteína: perda = PB − PL (0), % perda (0), FC = PB ÷ PL (0), PL = PDescong − apara − rejeito (6) | 6 | ALERTA | P05 |
| G09 | status_perda coerente com perda × limite | 0 | ALERTA | P05 |
| G10 | Compras: solicitada = entregue + pendente; total = solicitada × unitário | 0 | ALERTA | Gate v1 |
| G11 | CMV orçado ≈ previsto × custo; realizado ≈ real × custo; desvio = realizado − orçado | 0 com tolerância relativa de 1 % (diferença máx. 0,6 %; com tolerância de R$ 0,01 seriam 7.345 e 7.817) | INFO | arredondamento do custo |
| G12 | pax_servido = 0 (2); pax_servido > previsto (1) | 3 | ALERTA | item 5 |
| G13 | faturamento real = servido × preço (3); CMV % = custo ÷ faturamento (1); margem = 100 − CMV % (0); preço = contrato da filial (0) | 4 | ALERTA | item 4 |
| G14 | Semáforos de CMV (32/36) e de margem (55/30) = faixas oficiais | 0 | ALERTA | item 4 |
| G15 | Resto-ingesta: g/PAX = peso × 1000 ÷ PAX servido (1); custo = 0 (0) | 1 | ALERTA | itens 5 e 7 |
| G16 | conforme_rdc216 coerente com limite_referencia (2); não conforme sem ação corretiva (0) | 2 | ALERTA | item 8 |
| G17 | Estoque: validade < recebimento (2); valor do lote = saldo × custo (2); compras: validade < solicitação (1) | 5 | ALERTA | P06 |
| G18 | unidade_medida no domínio KG/UN/GL (0); Azeite em UN (3, sendo 1 com "Galao 5L") | 0 / 3 | ERRO / INFO | P03 |
| G19 | Datas fora de 18/06–14/12/2026 | 0 | ERRO | schema.json |
| G20 | PAX diferente no mesmo data + filial + turno (3 turnos); PAX do desperdício ≠ PAX do cardápio (6) | 9 | ALERTA | regra 4 do projeto |
| — | Duplicatas exatas (removidas na Silver) | 17 | INFO | política Silver v1 |

## Não são erro de dado (são achados de negócio; o Gate não deve reprovar por eles)

- Proteína ACIMA_DO_LIMITE (113) e CRITICO_DESCONGELAMENTO (33); não conformidade térmica (137); lotes vencidos (7).
- Expedição Hot Box na filial 1 com `houve_transporte = false` (180): a filial 1 é a cozinha central, que **envia** e não recebe. Hipótese a confirmar com a CESIC.

## Pontos para o Guilherme decidir

1. Severidades e tolerâncias (sobretudo G11: relativa de 1 % ou absoluta).
2. Se o Gate v2 grava em `silver_v2.quality_issues` (padrão do aceite da #8) e se o exit ≠ 0 vale só para ERRO.
3. Se o Gate v1 continua para a v1 (91 registros) ou é aposentado.
