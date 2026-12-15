# FENIX GASTROCORE

## Documento de Reorientação Metodológica e Adequação aos Padrões Profissionais de Análise de Dados

**Documento de orientação técnica para Claude IA / Claude Code**\
**Versão:** 1.0\
**Finalidade:** Reorientação metodológica, diagnóstico do projeto e
adequação ao ciclo profissional de projetos de dados.\
**Referenciais:** CRISP-DM, Microsoft TDSP, KDD e, quando pertinente,
NIST AI Risk Management Framework.

------------------------------------------------------------------------

## 1. Contexto e motivação

O projeto Fenix GastroCore foi iniciado com foco na construção da
infraestrutura de dados, organização das bases, tratamento de arquivos
CSV e estruturação das camadas Bronze e Silver em PostgreSQL.

Embora essas atividades sejam tecnicamente relevantes, foi identificada
uma deficiência na sequência metodológica: o projeto avançou na
preparação e engenharia dos dados antes que estivessem suficientemente
definidos:

-   O problema de negócio que precisa ser resolvido.
-   A pergunta principal que orientará a análise.
-   As decisões que deverão ser apoiadas pelos dados.
-   Os indicadores e KPIs necessários.
-   As fórmulas e os critérios de cálculo.
-   A linha de base e as metas de desempenho.
-   As hipóteses que deverão ser investigadas.
-   Os resultados esperados pelo negócio.

Isso cria o risco de desenvolver uma estrutura técnica sem finalidade
analítica e decisória suficientemente estabelecida.

**A necessidade atual não é descartar o trabalho realizado, mas
reorientar metodologicamente o projeto, preservando os ativos técnicos
existentes e estabelecendo uma conexão clara entre negócio, dados,
indicadores, análises e resultados.**

## 2. Objetivo da reorientação

Reestruturar o direcionamento metodológico do Fenix GastroCore para que
o projeto siga um processo profissional de Engenharia e Análise de
Dados, fundamentado em referenciais reconhecidos.

A lógica orientadora será:

1.  Compreender o negócio e seus processos.
2.  Identificar problemas e necessidades dos responsáveis pelo negócio.
3.  Formular perguntas de negócio.
4.  Definir objetivos analíticos.
5.  Identificar e especificar indicadores e KPIs.
6.  Avaliar a disponibilidade e a qualidade dos dados.
7.  Preparar e integrar as fontes necessárias.
8.  Realizar análises exploratórias e estatísticas.
9.  Investigar fatores associados aos problemas identificados.
10. Produzir diagnósticos e recomendações fundamentadas.
11. Desenvolver soluções analíticas adequadas.
12. Monitorar os resultados e avaliar a efetividade das soluções.

O resultado esperado é transformar o projeto em uma iniciativa orientada
à geração de conhecimento e apoio à tomada de decisão, e não somente à
movimentação e ao tratamento de dados.

## 3. Referenciais metodológicos

Os referenciais abaixo são complementares. Não se deve afirmar que o
Fenix GastroCore está certificado ou formalmente validado por eles. A
proposta é adotar suas práticas como fundamentação metodológica.

### 3.1. CRISP-DM --- Referencial principal

Cross-Industry Standard Process for Data Mining.

É a principal referência para organizar o ciclo de vida do projeto. Suas
seis fases são:

1.  Business Understanding --- Entendimento do negócio.
2.  Data Understanding --- Entendimento dos dados.
3.  Data Preparation --- Preparação dos dados.
4.  Modeling --- Modelagem.
5.  Evaluation --- Avaliação.
6.  Deployment --- Implantação.

O CRISP-DM permite execução iterativa, retornos entre fases e adaptação
conforme o objetivo do projeto.

Referência:
https://www.ibm.com/docs/en/spss-modeler/saas?topic=dm-crisp-help-overview

### 3.2. Microsoft TDSP --- Organização e operacionalização

Team Data Science Process.

Complementa o CRISP-DM com práticas de organização do trabalho,
documentação, versionamento, colaboração e implantação de soluções
analíticas.

Etapas principais:

-   Business Understanding.
-   Data Acquisition and Understanding.
-   Modeling.
-   Deployment.
-   Customer Acceptance.

Referência:
https://github.com/Azure/Microsoft-TDSP/blob/master/Docs/lifecycle-detail.md

### 3.3. KDD --- Descoberta de conhecimento

