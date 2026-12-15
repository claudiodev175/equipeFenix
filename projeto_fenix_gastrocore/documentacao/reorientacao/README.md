# Reorientação metodológica — Fênix GastroCore

Documentos que registram a mudança de rumo do projeto em 15/12/2026: sair de uma sequência guiada pela infraestrutura e passar a uma sequência guiada pelo negócio (problema → perguntas → indicadores → avaliação dos dados → análise).

A referência metodológica principal é o CRISP-DM, com apoio do Microsoft TDSP e do KDD. O projeto **usa esses referenciais como guia**; não declara conformidade formal nem certificação com nenhum deles.

## Ordem de leitura

| # | Arquivo | O que é | Situação |
|---|---|---|---|
| 1 | `FENIX_GASTROCORE_REORIENTACAO_METODOLOGICA.md` | Diretriz metodológica v1.0: fases 0 a 12, controles transversais (governança, qualidade, rastreabilidade) e critérios de aceitação | Referência adotada pelo Well (15/12) |
| 2 | `diagnostico_reorientacao_2026-12-15.md` | Diagnóstico da Fase 0: o que foi feito, o que faltou na sequência, riscos e plano de recuperação | **Aprovado pelo Well em 15/12** |
| 3 | `matriz_perguntas_negocio_v1.0.md` | Pergunta-mãe e 5 perguntas de negócio (Q1 a Q5), com população, período, dados, decisão apoiada e limitações | **Validada pela equipe em 15/12** (Well e Gustavo); não validada pela CESIC |
| 4 | `catalogo_indicadores_v0.1.md` | Fichas técnicas dos indicadores IND-01 a IND-06 (15 campos cada) | **Candidatos**; nenhum homologado pela CESIC. Pitch usa IND-01, 02, 05 e 06 |

## Pergunta-mãe

> Onde está e quanto custa o desperdício evitável (em R$ e kg) nas cozinhas da Bondegusto, e quais ações podem reduzi-lo?

(Aprovada pelo Well em 15/12.)

## Como estes documentos se ligam ao código

| Documento | Onde está a implementação | Situação |
|---|---|---|
| Catálogo de indicadores | `analytics/squads/da-1/` (SQL das views, scripts Python, conferência Python × SQL e resultados em CSV) | Branch `feat/da1-indicadores-silver`, PR aberto, em revisão |

## Avisos de leitura

1. **Dados sintéticos e limitados:** 5 CSVs, 91 registros. CMV e desperdício são de março/2026; proteínas e compras, de novembro/2026. Os dois períodos não formam série temporal comparável.
2. **Números exploratórios:** as linhas de base valem para esta base sintética. Servem para testar o método, não para afirmar o desempenho real das cozinhas.
3. **Validação técnica ≠ homologação de negócio:** conferir que um cálculo está correto não aprova o indicador. Fórmulas, metas e regras P01–P07 aguardam a CESIC.
4. **Caminhos citados:** referências a `analises_documentos/` e `indicadores_da1/` apontam para a pasta de trabalho do DA-1, fora do repositório. O equivalente versionado está em `analytics/squads/da-1/`.
5. Os dois primeiros documentos foram copiados **sem alteração** do original aprovado. A matriz e o catálogo foram exportados do documento de trabalho; a matriz teve só o título atualizado para v1.0, e o catálogo ganhou uma nota de atualização e a tabela de decisões e pendências.

## Responsável

Well (DA-1, gerente do projeto a partir de 15/12). Validação de negócio: Gustavo Henrique.
