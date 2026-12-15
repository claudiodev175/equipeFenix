# Fênix GastroCore — Catálogo de indicadores v0.1

15/12/2026 · Responsável pelo cálculo: Well (DA-1)

Rascunho para revisão do Well e do Gustavo. Linhas de base conferidas em 15/12 por duas vias (Python e SQL, 6/6 iguais, em banco descartável; pasta indicadores\_da1/): 6 indicadores com ficha técnica de 15 campos, um por pergunta da matriz v1.0. Todos estão como **candidatos**; só o IND-02 tem meta oficial da CESIC. As linhas de base vêm da proposta de 14/12 e de um cálculo exploratório de 15/12 sobre a Silver (commit 65ca2f9) e serão reconferidas na E4 por uma segunda via em SQL.

> **Atualização de 15/12 (registro DA-1):** a conferência Python × SQL foi refeita pelo Well na Silver real (6/6 iguais) e as 8 views foram criadas no schema `analytics`. O SQL, os scripts e a evidência estão na branch `feat/da1-indicadores-silver` (`analytics/squads/da-1/sql/`, `python/`, `evidencias/conferencia_python_sql_20261215.txt`), em PR aberto, ainda não incorporado à `main`. Isso valida o **cálculo**; não homologa nenhum indicador. Todos continuam **candidatos** até a validação da CESIC.

## Resumo

| Código | Indicador | Pergunta | Linha de base (exploratória) | Meta | Status |
| --- | --- | --- | --- | --- | --- |
| IND-01 | Sobra limpa por refeição | Q1 | 14,09 g/PAX; R$ 196,75 por 1.000 PAX | A definir com a CESIC | Candidato |
| IND-02 | Resto-ingesta por refeição | Q2 | 32,70 g/PAX; 5 de 13 turnos acima de 35 g | ≤ 35 g/PAX (CESIC) | Candidato |
| IND-03 | Custo do desperdício registrado por tipo | Q1 / pergunta-mãe | R$ 4.005,05 (sobra 89,9 %) | A definir | Candidato |
| IND-04 | Concentração do desvio de CMV (ABC) | Q3 | 5 de 17 insumos, todos proteínas, somam 79,3 % do desvio de R$ 7.537,85 | A definir | Candidato |
| IND-05 | Aderência ao fator de correção (IAFC) | Q4 | +7,59 % ponderado; R$ 7.292,12 | A definir | Candidato (hipótese de artefato sintético) |
| IND-06 | Perda de proteína excedente ao limite | Q5 | 9,34 kg (6,76 % da perda); 8 de 18 registros acima do limite | Implícita: nenhum registro acima do limite | Candidato |

CMV % e margem bruta continuam inviáveis (sem faturamento) e conformidade térmica fica fora (P01/P02, H3).

## IND-01 Sobra limpa por refeição

| Campo | Definição |
| --- | --- |
| Objetivo | Medir quanto da produção não distribuída é descartada por refeição |
| Justificativa | A sobra limpa é 89,9 % do custo de desperdício registrado (R$ 3.598,60 de R$ 4.005,05) |
| Fórmula | Σ peso\_kg (Sobra Limpa) × 1000 ÷ Σ PAX do turno |
| Numerador | peso\_kg com tipo\_descarte = Sobra Limpa (versão em R$: custo\_estimado\_reais × 1000) |
| Denominador | refeicoes\_produzidas\_pax, contado uma vez por data + filial + turno |
| Unidade | g/PAX e R$ por 1.000 PAX |
| Granularidade | Turno (data + filial + turno), agregável por filial |
| Periodicidade | Proposta: diária por turno para a operação; mensal para a Diretoria |
| Fonte | Silver desperdicio\_rdc216 |
| Linha de base | 14,09 g/PAX global (257,7 kg ÷ 18.290 PAX, 15 turnos); Suape 21,56; Recife 10,32 |
| Meta | Não há meta oficial. A definir com a CESIC |
| Responsável | Cálculo: Well (DA-1). Negócio: Gustavo |
| Regras de cálculo | Turno sem linha de sobra fica fora (não se sabe se foi zero ou não registrado); não imputar |
| Limitações | 4 dias, 2 a 5 turnos por filial; custo por kg constante, então R$/PAX repete g/PAX; PAX = refeição servida é hipótese |