Knowledge Discovery in Databases.

Contribui para organizar o processo de descoberta de conhecimento a
partir dos dados. Suas etapas incluem:

-   Seleção dos dados.
-   Pré-processamento.
-   Transformação.
-   Mineração de dados.
-   Interpretação e avaliação dos resultados.

O KDD reforça que a mineração de dados é apenas uma parte do processo de
descoberta de conhecimento.

Referência acadêmica:

Fayyad, U.; Piatetsky-Shapiro, G.; Smyth, P. (1996). *From Data Mining
to Knowledge Discovery in Databases*. AI Magazine.\
https://cdn.aaai.org/KDD/1996/KDD96-014.pdf

### 3.4. NIST AI RMF --- Governança de IA

Aplicável especialmente caso o projeto evolua para utilização de modelos
preditivos, algoritmos de IA ou sistemas inteligentes.

Suas quatro funções são:

-   Govern.
-   Map.
-   Measure.
-   Manage.

Referência: https://www.nist.gov/itl/ai-risk-management-framework

O NIST AI RMF não precisa ser aplicado integralmente a todo projeto
analítico convencional. Sua adoção deve ser proporcional aos riscos e à
presença de componentes de IA.

## 4. Diagnóstico inicial do Fenix GastroCore

Antes de qualquer alteração, é necessário realizar um diagnóstico do
estado atual.

### 4.1. Infraestrutura e ativos existentes

Considerar como contexto inicial, sujeito a confirmação no ambiente:

  Componente            Situação conhecida
  --------------------- --------------------------------------------
  Ambiente              WSL Ubuntu 24.04
  Container             `fenix-gastrocore-db`
  Banco                 `gastrocore`
  Banco de dados        PostgreSQL 16
  Execução              Docker e Docker Compose
  Schemas               `bronze`, `silver`, `analytics` e `public`
  Fontes CSV            Cinco conjuntos de dados
  Versionamento         Git e GitHub
  Camadas trabalhadas   Bronze e Silver

### 4.2. Fontes de dados existentes

Quantitativos informados durante a preparação inicial dos arquivos:

  Conjunto de dados             Registros informados
  --------------------------- ----------------------
  `consumo_cmv`                                   20
  `desperdicio_rdc216`                            30
  `filiais_pe`                                     5
  `processamento_proteinas`                       18
  `requisicoes_compras`                           18
  **Total**                                   **91**

Esses números devem ser confrontados com as contagens efetivamente
existentes nos arquivos e no banco.

Os conjuntos sugerem possíveis domínios de análise:

-   Consumo e custo de mercadorias vendidas (CMV).
-   Desperdício e conformidade operacional.
-   Unidades e filiais.
-   Processamento de proteínas.
-   Requisições e compras.

Esses domínios são possibilidades de investigação. Não representam
problemas de negócio confirmados nem indicadores aprovados.

### 4.3. Situação que precisa ser verificada

Antes de prosseguir, realizar auditoria técnica e documental para
identificar:

-   Estado real das tabelas Bronze e Silver.
-   Quantidade efetiva de registros.
-   Estrutura e tipos das colunas.
-   Relacionamentos e chaves.
-   Integridade dos dados.
-   Transformações já realizadas.
-   Regras de tratamento aplicadas.
-   Existência e funcionamento dos pipelines.
-   Estado da camada analytics.
-   Pendências de documentação.
-   Histórico de commits e alterações.
-   Entregas realizadas pelos demais integrantes da equipe.

Não presumir que uma atividade está concluída apenas porque existem
scripts ou tabelas correspondentes.

## 5. Nova sequência metodológica do projeto

A sequência abaixo é uma arquitetura operacional proposta. Deve ser
adaptada ao escopo real, sem perder o princípio de começar pelo negócio
e validar as evidências.

### Fase 0 --- Diagnóstico e recuperação do contexto

**Objetivo:** conhecer o estado real do projeto antes de propor
modificações.

Atividades:

-   Auditar a documentação.
-   Inspecionar o repositório.
-   Verificar o histórico Git.
-   Inventariar scripts e arquivos.
-   Verificar a infraestrutura.
-   Inspecionar schemas e tabelas.
-   Identificar entregas concluídas e pendências.
-   Identificar responsabilidades da equipe.

**Entregável:** relatório de diagnóstico técnico e metodológico.\
**Critério de saída:** situação atual documentada, com evidências e
pendências identificadas.

