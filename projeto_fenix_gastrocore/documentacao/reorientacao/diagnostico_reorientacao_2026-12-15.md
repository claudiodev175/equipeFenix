# Fênix GastroCore — Diagnóstico metodológico e técnico (Fase 0)

**Data:** 15/12/2026 · **Base:** seção 11 do `FENIX_GASTROCORE_REORIENTACAO_METODOLOGICA.md` (v1.0)
**Modo:** somente leitura. Nada foi alterado no repositório, no banco, nos pipelines ou nas entregas da equipe.

---

## 0. Como ler este relatório

Cada afirmação traz uma etiqueta de origem:

| Etiqueta | Significado |
|---|---|
| **[F]** Fato comprovado | Conferido hoje em arquivo, hash ou histórico Git |
| **[D]** Documentado | Registrado em documento, memória do projeto ou evidência de sessão anterior, não reconferido hoje |
| **[H]** Hipótese | Inferência plausível, sem evidência suficiente |
| **[L]** Lacuna | Informação que não existe ou não foi possível obter |

### Fontes consultadas hoje

| Fonte | O que foi lido |
|---|---|
| GitHub público `claudiodev175/equipeFenix` (clone anônimo) | Histórico da `main` e das 3 branches remotas |
| `repo_equipeFenix/` (cópia do commit 65ca2f9) | CSVs, manifesto SHA-256, `gastrocore_schema.json`, `inconsistencias.csv`, PEA, pendências CESIC, registro da Sprint 2 |
| Pasta do projeto | Revisões de 13/12, PPT v6, DOCX v2, propostas de indicadores (14/12) |
| Memória do projeto | 7 documentos (ambiente, pendências, tarefas, revisões, indicadores) |

### Limitações desta execução

| Limitação | Efeito |
|---|---|
| O computador do Well estava vinculado à conversa, mas **não conectado** no momento do diagnóstico | Não foi possível rodar consultas de leitura no PostgreSQL nem `docker ps`. O estado do banco vem da memória (13/12) **[D]** |
| A API do GitHub não está liberada nesta sessão | Situação (aberto, fechado, revisões) de issues e PRs **não foi reconferida**; só o Git público. Os números de PR vêm da memória **[D]** |
| GitHub Projects | Não lidos hoje; estado vem da memória de 13/12 **[D]** |

---

## A. Diagnóstico metodológico

### A.1 Fases executadas × sequência da metodologia

| Fase da metodologia | Situação | Evidência | Observação |
|---|---|---|---|
| 0 Diagnóstico | Parcial, disperso | Revisões de 13/12 (`revisoes_sql/`, `analises_documentos/`) **[F]** | Existiam diagnósticos por tema; este é o primeiro consolidado |
| 1 Entendimento do negócio | **Fraca** | PEA, bloco 1 (contexto genérico) **[F]**; orientação do gerente da CESIC sobre custo de desperdício (14/12) só na memória e nas instruções **[D]** | Sem mapeamento de processos, sem interessados formais, sem decisões nomeadas |
| 2 Perguntas de negócio | **Parcial, fora de ordem** | PEA P1–P7 e DOCX "Perguntas Analíticas" (6 perguntas) **[F]** | Existem, mas são descritivas, sem motivação, decisão, população e resultado esperado; P6 e P7 são perguntas sobre os dados, não sobre o negócio; nenhuma validada pela CESIC |
| 3 Indicadores e KPIs | **Parcial** | 4 KPIs da CESIC em `gastrocore_schema.json` **[F]**; I1–I6 no PEA **[F]**; 3 propostos em 14/12 **[F]** | Nenhuma ficha técnica com os 15 campos; nenhum aprovado |
| 4 Avaliação das fontes | Parcial | Dicionário 74 colunas, bloco 4 do PEA **[F]** | Falta matriz pergunta × fonte × campo |
| 5 Qualidade dos dados | **Forte** | SHA-256 5/5, Gate 94 (36/49/9) **[F]**; dicionário 74/74 tipado e perfilado **[D]** | É a fase mais madura do projeto |
| 6 Preparação | **Forte** | Bronze e Silver, 91 registros, idempotência (commit 6aab7c0) **[F]/[D]** | Feita antes das fases 1–3 |
| 7 EDA | Feita **antes** das perguntas | `analises/EDA/` (commits 27cff3f, 9df33e8) **[F]** | EDA ampla, sem pergunta de negócio a orientar |
| 8 Estatística avançada | Avaliação de viabilidade | `candidatas_variavel_alvo_regressao.md` (14/12) **[F]** | Conclusão: nenhuma variável-alvo viável hoje |
| 9 Validação analítica | Não iniciada | — **[L]** | |
| 10 Diagnóstico e soluções | Não iniciada (há proposta de indicadores) | — | |
| 11 Implementação (Gold) | **Iniciada fora de ordem** | Scripts Gold da equipe; suíte de testes do star schema (branch `test/star-schema-quality`) **[F]** | Gold modelada antes de perguntas e KPIs aprovados |
| 12 Monitoramento | Não iniciada | — | |