## IND-02 Resto-ingesta por refeição

| Campo | Definição |
| --- | --- |
| Objetivo | Medir o alimento servido e deixado no prato, por refeição |
| Justificativa | É o KPI oficial da CESIC e o maior volume descartado (517,9 kg) |
| Fórmula | Σ peso\_kg (Resto Ingesta) × 1000 ÷ Σ PAX do turno |
| Numerador | peso\_kg com tipo\_descarte = Resto Ingesta |
| Denominador | refeicoes\_produzidas\_pax, uma vez por data + filial + turno |
| Unidade | g/PAX |
| Granularidade | Turno, agregável por filial |
| Periodicidade | Proposta: diária por turno; mensal para a Diretoria |
| Fonte | Silver desperdicio\_rdc216 |
| Linha de base | 32,70 g/PAX global (517,9 kg ÷ 15.840 PAX, 13 turnos). 5 de 13 turnos acima de 35 g, 4 deles em Suape (FIL 2), que tem 43,50 g/PAX contra 28,98 a 29,41 nas outras filiais |
| Meta | ≤ 35 g/PAX (briefing CESIC e gastrocore\_schema.json) |
| Responsável | Cálculo: Well. Negócio: Gustavo |
| Regras de cálculo | A coluna resto\_ingesta\_por\_pax\_gramas confere com peso × 1000 ÷ PAX (diferença máxima 0,009 g); zero ou ausente não entra |
| Limitações | 13 turnos; H1 (ceia × almoço) não testável (1 ceia, 3 jantares); resto-ingesta tem custo zero nos dados, então não aparece no IND-03 |

## IND-03 Custo do desperdício registrado por tipo

| Campo | Definição |
| --- | --- |
| Objetivo | Mostrar em R$ quanto custa cada tipo de descarte |
| Justificativa | Responde diretamente à parte "quanto custa" da pergunta-mãe |
| Fórmula | Σ custo\_estimado\_reais por tipo\_descarte; participação = tipo ÷ total |
| Numerador | custo\_estimado\_reais do tipo |
| Denominador | custo\_estimado\_reais total (para a participação) |
| Unidade | R$ e % |
| Granularidade | Tipo de descarte, agregável por filial |
| Periodicidade | Proposta: mensal |
| Fonte | Silver desperdicio\_rdc216 |
| Linha de base | R$ 4.005,05: sobra limpa R$ 3.598,60 (89,9 %); aparas R$ 406,45; resto-ingesta R$ 0,00 |
| Meta | A definir com a CESIC |
| Responsável | Cálculo: Well. Negócio: Gustavo |
| Regras de cálculo | Usar o custo registrado; não estimar custo para o resto-ingesta sem regra da CESIC |
| Limitações | Custo = peso × taxa fixa por tipo; o resto-ingesta sem custo subestima o total |

## IND-04 Concentração do desvio de CMV (Curva ABC)