### Fase 1 --- Entendimento do negócio (Business Understanding)

**Esta deverá ser a primeira fase efetiva da reorientação analítica.**

**Objetivo:** compreender o funcionamento do negócio e identificar as
necessidades que justificam o projeto.

Investigar:

-   Qual é o negócio e como funciona sua operação?
-   Quais são os principais processos operacionais?
-   Quais problemas os responsáveis enfrentam?
-   Quais decisões precisam melhorar?
-   Quais são os objetivos estratégicos?
-   Quais processos geram os dados disponíveis?
-   Quem são os usuários das informações?
-   Quais resultados são esperados?

Não presumir respostas com base somente nos nomes das tabelas. Buscar
informações com os responsáveis pelo negócio, documentação fornecida e
evidências disponíveis.

**Entregáveis:**

-   Documento de entendimento do negócio.
-   Mapeamento dos processos.
-   Identificação dos interessados.
-   Problemas e oportunidades identificados.
-   Objetivos preliminares do projeto.

**Critério de saída:** problema e contexto compreendidos e validados
pelos responsáveis apropriados.

### Fase 2 --- Formulação das perguntas de negócio

**Objetivo:** transformar necessidades do negócio em perguntas que
possam ser respondidas com dados.

Exemplos de perguntas que poderão ser investigadas, caso sejam
confirmadas pelos responsáveis:

-   Qual é o comportamento do CMV nas unidades?
-   Quais fatores estão associados ao desperdício?
-   Existem diferenças operacionais relevantes entre filiais?
-   Há divergências entre requisições e consumo?
-   Como avaliar a eficiência do processamento de proteínas?
-   Existem oportunidades de redução de custos?

Essas perguntas são exemplos exploratórios, não conclusões sobre o
negócio.

Para cada pergunta, registrar:

  Elemento    Definição
  ----------- --------------------------------------
  Pergunta    O que precisamos descobrir?
  Motivação   Por que isso importa?
  Decisão     Qual decisão será apoiada?
  População   Sobre quais registros ou unidades?
  Período     Qual intervalo será analisado?
  Dados       Quais fontes são necessárias?
  Resultado   Qual resposta será considerada útil?

**Entregável:** matriz de perguntas de negócio.\
**Critério de saída:** perguntas relevantes, claras e passíveis de
investigação.

### Fase 3 --- Definição dos indicadores e KPIs

**Objetivo:** estabelecer como os problemas e resultados serão medidos.

Diferenciar:

-   **Indicador:** medida utilizada para acompanhar determinado
    fenômeno.
-   **KPI:** indicador-chave diretamente relacionado a um objetivo
    estratégico ou operacional.

Para cada indicador, criar uma ficha técnica contendo:

1.  Nome.
2.  Objetivo.
3.  Justificativa.
4.  Fórmula matemática.
5.  Numerador.
6.  Denominador.
7.  Unidade de medida.
8.  Granularidade.
9.  Periodicidade.
10. Fonte de dados.
11. Linha de base.
12. Meta.
13. Responsável.
14. Regras de cálculo.
15. Limitações.

Não inventar fórmulas, metas ou valores de referência.

Exemplos de indicadores candidatos, sujeitos à validação do negócio:

  Domínio         Indicador candidato
  --------------- ----------------------------------------
  CMV             Percentual de CMV
  Desperdício     Taxa de desperdício
  Compras         Tempo de atendimento de requisições
  Processamento   Rendimento do processamento
  Operação        Indicadores comparativos entre filiais

A disponibilidade de dados para calcular cada indicador deverá ser
verificada antes de sua aprovação.

**Entregável:** catálogo de indicadores e KPIs.\
**Critério de saída:** indicadores definidos, documentados e aprovados
pelos responsáveis.

### Fase 4 --- Avaliação das fontes de dados

**Objetivo:** verificar se as informações disponíveis são suficientes
para responder às perguntas formuladas.

Atividades:

-   Identificar fontes internas e externas.
-   Mapear tabelas e campos.
-   Identificar granularidade.
-   Avaliar períodos disponíveis.
-   Identificar chaves de relacionamento.
-   Avaliar cobertura dos dados.
-   Verificar necessidade de novas fontes.

**Entregável:** inventário e matriz de adequação das fontes.\
**Critério de saída:** fontes disponíveis e lacunas documentadas.