### A.2 Problemas que decorreram da sequência

| # | Problema | Evidência |
|---|---|---|
| 1 | O KPI principal da CESIC (CMV %) **não pode ser calculado**: a fórmula exige faturamento, que não existe nos dados | `kpis_principais` no schema JSON × colunas de `consumo_cmv` **[F]** |
| 2 | O KPI de margem bruta também depende de faturamento | Mesmo arquivo **[F]** |
| 3 | O relatório do Projeto Integrador descreve vendas, faturamento e previsão de demanda que os dados não têm | `revisao_documentos_sprint1.md` **[D]** |
| 4 | A Gold cobre só CMV e desperdício; não há fato para proteínas nem compras, embora o PEA tenha perguntas sobre elas (P4, P5) | `consistencia_sprint1_e_cadeia_powerbi.md` **[D]** |
| 5 | `dim_tempo` contínua de março a novembro induz a uma falsa série temporal | Mesmo documento **[D]** |
| 6 | A EDA produziu estatísticas gerais (incluindo média de temperatura com 13 zeros) sem pergunta que as justifique | `EDA_desperdicio.md` **[D]** |
| 7 | Esforço concentrado em infraestrutura e testes antes de saber quais indicadores o negócio quer | Histórico Git: 16 commits, todos de dados, pipeline, EDA e documentação técnica **[F]** |
| 8 | Indicadores propostos pela equipe (PEA I1–I6, novos I1–I3) sem validação de quem decide | PEA bloco 5; `proposta_3_novos_indicadores.md` **[F]** |

### A.3 Informações de negócio documentadas × pendentes

| Documentado | Onde |
|---|---|
| Cliente piloto: Bondegusto Alimentação & Serviços Ltda; mantenedora: CESIC Tecnologias | `gastrocore_schema.json` **[F]** |
| 3 unidades seed (industrial, hospitalar, escolar) com PAX/dia e preço por PAX | `gastrocore_schema.json` **[F]** |
| 5 filiais em PE com capacidade e meta de CMV (32,5% a 35%) | `gastrocore_filiais_pe.csv` **[F]** |
| 4 KPIs com fórmula e meta (CMV %, margem, resto-ingesta ≤ 35 g/PAX, conformidade térmica RDC 216) | `gastrocore_schema.json` **[F]** |
| Público: equipe, gestores das unidades, CESIC | PEA bloco 7 **[F]** |
| Foco no custo de desperdício (orientação do gerente da CESIC) | Instruções e memória **[D]**; não está no repositório **[L]** |

| Ainda precisa ser obtido | Com quem |
|---|---|
| Problema central em palavras do negócio e decisões que os dados devem apoiar | CESIC / Gustavo |
| Processos que geram cada CSV (quem registra, quando, como) | CESIC |
| Usuários reais das informações e frequência de uso | CESIC |
| Linha de base e metas de desperdício (além dos 35 g/PAX) | CESIC |
| Faturamento ou receita por unidade (necessário para CMV %) | CESIC |
| Respostas P01–P07 | CESIC |
| Critério de sucesso do projeto integrador (o que a banca/CESIC espera ver) | Gustavo / professores |