| Campo | Definição |
| --- | --- |
| Objetivo | Identificar os poucos insumos que explicam a maior parte do desvio de CMV em R$ |
| Justificativa | Hipótese H2 da CESIC (80/20); orienta onde auditar primeiro |
| Fórmula | Ordenar insumos por desvio\_cmv\_reais; % acumulado = Σ acumulado ÷ Σ total; classe A até 80 % |
| Numerador | desvio\_cmv\_reais acumulado |
| Denominador | desvio\_cmv\_reais total (R$ 7.537,85) |
| Unidade | % acumulado; número e % de insumos na classe A |
| Granularidade | Insumo, agregável por categoria |
| Periodicidade | Proposta: mensal |
| Fonte | Silver consumo\_cmv |
| Linha de base | Ensaio de 15/12: Acém, Alcatra, Patinho moído, Lombo suíno e Tilápia somam 79,3 % do desvio; com a Batata, 82,8 % (classe A = 6 de 17 insumos). O CSV traz outra classificação (A 12, B 5, C 3), com critério desconhecido |
| Meta | A definir |
| Responsável | Cálculo: Well. Negócio: Gustavo |
| Regras de cálculo | Calcular a ABC própria sobre o desvio; não reaproveitar a coluna do CSV sem saber o critério |
| Limitações | 20 lançamentos em 4 dias; o roteiro da CESIC faz a ABC sobre o CMV realizado, não sobre o desvio |

## IND-05 Aderência ao fator de correção (IAFC)

| Campo | Definição |
| --- | --- |
| Objetivo | Medir quanto o rendimento real fica abaixo do previsto na ficha técnica |
| Justificativa | Hipótese H4 da CESIC; pode explicar a causa do desvio de CMV |
| Fórmula | IAFC = fator\_correcao\_real ÷ fator\_correcao\_teorico − 1; agregado ponderado por qtd\_prevista\_kg; custo = Σ qtd\_prevista\_kg × IAFC × custo\_unitario\_kg |
| Numerador | Σ qtd\_prevista\_kg × IAFC |
| Denominador | Σ qtd\_prevista\_kg |
| Unidade | % e R$ |
| Granularidade | Lançamento, agregável por categoria |
| Periodicidade | Proposta: semanal |
| Fonte | Silver consumo\_cmv |
| Linha de base | +7,59 % ponderado; R$ 7.292,12 (96,7 % do desvio); Hortifruti 13,98 %; Proteína Bovina R$ 4.776,96 |
| Meta | A definir com a CESIC |
| Responsável | Cálculo: Well. Negócio: Gustavo |
| Regras de cálculo | Só lançamentos em kg; FC ≥ 1,00 (SRS) |
| Limitações | A coincidência entre FC e consumo pode ser artefato do gerador sintético; ficha técnica não homologada |

## IND-06 Perda de proteína excedente ao limite

| Campo | Definição |
| --- | --- |
| Objetivo | Medir quantos kg de proteína se perdem acima do limite permitido |
| Justificativa | Contar registros acima do limite (8 de 18) trata 0,2 kg e 4 kg como iguais |
| Fórmula | Σ máx(0; perda\_total\_kg − limite\_perda\_pct ÷ 100 × peso\_bruto\_kg) |
| Numerador | Excedente em kg |
| Denominador | Σ perda\_total\_kg (versão relativa) |
| Unidade | kg e % |
| Granularidade | Registro de processamento, agregável por unidade e tipo |
| Periodicidade | Proposta: diária, com alerta no registro |
| Fonte | Silver processamento\_proteinas |
| Linha de base | 9,34 kg (6,76 % da perda; 1,57 % do bruto); 42,8 % num só registro (Filé de Frango, ESC-03, 05/11) |
| Meta | Implícita: nenhum registro acima do limite (limite padrão 15 % no schema v0.4.0). Meta de excedente a definir |
| Responsável | Cálculo: Well. Negócio: Gustavo |
| Regras de cálculo | Usar o limite de cada registro; tudo em kg |
| Limitações | Fórmula oficial da perda não escrita (P05); sem lote e fornecedor (P06); 18 registros; novembro, não comparável com março |

## Decisões e pendências

| Item | Situação |
| --- | --- |
| Indicadores do pitch: IND-01, IND-02, IND-05 e IND-06; IND-03 e IND-04 como apoio | Decidido (Well, 15/12) |
| Periodicidades propostas | Pendente |
| Responsáveis: cálculo com o Well e negócio com o Gustavo | Pendente |
| Homologação de fórmulas, metas e linhas de base | Pendente com a CESIC |