### Fase 5 --- Perfilamento e qualidade dos dados

Avaliar:

-   Completude.
-   Unicidade.
-   Validade.
-   Consistência.
-   Exatidão.
-   Atualidade.
-   Integridade referencial.
-   Representatividade.
-   Possíveis vieses.

Também investigar valores ausentes, duplicidades, anomalias,
inconsistências e problemas de integração.

**Entregável:** relatório de qualidade dos dados.\
**Critério de saída:** problemas conhecidos, classificados e
documentados.

### Fase 6 --- Engenharia e preparação dos dados

**Objetivo:** preparar os dados necessários para as análises.

Atividades:

-   Extração.
-   Padronização.
-   Limpeza.
-   Conversão de tipos.
-   Tratamento de ausências.
-   Integração.
-   Deduplicação.
-   Validação de regras.
-   Testes de integridade.
-   Documentação das transformações.

Preservar a separação entre Bronze, Silver e Gold/Analytics conforme a
arquitetura efetivamente aprovada.

**Entregável:** bases preparadas e documentação técnica.\
**Critério de saída:** dados adequados às perguntas e indicadores
definidos.

### Fase 7 --- Análise exploratória (EDA)

Investigar:

-   Estatística descritiva.
-   Distribuições.
-   Frequências.
-   Tendências.
-   Comparações.
-   Variações.
-   Anomalias.
-   Padrões temporais.
-   Diferenças entre unidades.
-   Relações entre variáveis.

Separar rigorosamente:

-   Volume absoluto.
-   Proporção.
-   Taxa.
-   Associação.
-   Hipótese.
-   Evidência.
-   Limitação.

Não confundir associação com causalidade.

**Entregável:** relatório de Análise Exploratória de Dados.\
**Critério de saída:** perguntas exploratórias respondidas e achados
documentados.

### Fase 8 --- Análises estatísticas e avançadas

Aplicar métodos conforme a natureza do problema:

-   Estatística descritiva e inferencial.
-   Correlação.
-   Testes de hipóteses.
-   Intervalos de confiança.
-   Análise de variância.
-   Regressão.
-   Séries temporais.
-   Segmentação.
-   Classificação.
-   Previsão.
-   Otimização.

Não aplicar técnicas complexas apenas para demonstrar sofisticação
técnica.

Considerar tamanho da amostra, pressupostos estatísticos e qualidade dos
dados. Com os 91 registros inicialmente informados, por exemplo, é
necessário avaliar cuidadosamente a viabilidade de análises inferenciais
ou modelos preditivos. Não presumir que a quantidade disponível seja
suficiente.

**Entregável:** relatório de análise estatística e evidências.

### Fase 9 --- Validação analítica

Verificar:

-   Correção dos cálculos.
-   Consistência dos resultados.
-   Adequação dos métodos.
-   Robustez das conclusões.
-   Reprodutibilidade.
-   Limitações.
-   Possíveis vieses.
-   Coerência com o contexto do negócio.

**Entregável:** relatório de validação analítica.\
**Critério de saída:** resultados tecnicamente verificáveis e conclusões
sustentadas.

### Fase 10 --- Diagnóstico e proposição de soluções

**Objetivo:** transformar os achados em recomendações aplicáveis.

Para cada problema:

-   Descrever o achado.
-   Apresentar as evidências.
-   Identificar possíveis fatores associados.
-   Apresentar limitações.
-   Propor alternativas.
-   Comparar custos e benefícios.
-   Avaliar viabilidade.
-   Recomendar a alternativa mais adequada.

**Entregável:** relatório de diagnóstico e recomendações.

### Fase 11 --- Implementação

**Objetivo:** transformar a solução aprovada em uma entrega operacional.

Possíveis entregas:

-   Modelos analíticos.
-   Camada Gold.
-   Views e consultas SQL.
-   Dashboards.
-   Relatórios automatizados.
-   APIs.
-   Sistemas de apoio à decisão.
-   Modelos preditivos, quando justificados.

**Entregável:** solução implementada e documentada.

### Fase 12 --- Monitoramento e avaliação

**Objetivo:** verificar se a solução produziu melhoria real.

Acompanhar:

-   Indicadores de resultado.
-   Linha de base.
-   Metas.
-   Evolução temporal.
-   Responsáveis.
-   Periodicidade.
-   Alertas.
-   Resultados alcançados.
-   Necessidade de ajustes.