---

## B. Diagnóstico técnico

| Componente | Situação | Origem |
|---|---|---|
| Ambiente | Windows + WSL2 + Docker Desktop | **[D]** memória 13/12 |
| Container | `fenix-gastrocore-db`, postgres:16, porta 5432, volume `fenix_gastrocore_postgres_data`, healthy | **[D]** 13/12 |
| Banco de teste | `fenix-teste` (porta 5433), descartável, usado nos testes de 13/12; pendente `docker stop` | **[D]** |
| Cópia oficial local | `C:\Users\welli\Documents\repos\equipeFenix` (clone limpo, HEAD 65ca2f9) | **[D]** |
| Schemas | `bronze`, `silver`, `analytics` (+ `public`) | **[D]** registro Sprint 2 |
| Bronze | 5 tabelas, 91 registros; CSVs do repositório = manifesto SHA-256 (5/5 conferidos hoje) | **[F]** hash / **[D]** contagem no banco |
| Silver | 5 tabelas, 91 registros, 74 colunas; idempotência aprovada | **[D]** |
| analytics | Vazio em 13/12 (esperado) | **[D]** |
| Gate | 94 ocorrências: 36 ERROR, 49 WARNING, 9 INFO; os 36 erros são CHAVE_ORFA (P04) | **[F]** `inconsistencias.csv` |
| Scripts | `silver_pipeline.py`, `silver.py`, `data_quality_gate.py`, SQL Bronze; `run_gate.sh` (rascunho, untracked) | **[F]/[D]** |
| Gold | Scripts da equipe (gold.py e pipeline SQL em 2 versões); só CMV e desperdício; testados no `fenix-teste` | **[D]** |
| Histórico Git | `main` = 65ca2f9 (08/12), sem mudança desde então | **[F]** |
| Branches em revisão | `test/star-schema-quality` (9bdc52e, PR #21), `docs/validacao-dicionario` (2d3aa9e, PR #22), `docs/proposta-schema-c07` (85afa97) — **nenhuma incorporada à main** | **[F]** branches / **[D]** números de PR |

**Correção de leitura:** a memória registra a suíte do star schema como "aprovada no PR #21". O correto é: a suíte **passou** no banco de teste (exit 0, idempotência com diferença zero), e o PR #21 **ainda não foi incorporado** à `main`.

### B.1 Riscos e pendências técnicas

| Risco | Impacto | Origem |
|---|---|---|
| 36 chaves órfãs bloqueiam o Gate e, por consequência, a Gold, até a P04 | Alto | **[F]** |
| Valores monetários da Silver em `double precision` | Médio (arredondamento) | **[D]** |
| `00_bronze_dados_originais.sql` regrava a Bronze e quebra o elo SHA-256 | Alto se executado | **[D]** |
| `schema.sql` v0.3.0 para na role `anon`; `kitchen_units` fica vazia | Médio | **[D]** |
| Duas versões do pipeline Gold (834 × 1.171 linhas) | Médio (qual é a oficial?) | **[D]** |
| Issue #7: 6 tabelas operacionais sem dados de origem | Bloqueio | **[D]** |
| Cópias antigas locais (`.git_desativado`, `equipeFenix_copia_antiga`, backup de 27/11) | Baixo (confusão) | **[D]** |
| CRLF/LF (issue #20) | Baixo | **[D]** |

### B.2 Consultas de leitura que o Well pode rodar (opcional)

As contagens de Bronze e Silver já foram conferidas em 13/12; **não é preciso repeti-las**. As consultas abaixo servem só para confirmar se algo mudou desde então, principalmente no `analytics`. Todas são de leitura.

```bash
docker ps --filter name=fenix-gastrocore-db --format '{{.Names}} {{.Status}}'
```

```sql
-- 1. Schemas existentes
SELECT schema_name FROM information_schema.schemata ORDER BY 1;

-- 2. Tabelas por schema (mostra se algo foi criado em analytics depois de 13/12)
SELECT table_schema, table_name
FROM information_schema.tables
WHERE table_schema IN ('bronze','silver','analytics')
ORDER BY 1, 2;
```

---

## C. Diagnóstico analítico

### C.1 Perguntas documentadas

| Fonte | Perguntas | Tipo | Validada? |
|---|---|---|---|
| PEA (P1–P7) | Variação de CMV; concentração de desperdício; temperatura RDC 216; perdas de proteínas; atendimento de requisições; integridade dos dados; lacunas | P1–P5 descritivas de negócio; P6–P7 de qualidade de dados | Não |
| DOCX Perguntas Analíticas v2 (1–6) | Chaves órfãs; CMV orçado × realizado; desperdício por tipo; temperatura; proteínas × limite; pedidos parciais | Descritivas | Não |

Nenhuma delas registra motivação, decisão apoiada, população, período e resultado útil (os 7 elementos da Fase 2) **[F]**.

### C.2 Indicadores e KPIs

| Indicador | Definição formal? | Calculável com os dados? | Situação |
|---|---|---|---|
| CMV % (CESIC) | Sim: fórmula e meta | **Não** (falta faturamento) | KPI da CESIC, inviável hoje |
| Margem bruta % (CESIC) | Sim | **Não** | Inviável hoje |
| Resto-ingesta g/PAX (CESIC) | Sim, meta ≤ 35 g/PAX | Sim, com PAX 1× por turno | Melhor candidato a KPI |
| Conformidade térmica RDC 216 (CESIC) | Sim | Parcial: 13 zeros dependem da P01; sem campo de viagem (P02) | Depende da CESIC |
| Desvio de CMV orçado × realizado | Parcial (PEA) | Sim | Candidato |
| Perda de proteína × limite | Parcial (PEA) | Sim, fórmula oficial pendente (P05) | Candidato |
| Atendimento de requisições | Parcial (PEA) | Parcial (unidades UNI/UND/GL, P03) | Candidato |
| Sobra limpa g/PAX; perda excedente; IAFC | Proposta de 14/12 | Sim | Proposta, não validada |

**Leitura:** existem 4 KPIs com definição formal, todos vindos da CESIC; 2 deles não são calculáveis. Nenhum indicador tem ficha técnica completa nem aprovação **[F]**. Calcular uma medida não a torna indicador aprovado.

### C.3 Conjuntos que podem contribuir

| Conjunto | Pode apoiar | Limitação principal |
|---|---|---|
| desperdicio_rdc216 (30) | Custo de desperdício, resto-ingesta, conformidade térmica | Março apenas; custo = peso × taxa fixa; zeros de temperatura |
| consumo_cmv (20) | Desvio orçado × realizado, fator de correção | Sem faturamento; FC real "explica" quase todo o desvio (possível artefato sintético) |
| processamento_proteinas (18) | Rendimento e perda | Novembro; códigos IND/HOSP/ESC sem ligação às filiais |
| requisicoes_compras (18) | Atendimento e pendências | Unidades misturadas; sem lote/validade |
| filiais_pe (5) | Dimensão de unidade, meta de CMV | Domínio FIL sem correspondência com IND/HOSP/ESC |

**Limitação geral:** 91 registros sintéticos, dois meses distintos, sem série temporal. Análises inferenciais e preditivas não são viáveis hoje (avaliado em 14/12) **[F]**.

---

## D. Avaliação de conformidade metodológica

Comparação com princípios. **Não é certificação nem declaração de conformidade formal.**

| Prática | CRISP-DM | TDSP | KDD | Avaliação |
|---|---|---|---|---|
| Entendimento do negócio antes dos dados | Business Understanding | Business Understanding | (pré-seleção) | **Lacuna** |
| Objetivos e critérios de sucesso definidos | Business Understanding | Business Understanding | — | **Lacuna** |
| Entendimento e perfil dos dados | Data Understanding | Data Acquisition & Understanding | Seleção | **Atendida** |
| Preparação reprodutível | Data Preparation | Data Acquisition | Pré-processamento e transformação | **Atendida** |
| Modelagem orientada à pergunta | Modeling | Modeling | Mineração | **Parcial** (Gold sem perguntas validadas; ML avaliado e descartado com critério) |
| Avaliação contra objetivos de negócio | Evaluation | Customer Acceptance | Interpretação e avaliação | **Lacuna** |
| Implantação e aceite do cliente | Deployment | Deployment, Customer Acceptance | — | **Lacuna** |
| Versionamento, revisão e colaboração | — | Ênfase forte | — | **Parcial** (PRs revisados; 3 branches paradas; documentação fora do repositório) |
| Documentação de decisões | Relatórios por fase | Charter, relatórios | — | **Parcial** (rica, mas dispersa entre repositório, pasta do projeto e memória) |
| Iteração entre fases | Previsto | Previsto | Previsto | Possível: os ativos atuais permitem voltar à Fase 1 sem perda |

**Riscos:** produzir Gold e dashboards que não respondem ao que o negócio quer; apresentar à CESIC KPIs inviáveis (CMV %); retrabalho na Gold depois da validação das perguntas.

---

## E. Plano de recuperação metodológica (proposta)

| Prio. | Fase | Atividade | Dependência | Entregável | Responsável (proposto) | Critério de conclusão | Validação humana |
|---|---|---|---|---|---|---|---|
| 1 | 0 | Validar este diagnóstico | — | Diagnóstico aprovado | Well | Well aprova ou corrige | Well |
| 2 | 1 | Roteiro de entrevista e lista de perguntas ao negócio (inclui P01–P07 e faturamento) | 1 | Roteiro de levantamento | Well (Claude apoia) | Roteiro revisado pelo Gustavo | Gustavo |
| 3 | 1 | Documento de entendimento do negócio (processos, interessados, problema, decisões) | 2 + respostas | Doc. de entendimento | Well + Gustavo | Problema central validado | CESIC / Gustavo |
| 4 | 2 | Matriz de perguntas de negócio (7 elementos), partindo do PEA, sem descartá-lo | 3 | Matriz de perguntas | Equipe | Pergunta principal validada | CESIC / Gustavo |
| 5 | 3 | Catálogo de indicadores com ficha técnica (15 campos), partindo dos 4 KPIs da CESIC e das propostas existentes | 4 | Catálogo de indicadores | Equipe | Cada indicador com ficha e status (aprovado / candidato / inviável) | CESIC |
| 6 | 4 | Matriz de adequação: pergunta × indicador × fonte × campo × lacuna | 5 | Matriz de adequação | Well (DA-1) | Toda pergunta com fonte ou lacuna declarada | Well |
| 7 | 5–6 | Plano de adequação técnica: o que dos ativos atende, corrigir, complementar ou dispensar (Silver, Gate, Gold, PRs #21/#22, schema) | 6 | Plano de adequação | Well + donos das issues | Plano aprovado pela equipe | Equipe |
| 8 | 7+ | Retomar EDA, Gold e BI restritos às perguntas aprovadas | 7 | Conforme plano | Conforme issues | Conforme plano | Equipe |

**Riscos do plano:** demora da CESIC nas respostas (mitigação: seguir com hipóteses marcadas como tal); o prazo do projeto integrador pode não comportar todas as fases (mitigação: priorizar a pergunta principal); divergência com a ordem já combinada para a Gold.

---

## F. Relatório final consolidado

### F.1 Fatos comprovados (hoje)
1. `main` parada em 65ca2f9 (08/12); 3 branches do Well aguardam incorporação.
2. Os 5 CSVs do repositório batem com o manifesto SHA-256 (5/5).
3. Gate: 94 ocorrências (36/49/9); os 36 erros são CHAVE_ORFA.
4. Existem 4 KPIs formais da CESIC; CMV % e margem exigem faturamento, que não existe nos CSVs.
5. Existem perguntas analíticas (PEA e DOCX v2), sem os elementos de decisão e sem validação.

### F.2 Informações documentadas (não reconferidas hoje)
Banco operacional com 91 + 91 registros e `analytics` vazio (13/12); suíte do star schema aprovada no banco de teste; dicionário 74/74; nenhuma variável-alvo de regressão viável; 3 indicadores propostos em 14/12.

### F.3 Hipóteses
- A forte associação entre fator de correção e desvio de CMV pode ser artefato do gerador sintético.
- O foco em "custo de desperdício" é a necessidade central do negócio (vem de orientação verbal, não documentada no repositório).

### F.4 Lacunas
Problema central formal, decisões, usuários, processos, faturamento, metas de desperdício, P01–P07, critério de sucesso do integrador, estado atual dos PRs e issues no GitHub, estado atual do banco.

### F.5 Recomendações
1. Não iniciar nova frente técnica (Gold, Power BI, Gate no pipeline) até concluir as fases 1–3.
2. Reaproveitar o PEA como ponto de partida da Fase 2, não descartá-lo.
3. Tirar CMV % e margem da lista de KPIs viáveis até existir faturamento, e dizer isso à CESIC.
4. Levar o resto-ingesta g/PAX como primeiro candidato a KPI (fórmula e meta da CESIC, dados disponíveis).
5. Versionar este diagnóstico e o documento metodológico no repositório quando a equipe aprovar (proposta de caminho abaixo).

### F.6 Decisões que dependem do Well
Ver resumo executivo, item 9.

**Proposta de caminho no repositório (sem commit):** `projeto_fenix_gastrocore/documentacao/metodologia/FENIX_GASTROCORE_REORIENTACAO_METODOLOGICA.md` e `.../documentacao/metodologia/diagnostico_reorientacao_2026-12-15.md`, numa branch própria (ex.: `docs/reorientacao-metodologica`) e por PR revisado.

---

## Resumo executivo

| # | Item | Situação |
|---|---|---|
| 1 | Documento metodológico | Incorporado sem alteração em `documentacao_referencia/FENIX_GASTROCORE_REORIENTACAO_METODOLOGICA.md` (SHA-256 igual ao enviado: 07027f5d…). Não havia documento equivalente. |
| 2 | Instruções do projeto | Texto completo em `documentacao_referencia/instrucoes_projeto_atualizadas.md`: preserva as seções 1–8 e acrescenta 9–13 (itens 3.1–3.5). Não há CLAUDE.md nem AGENTS.md no repositório nem na pasta. A aplicação nas instruções do Claude é feita pelo coordenador, após sua aprovação. |
| 3 | Objetivo inicial | Memória criada (`objetivo_do_projeto.md`) e texto para colar manualmente em `documentacao_referencia/objetivo_inicial_atualizado.md` (o campo não é editável por ferramenta). |
| 4 | Diagnóstico metodológico | Fases 5–6 fortes; fases 1–3 fracas ou parciais e feitas depois da engenharia; EDA e Gold fora de ordem; fases 9, 10 e 12 não iniciadas. |
| 5 | Diagnóstico técnico | Bronze/Silver íntegras e idempotentes; `analytics` vazio (13/12); 3 branches sem merge; P04 bloqueia Gate e Gold. Banco e GitHub API não acessíveis hoje. |
| 6 | Diagnóstico analítico | 13 perguntas documentadas (PEA + DOCX, com sobreposição), nenhuma validada; 4 KPIs formais da CESIC, 2 inviáveis por falta de faturamento; resto-ingesta é o candidato mais sólido. |
| 7 | Lacunas e riscos | Problema central e decisões não formalizados; faturamento ausente; P01–P07; risco de Gold e BI sem pergunta. |
| 8 | Plano recomendado | Validar diagnóstico → entendimento do negócio → matriz de perguntas → catálogo de indicadores → matriz de adequação → plano técnico → retomar Gold/BI. |
| 9 | Decisões do Well | (a) aprovar o diagnóstico; (b) aprovar o texto das instruções; (c) colar o objetivo atualizado; (d) congelar novas frentes técnicas até a Fase 3; (e) quem leva as perguntas à CESIC e quando; (f) se e quando versionar os documentos no repositório. |
