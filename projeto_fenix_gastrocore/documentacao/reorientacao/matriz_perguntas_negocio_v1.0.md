# Fênix GastroCore — Matriz de perguntas de negócio v1.0

15/12/2026 · Responsável: Well (DA-1) · Validação: Well e Gustavo (15/12)

Versão 1.0, validada pela equipe em 15/12 (Well aprovou; Gustavo validou). São 5 perguntas derivadas da pergunta-mãe, todas calculáveis a partir da Silver, sem depender da Gold. Ainda não validadas pela CESIC. Os números vêm da proposta de 14/12 (analises\_documentos/novos\_indicadores/) e de um cálculo exploratório de 15/12; serão reconferidos na E4.

## Pergunta-mãe (aprovada pelo Well em 15/12)

**Onde está e quanto custa o desperdício evitável (em R$ e kg) nas cozinhas da Bondegusto, e quais ações podem reduzi-lo?**

Cada pergunta abaixo responde a uma parte dela. Os resultados não são somados entre si: março (desperdício e CMV) e novembro (proteínas) não formam série comparável.

## Matriz

| Elemento | Q1 Sobra limpa por refeição | Q2 Resto-ingesta por refeição (H1) | Q3 Concentração do desvio de CMV (H2) | Q4 Rendimento × ficha técnica (H4) | Q5 Perda de proteína acima do limite (H4) |
| --- | --- | --- | --- | --- | --- |
| Pergunta | Em quais filiais e turnos a sobra limpa por refeição é mais alta? | Em quais filiais e turnos o resto-ingesta passa de 35 g/PAX? | Quais insumos concentram 80 % do desvio de CMV em R$? | Quanto do desvio de CMV se explica pela diferença entre o fator de correção real e o da ficha técnica, por categoria? | Quanto da perda no processamento de proteínas passa do limite, e onde se concentra? |
| Motivação | A sobra limpa responde por 89,9 % do custo de desperdício registrado (R$ 3.598,60 de R$ 4.005,05) | É o KPI oficial da CESIC (≤ 35 g/refeição) e o maior volume descartado (517,9 kg), mas não tem custo registrado | O desvio de CMV soma R$ 7.537,85; saber onde ele se concentra define onde agir primeiro | A causa do desvio não está explicada; a proposta de 14/12 indica que o rendimento explica 96,7 % dele | A perda total (138,2 kg) é quase igual à permitida (138,18 kg): a média esconde 9,34 kg acima do limite |
| Decisão apoiada | Ajustar a quantidade produzida por filial e turno | Ajustar porcionamento e cardápio nas filiais acima da meta | Priorizar quais insumos auditar e controlar | Revisar fichas técnicas e especificações de compra | Criar alerta no pré-preparo e revisar o descongelamento |
| População | 15 turnos com sobra limpa (data + filial + turno), 4 filiais | 13 turnos com resto-ingesta, 4 filiais | 20 lançamentos de consumo (data + filial + insumo) | Os mesmos 20 lançamentos | 18 registros; unidades IND-01, HOSP-02, ESC-03 |
| Período | 01 a 04/03/2026 | 01 a 04/03/2026 | 01 a 04/03/2026 | 01 a 04/03/2026 | 02 a 14/11/2026 |
| Dados | Silver desperdício: tipo\_descarte, peso\_kg, custo\_estimado\_reais, refeicoes\_produzidas\_pax, turno, id\_filial | Silver desperdício: peso\_kg, refeicoes\_produzidas\_pax, resto\_ingesta\_por\_pax\_gramas, turno, id\_filial | Silver consumo\_cmv: nome\_insumo, categoria\_insumo, desvio\_cmv\_reais | Silver consumo\_cmv: fator\_correcao\_teorico, fator\_correcao\_real, qtd\_prevista\_kg, custo\_unitario\_kg | Silver proteínas: peso\_bruto\_kg, perda\_total\_kg, limite\_perda\_pct, status\_perda, unidade\_codigo, tipo\_proteina |
| Resultado útil | Ranking filial × turno em g/PAX e R$ por 1.000 PAX, com a referência global | Turnos e filiais acima de 35 g/PAX, com a referência global | Lista ordenada de insumos com % acumulado do desvio | IAFC (%) e R$ por categoria | Excedente em kg por unidade e tipo, e os registros que o concentram |
| Indicador ligado | IND-01 Sobra limpa g/PAX; IND-03 Custo do desperdício por tipo | IND-02 Resto-ingesta g/PAX (KPI CESIC) | IND-04 Concentração do desvio de CMV | IND-05 IAFC | IND-06 Perda excedente |
| Limitação principal | 2 a 5 turnos por filial | H1 (ceia × almoço) não é testável: há 1 registro de ceia e 3 de jantar | 20 linhas; o critério da coluna classificacao\_abc do CSV não é conhecido | A coincidência entre FC e consumo pode ser artefato do gerador sintético | Fórmula oficial da perda não escrita (P05); sem lote e fornecedor (P06) |
| A validar com a CESIC | Se PAX = refeições servidas; meta para sobra limpa | Por que o resto-ingesta tem custo zero | Se a ABC deve ser feita sobre o desvio ou sobre o CMV realizado (o roteiro usa o realizado) | Se qtd\_real\_kg é medida ou calculada a partir do FC | Fórmula da perda e origem do limite de 15 % |

## Hipóteses da CESIC que ficam fora

| Hipótese | Motivo |
| --- | --- |
| H3 Desvio térmico e rotas | Não há dados de temperatura de rota nem Hot Box |
| H5 Anomalias por Z-Score | Com 30 registros o limiar é instável; usar só como sinal exploratório dentro da Q1 |
| H6 Previsão de compras | Sem PAX previsto, per capita nem estoque válido; fora do escopo aprovado |
| CMV % e margem | Sem faturamento nos dados |

## Decisões registradas

1. As perguntas cobrem a pergunta-mãe: sim (Well, 15/12).
2. Q1 separada em sobra limpa (Q1) e resto-ingesta (Q2): feito.
3. Validada pelo Gustavo em 15/12.