**Entregável:** plano de monitoramento e avaliação de resultados.

## 6. Controles transversais obrigatórios

Durante todas as fases, observar três dimensões.

### 6.1. Governança

-   LGPD.
-   Segurança.
-   Controle de acesso.
-   Responsabilidades.
-   Ética.
-   Gestão de riscos.
-   Documentação de decisões.

### 6.2. Garantia da qualidade

-   Testes de dados.
-   Validação de cálculos.
-   Testes de integração.
-   Revisão de código.
-   Critérios de aprovação.
-   Verificação das entregas.

### 6.3. Rastreabilidade e reprodutibilidade

-   Versionamento Git.
-   Registro de transformações.
-   Scripts reproduzíveis.
-   Controle de dependências.
-   Documentação técnica.
-   Histórico de execução.
-   Evidências das análises.

## 7. Diretrizes para a reorientação do projeto

A reorientação deve preservar o trabalho já realizado.

Não se deve presumir que a engenharia de dados existente esteja errada
apenas porque a sequência metodológica foi inadequada.

É necessário avaliar o que pode ser aproveitado, corrigido ou
complementado.

Adotar os seguintes princípios:

1.  Não descartar ativos técnicos sem justificativa.
2.  Não criar indicadores sem fundamentação de negócio.
3.  Não formular conclusões sem evidências.
4.  Não criar dashboards antes de conhecer as decisões que deverão
    apoiar.
5.  Não aplicar Machine Learning sem necessidade demonstrada.
6.  Não alterar estruturas do banco sem análise de impacto.
7.  Não confundir preparação de dados com conclusão de um projeto
    analítico.
8.  Não declarar uma etapa concluída sem evidências de validação.
9.  Não assumir que os dados disponíveis representam todo o universo do
    negócio.
10. Não transformar hipóteses em fatos.

## 8. Instruções operacionais para Claude IA / Claude Code

Esta seção estabelece o comportamento esperado do assistente durante a
reorientação.

### 8.1. Primeira atividade: diagnóstico, não execução

Antes de modificar arquivos, scripts, banco de dados ou infraestrutura:

-   Leia a documentação existente.
-   Inspecione a organização do projeto.
-   Verifique os arquivos de configuração.
-   Analise o histórico Git.
-   Inspecione os schemas e as tabelas.
-   Verifique os pipelines existentes.
-   Identifique as pendências.

Produza um diagnóstico fundamentado em evidências.

Não execute alterações técnicas durante essa primeira avaliação.

### 8.2. Segunda atividade: reconstrução do entendimento do negócio

Depois do diagnóstico técnico:

-   Identifique quais informações de negócio estão documentadas.
-   Identifique o que não está documentado.
-   Separe fatos de hipóteses.
-   Identifique quais perguntas precisam ser respondidas pelos
    responsáveis do GastroCore.
-   Apresente uma proposta de entendimento do negócio para validação.

Não invente informações sobre o funcionamento da empresa.

### 8.3. Terceira atividade: formulação analítica

Somente depois de compreender e validar o contexto do negócio:

-   Formular o problema central.
-   Definir a pergunta principal.
-   Definir perguntas secundárias.
-   Estabelecer objetivos analíticos.
-   Propor indicadores e KPIs.
-   Identificar dados necessários.
-   Verificar a viabilidade de cálculo.
-   Estabelecer critérios de sucesso.

As propostas deverão ser submetidas à validação antes de serem
consideradas definitivas.

### 8.4. Quarta atividade: avaliação dos ativos existentes

Comparar a arquitetura técnica existente com as necessidades analíticas
identificadas.

Avaliar:

-   O que já atende ao projeto.
-   O que precisa ser corrigido.
-   O que precisa ser complementado.
-   O que não é necessário.
-   Quais entregas precisam ser planejadas.

Evitar retrabalho e mudanças arquiteturais sem justificativa.

### 8.5. Quinta atividade: plano de adequação

Produzir um plano de trabalho contendo:

-   Atividade.
-   Justificativa.
-   Prioridade.
-   Dependência.
-   Responsável.
-   Resultado esperado.
-   Critério de conclusão.
-   Impacto técnico.

Executar as mudanças somente após aprovação do plano correspondente.

## 9. Protocolo de segurança e preservação

As seguintes restrições devem ser respeitadas:

-   Não executar `git reset`.
-   Não executar `git clean`.
-   Não executar `git restore` de forma indiscriminada.
-   Não executar `git push` sem autorização.
-   Não executar `git pull` ou sincronizações que possam alterar o
    estado de trabalho sem avaliação e autorização.
-   Não recriar o banco PostgreSQL.
-   Não excluir ou recriar schemas.
-   Não apagar tabelas.
-   Não reimportar CSVs indiscriminadamente.
-   Não modificar o volume Docker existente.
-   Não sobrescrever arquivos de documentação.
-   Não alterar entregas de outros integrantes sem autorização.
-   Não assumir automaticamente Issues atribuídas a outros integrantes.

Qualquer ação que possa provocar perda de dados, sobrescrita ou conflito
deverá ser previamente analisada e autorizada.

### 9.1. Respeito às responsabilidades da equipe

O trabalho do usuário está concentrado na Sprint 2, envolvendo
infraestrutura, Bronze e Silver.

Não assumir as Issues #8, #17 e #18, que não fazem parte de sua
responsabilidade.

Não presumir que as entregas dos demais integrantes estejam concluídas
ou disponíveis para integração.

## 10. Critérios de aceitação da reorientação

A reorientação metodológica será considerada concluída quando houver:

1.  Diagnóstico técnico do estado atual.
2.  Entendimento documentado do negócio.
3.  Problema central identificado.
4.  Pergunta principal validada.
5.  Objetivos analíticos estabelecidos.
6.  Catálogo de indicadores e KPIs fundamentado.
7.  Fontes de dados relacionadas aos indicadores.
8.  Avaliação da qualidade e das limitações das fontes.
9.  Plano de adequação técnica.
10. Fluxo de trabalho com responsabilidades e critérios de aprovação.

A conclusão dessa etapa não significa que todo o projeto de dados esteja
pronto. Significa que o projeto passou a ter uma direção metodológica
fundamentada para orientar as próximas entregas.

## 11. Primeira solicitação ao Claude Code

Com base neste documento, executar inicialmente apenas o diagnóstico
metodológico e técnico do Fenix GastroCore.

**Não realizar alterações técnicas no projeto nesta primeira etapa.**

Entregar um relatório estruturado com:

### A. Diagnóstico metodológico

-   Quais fases foram executadas?
-   Quais fases foram ignoradas ou executadas fora de ordem?
-   Quais problemas decorreram dessa sequência?
-   Quais informações de negócio estão documentadas?

### B. Diagnóstico técnico

-   Estado da infraestrutura.
-   Estado do PostgreSQL.
-   Estado das camadas Bronze e Silver.
-   Situação da camada analytics.
-   Estado dos scripts e pipelines.
-   Integridade e qualidade das bases.
-   Pendências e riscos técnicos.

### C. Diagnóstico analítico

-   Quais perguntas de negócio estão documentadas?
-   Quais indicadores existem?
-   Quais KPIs estão formalmente definidos?
-   Quais indicadores poderiam ser investigados?
-   Quais informações ainda precisam ser obtidas junto aos responsáveis
    pelo negócio?

### D. Avaliação de conformidade

Comparar a situação atual com os princípios do CRISP-DM, TDSP e KDD.

Identificar lacunas, sem atribuir conformidade formal ou certificação.

### E. Plano de recuperação metodológica

Propor uma sequência de atividades para reorientar o projeto,
preservando os ativos técnicos existentes.

### F. Recomendações

Apresentar prioridades, riscos, dependências e decisões que precisam de
validação humana.

Ao concluir, aguardar autorização para iniciar a próxima fase.

## 12. Diretriz final

O Fenix GastroCore deverá ser tratado como um projeto de dados orientado
ao negócio, no qual a infraestrutura e a engenharia de dados são meios
para viabilizar análises confiáveis e apoiar decisões.

A prioridade não é produzir mais código, mais tabelas ou mais
dashboards.

A prioridade é compreender o problema, estabelecer o que precisa ser
medido, verificar se os dados permitem responder às perguntas e
construir soluções tecnicamente justificadas.

> **Primeiro compreendemos o negócio. Depois definimos o problema,
> formulamos as perguntas, estabelecemos os indicadores, avaliamos os
> dados e só então escolhemos as técnicas e tecnologias necessárias para
> produzir conhecimento e apoiar decisões.**

------------------------------------------------------------------------

**Fim do documento.**
