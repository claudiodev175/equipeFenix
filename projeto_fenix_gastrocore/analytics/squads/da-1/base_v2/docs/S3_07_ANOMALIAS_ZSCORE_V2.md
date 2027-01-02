# FÊNIX GASTROCORE — S3-07 | ANOMALIAS Z-SCORE V2

**Registro técnico de encerramento da integração local**
**Data de referência:** 01/01/2027 (America/Fortaleza)
**Prazo interno:** 05/01/2027
**Issue:** [#30 — S3-07 · vw_anomalias_zscore (Z > +2 SD)](https://github.com/claudiodev175/equipeFenix/issues/30)
**Situação:** implementação PostgreSQL e integração Power BI validadas localmente; homologação CESIC pendente.
**Branch de trabalho:** `feat/da1-base-v2-cesic` — repositório `claudiodev175/equipeFenix`.
**Referência remota consultada na abertura da atividade:** `58c367b`. Este documento não comprova novo commit ou merge.

Arquivos de referência do snapshot de 01/01/2027: [instalador](../sql/vw_anomalias_zscore.sql) e [regressão](../sql/test_vw_anomalias_zscore.sql). O teste consolidado não foi executado como arquivo independente.

## 1. Objetivo e requisitos

Implementar a detecção estatística unilateral de valores elevados em três métricas: desvio percentual do CMV, resto-ingesta por comensal servido (g/PAX) e perda percentual de proteínas. A Issue #30 exige média e desvio-padrão por grupo, sinalização de Z > +2, N mínimo, identificação de amostra insuficiente e conferência manual do cálculo. A referência da Issue à base anterior (grupos pequenos) é um diagnóstico histórico, não uma contagem de aceite da base v2.

## 2. Fontes, granularidade e decisões estatísticas

| Métrica | Fonte | Observação / agrupamento de referência | Grupos | N válido por grupo |
|---|---|---|---:|---:|
| CMV | `analytics.vw_cmv_desvio` | Registro da fato CMV Gold v2; categoria + insumo, referência compartilhada entre filiais | 12 | 300 |
| Resto-ingesta | `analytics.vw_rdc216_desperdicio` | Registro agregado por data, filial, turno e tipo de descarte; somente Resto Ingesta (Descarte Prato); filial + turno | 12 | 178–180 |
| Perda de proteínas | `silver_v2.processamento_proteinas` | Registro de processamento, preservando data/filial/turno/lote quando disponível; tipo + nome de proteína, referência compartilhada entre filiais | 11 | 37–41 |
| **Total** | | | **35** | |

A view anterior `analytics.vw_ind06_perda_proteina` foi preservada: utiliza Silver v1, agrega por unidade e calcula excedente sobre perda, não o percentual requerido. A nova métrica de proteínas é calculada a partir da Silver v2, com associação às dimensões SQL por data e id da filial. O agrupamento de referência não modifica a granularidade da observação. Não há deduplicação adicional da fonte na view.

### Fórmulas e elegibilidade

- CMV: `100 × (realizado − orçado) / orçado`, conforme a view Gold existente; orçamento não positivo ou realizado ausente gera nulo.
- Resto-ingesta: `1.000 × peso em kg / PAX servido`, reutilizando o cálculo e a elegibilidade já implementados na Gold v2. Não se soma PAX repetido; são excluídos cálculos com peso, turno ou denominador incompatíveis.
- Proteínas: `100 × perda_total_kg / peso_bruto_kg`, somente quando `peso_bruto_kg > 0` e `0 ≤ perda_total_kg ≤ peso_bruto_kg`. A fórmula é coerente com a regra G08 do Data Quality Gate v2 (não utiliza o indicador de excedente sobre perda). O presente aceite não implica resolução de todas as ocorrências do Gate, nem afirma comparação com todos os percentuais originalmente informados.
- A elegibilidade estatística exige valor não nulo, chave de grupo e chaves dimensionais SQL preenchidas. Registros inelegíveis permanecem na view.

| Parâmetro | Implementação |
|---|---|
| Referência | Histórico disponível de cada grupo no momento da avaliação, incluindo a própria observação; início/fim calculados por grupo |
| Média e desvio-padrão | `AVG(valor_observado)` e `STDDEV_SAMP(valor_observado)` |
| N mínimo | 30 observações válidas por grupo |
| Z-Score | `(valor_observado − media_grupo) / dp_grupo` |
| Classificação | Unilateral superior, estritamente `Z > 2`; sem arredondamento prévio |
| Sem variabilidade | Desvio-padrão nulo ou zero: não avaliar |
| Amostra insuficiente | N < 30: não avaliar |
| Alerta booleano | TRUE para anomalia, FALSE para observado avaliado dentro do limite, NULL para não avaliado |

N = 30, o desvio-padrão amostral e os agrupamentos foram definidos como decisões técnicas locais, fundamentadas no perfil da base, não como exigências expressas da CESIC. Os 35 grupos apresentam N suficiente e desvio-padrão não nulo/positivo na base atual. A regra `AMOSTRA_INSUFICIENTE` está implementada, mas não foi exercitada por grupo real deste snapshot; se necessário para homologação, testar essa ramificação com dados controlados, em ambiente isolado. Não se presume normalidade nem se interpreta a taxa como probabilidade de falha. A referência é retrospectiva, não um mecanismo preditivo sem vazamento temporal. Alertas Z não equivalem a violação dos limites operacionais de CMV, perdas ou conformidade sanitária.

## 3. Implementação PostgreSQL e aceite local

- Banco `gastrocore`, PostgreSQL 16, contêiner `fenix-gastrocore-db`.
- Objeto: `analytics.vw_anomalias_zscore` (26 colunas).
- `CREATE VIEW` executado com sucesso; testes automáticos de contagem/classificação aprovados; `COMMIT` confirmado na sessão.
- Implementação preserva views, tabelas e indicadores anteriores. Os arquivos anexos são artefatos portáveis para versionamento posterior — o script de instalação não deve ser reexecutado onde a view já existe.

### Contagens reconciliadas (PostgreSQL e Power BI)

| Métrica | Total | DP preenchido (Power BI) | Avaliados | Anomalias | Dentro do limite | Não avaliados | Taxa sobre avaliados |
|---|---:|---:|---:|---:|---:|---:|---:|
| CMV | 3.600 | 3.600 | 3.600 | 59 | 3.541 | 0 | 1,638889% |
| Perda de proteínas | 436 | 436 | 432 | 20 | 412 | 4 | 4,629630% |
| Resto-ingesta | 2.158 | 2.158 | 2.152 | 35 | 2.117 | 6 | 1,626394% |
| **Total** | **6.194** | **6.194** | **6.184** | **114** | **6.070** | **10** | **1,843467%** |

- 99,838553% das observações são avaliadas; 10 são `OBSERVACAO_INVALIDA` (4 proteínas, 6 resto-ingesta). Não são classificadas como dentro do limite.
- As 114 anomalias são observações analíticas, não necessariamente 114 ocorrências operacionais únicas ou eventos independentes; as métricas têm granularidades diferentes.
- A taxa geral usa 114/6.184; não é média aritmética das taxas das três métricas.

### Conferência manual do Z-Score

| Métrica e grupo | Filial | Data | N | Valor | Média | DP | Z SQL | Z recalculado (6 casas) |
|---|---:|---|---:|---:|---:|---:|---:|---:|
| CMV / Hortifruti, Tomate Longa Vida | 1 | 02/08/2026 | 300 | 16,866353 | 8,870858 | 3,247515 | 2,462035 | 2,462035 |
| Proteínas / SUINA, Costela Suina Congelada | 1 | 25/08/2026 | 38 | 41,429587 | 22,904909 | 6,932067 | 2,672317 | 2,672317 |
| Resto-ingesta / filial 1, Almoco | 1 | 22/09/2026 | 178 | 107,784774 | 33,044646 | 16,007073 | 4,669194 | 4,669194 |

As três amostras foram classificadas corretamente como `ANOMALIA_Z`. O recálculo de `(valor − média)/DP` com os valores publicados confirmou as seis casas exibidas: valida a aritmética e classificação; não constitui reestimação independente da média e DP sobre a fonte original inteira.

## 4. Integração Power BI (PBIP/TMDL)

Projeto ativo: `Fenix_PowerBI_Gold_v2\fenix_modelo_base_v2_pacote03.pbip`.
Projeto original protegido: `Fenix_PowerBI`.
Tabela importada: `vw_anomalias_zscore`.

### Correção do conector

Foi observado `[DataSource.Error] Numeric value does not fit in a System.Decimal` em `dp_grupo` e `zscore`. Corrigiu-se exclusivamente a projeção SQL de importação por `CAST(... AS double precision)` nos cinco valores estatísticos (`valor_observado`, `media_grupo`, `dp_grupo`, `limite_z`, `zscore`). Não houve alteração da view, do cálculo ou da classificação no banco. O tipo de destino é Número decimal (`type number`), e não Conversor de Moedas. A representação é aproximada (ponto flutuante); o status e alerta originais do PostgreSQL são a referência oficial. Nulos legítimos foram preservados e a importação completa foi reconciliada.

### Relacionamentos confirmados por DAX

| Tabela fato / coluna | Dimensão / coluna | Cardinalidade | Estado | Filtro |
|---|---|---|---|---|
| `vw_anomalias_zscore[id_filial]` | `filiais_pe[id_filial]` | Muitos → um | Ativo | Único, dimensão → fato |
| `vw_anomalias_zscore[data_referencia]` | `Calendario[Date]` | Muitos → um | Ativo | Único, dimensão → fato |

Foi excluído o relacionamento automático inativo com `vw_curva_abc_divergencias` por `turno`. Não foram criadas novas dimensões nem relações entre fatos. Não foi criada relação com `vw_depara_insumos`, pois `nome_item` possui semântica distinta entre CMV e proteínas. O período ou filial filtrados selecionam observações, sem recalcular a referência estatística histórica.

### Proteção e medidas

Configuração Não resumir concluída conforme confirmação do operador nas 11 colunas: `tempo_sk`, `unidade_sk`, `id_filial`, `linhas_origem`, `n_grupo`, `n_minimo`, `valor_observado`, `media_grupo`, `dp_grupo`, `limite_z`, `zscore`. Ocultação confirmada pelo operador em `tempo_sk`, `unidade_sk`, `id_filial`, `grupo_chave`. Não resumir é uma proteção de agregação implícita, não bloqueio de DAX explícito. Não utilizar agregação ou formatação percentual indiscriminada nos valores observados de unidades heterogêneas.

Seis medidas incorporadas em `_Medidas`, verificadas por `INFO.VIEW.MEASURES()` e pela consulta final com referências a medidas persistidas (sem `DEFINE`):

| Medida | Valor geral | Regra |
|---|---:|---|
| ZScore Total Observações | 6.194 | Contagem das linhas |
| ZScore Avaliados | 6.184 | Contagem de Z não nulo |
| ZScore Anomalias | 114 | Alerta TRUE, preservando filtros |
| ZScore Dentro do Limite | 6.070 | Status `DENTRO_LIMITE_Z`, preservando filtros |
| ZScore Não Avaliados | 10 | Total − avaliados |
| ZScore Taxa de Anomalias | 1,843467% | Anomalias / avaliados; BLANK sem avaliados |

Formatação recomendada: cinco contagens inteiras; taxa em porcentagem com duas casas. Os totais globais anteriores do modelo não foram auditados novamente; a entrega acrescenta uma tabela com 26 colunas, dois relacionamentos válidos e seis medidas, conforme evidência específica.

### Validação final dos filtros

Consulta executada com `TREATAS` sobre as dimensões e métrica; comparou seis medidas com filtros diretos na fato, além do máximo de Z com a referência PostgreSQL. Tolerância Z < 0,000001 e tolerância da taxa < 10⁻¹².

| Métrica | Filial | Data | Total / avaliados | Anomalias | Dentro | Não avaliados | Taxa | Z máximo SQL arred. | Z máximo Power BI | Total/alertas direto | Resultado |
|---|---:|---|---:|---:|---:|---:|---:|---:|---:|---|---|
| CMV | 1 | 02/08/2026 | 4/4 | 1 | 3 | 0 | 25% | 2,462035 | 2,462035065106312 | 4/1 | APROVADO |
| PERDA_PROTEINA | 1 | 25/08/2026 | 1/1 | 1 | 0 | 0 | 100% | 2,672317 | 2,672316780775119 | 1/1 | APROVADO |
| RESTO_INGESTA | 1 | 22/09/2026 | 2/2 | 1 | 1 | 0 | 50% | 4,669194 | 4,669193900016448 | 2/1 | APROVADO |

As taxas desses recortes correspondem exclusivamente aos pequenos conjuntos filtrados e não são taxas da operação completa. Os três casos confirmam a propagação nos recortes testados; não constituem teste exaustivo de todos os filtros possíveis.

## 5. Encerramento, evidências e versionamento

| Critério | Situação |
|---|---|
| Implementação e aceite SQL da base v2 | APROVADO LOCALMENTE |
| Recalculo da amostra de três Z-Scores | APROVADO |
| Importação e reconciliação integral das contagens/status | APROVADO |
| Relacionamentos e configuração de seis medidas | APROVADO |
| Filtros combinados — três casos reais | 3/3 APROVADOS |
| Ramificação de amostra insuficiente | Implementada; sem grupo real insuficiente no snapshot |
| Proteções Não resumir e ocultação | Confirmadas pelo operador |
| Consolidação documental | Artefatos preparados; versionamento pendente |
| Homologação CESIC | PENDENTE |

**Parecer:** encerrada a implementação e integração técnica local de S3-07. Não declarar homologação da CESIC nem fechamento formal da Issue. Não reexecutar a instalação no banco atual.

Localização proposta no repositório, respeitando a estrutura existente:

- `projeto_fenix_gastrocore/analytics/squads/da-1/base_v2/sql/vw_anomalias_zscore.sql`
- `projeto_fenix_gastrocore/analytics/squads/da-1/base_v2/sql/test_vw_anomalias_zscore.sql`
- `projeto_fenix_gastrocore/analytics/squads/da-1/base_v2/docs/S3_07_ANOMALIAS_ZSCORE_V2.md`

Os scripts são uma reconstrução/documentalização da definição e testes a partir dos blocos e resultados da sessão; o arquivo consolidado de regressão é novo, destinado à reprodução futura, não foi executado novamente neste ambiente contra o banco do operador. Os testes efetivamente executados estão discriminados acima. As contagens fixas do teste pertencem ao snapshot validado, não devem ser utilizadas como metas de novos conjuntos de dados sem atualização justificada. Não foram realizados commit, push, merge, publicação nem alteração da Issue. A entrega formal da CESIC permanece por PR para a branch `staging` do seu repositório, após autorização e revisão da equipe.

### Pendências fora da frente S3-07

- R02 do Pacote 04: revisão pontual de agregação da Curva ABC em `cmv_total_reais` e `cmv_acumulado_reais`.
- Colunas não monetárias `tempo_sk` e `posicao` observadas com `Currency.Type` em outras consultas no mashup: registrar para revisão pontual, sem alteração durante S3-07.
- Atualização do dicionário de dados e matriz de conformidade na consolidação do pacote, sem repetir auditoria anterior.
- Próxima frente prevista: consolidação da arquitetura dimensional Gold v2 e dashboards, conforme prioridades do projeto e fluxo de autorização.

### Fontes consultadas e evidências

- [Issue #30](https://github.com/claudiodev175/equipeFenix/issues/30), consultada na abertura; sem comentários na ocasião.
- [Silver v2 — script](https://github.com/claudiodev175/equipeFenix/blob/58c367b/projeto_fenix_gastrocore/analytics/squads/da-1/base_v2/sql/05_silver_v2.sql) e [Gate v2](https://github.com/claudiodev175/equipeFenix/blob/58c367b/projeto_fenix_gastrocore/analytics/squads/da-1/base_v2/sql/07_gate_v2.sql).
- Definições locais das três views de referência, perfil dos oito agrupamentos, saída de instalação e amostra SQL, mensagem do provedor e mashup corrigido, reconciliação DAX (contagens), metadados de relacionamentos/medidas, confirmação do operador sobre proteções e tabela final de três filtros — resultados fornecidos na sessão de execução local.

---

## Anexo A — Consulta Power Query da importação compatível

Código aplicado somente à consulta `vw_anomalias_zscore` no projeto ativo. Os demais objetos permanecem preservados.

```powerquery
let
    Origem = PostgreSQL.Database(
        "localhost:5432",
        "gastrocore",
        [Query = "
            SELECT metrica, unidade_medida, tempo_sk, unidade_sk, id_filial,
                nome_filial, data_referencia, categoria, nome_item, turno, lote,
                linhas_origem,
                CAST(valor_observado AS double precision) AS valor_observado,
                nivel_grupo, grupo_chave, elegivel, n_grupo,
                CAST(media_grupo AS double precision) AS media_grupo,
                CAST(dp_grupo AS double precision) AS dp_grupo,
                inicio_referencia, fim_referencia, n_minimo,
                CAST(limite_z AS double precision) AS limite_z,
                CAST(zscore AS double precision) AS zscore,
                status_zscore, alerta_anomalia
            FROM analytics.vw_anomalias_zscore
        "]
    ),
    #"Tipos definidos" = Table.TransformColumnTypes(
        Origem,
        {
            {"metrica", type text}, {"unidade_medida", type text},
            {"tempo_sk", Int64.Type}, {"unidade_sk", Int64.Type},
            {"id_filial", Int64.Type}, {"nome_filial", type text},
            {"data_referencia", type date}, {"categoria", type text},
            {"nome_item", type text}, {"turno", type text}, {"lote", type text},
            {"linhas_origem", Int64.Type}, {"valor_observado", type number},
            {"nivel_grupo", type text}, {"grupo_chave", type text},
            {"elegivel", type logical}, {"n_grupo", Int64.Type},
            {"media_grupo", type number}, {"dp_grupo", type number},
            {"inicio_referencia", type date}, {"fim_referencia", type date},
            {"n_minimo", Int64.Type}, {"limite_z", type number},
            {"zscore", type number}, {"status_zscore", type text},
            {"alerta_anomalia", type logical}
        }
    )
in
    #"Tipos definidos"
```

## Anexo B — Definição e consulta de aceite das seis medidas

Para reprodução em modelo sem as medidas: executar e validar; incorporar por Atualizar modelo com alterações somente com autorização. No modelo já validado, não recriar medidas.

```dax
DEFINE
    MEASURE '_Medidas'[ZScore Total Observações] =
        COALESCE(COUNTROWS('vw_anomalias_zscore'), 0)
    MEASURE '_Medidas'[ZScore Avaliados] =
        COALESCE(COUNT('vw_anomalias_zscore'[zscore]), 0)
    MEASURE '_Medidas'[ZScore Anomalias] =
        COALESCE(CALCULATE([ZScore Total Observações],
            KEEPFILTERS('vw_anomalias_zscore'[alerta_anomalia] = TRUE())), 0)
    MEASURE '_Medidas'[ZScore Dentro do Limite] =
        COALESCE(CALCULATE([ZScore Total Observações],
            KEEPFILTERS('vw_anomalias_zscore'[status_zscore] = "DENTRO_LIMITE_Z")), 0)
    MEASURE '_Medidas'[ZScore Não Avaliados] =
        [ZScore Total Observações] - [ZScore Avaliados]
    MEASURE '_Medidas'[ZScore Taxa de Anomalias] =
        DIVIDE([ZScore Anomalias], [ZScore Avaliados])
EVALUATE
SUMMARIZECOLUMNS(
    ROLLUPADDISSUBTOTAL('vw_anomalias_zscore'[metrica], "Total_Geral"),
    "Total", [ZScore Total Observações],
    "Avaliados", [ZScore Avaliados],
    "Anomalias", [ZScore Anomalias],
    "Dentro_Limite", [ZScore Dentro do Limite],
    "Nao_Avaliados", [ZScore Não Avaliados],
    "Taxa_Anomalias", [ZScore Taxa de Anomalias]
)
ORDER BY [Total_Geral] ASC, 'vw_anomalias_zscore'[metrica]
```

## Anexo C — Consulta DAX final dos filtros (somente leitura)

```dax
EVALUATE
VAR Casos = UNION(
    ROW("Metrica_Teste", "CMV", "Filial_Teste", 1,
        "Data_Teste", DATE(2026, 8, 2), "Z_Max_SQL", 2.462035),
    ROW("Metrica_Teste", "PERDA_PROTEINA", "Filial_Teste", 1,
        "Data_Teste", DATE(2026, 8, 25), "Z_Max_SQL", 2.672317),
    ROW("Metrica_Teste", "RESTO_INGESTA", "Filial_Teste", 1,
        "Data_Teste", DATE(2026, 9, 22), "Z_Max_SQL", 4.669194)
)
RETURN
GENERATE(
    Casos,
    VAR _Metrica = [Metrica_Teste]
    VAR _Filial = [Filial_Teste]
    VAR _Data = [Data_Teste]
    VAR _ZSQL = [Z_Max_SQL]
    VAR _BaseDireta = FILTER(ALL('vw_anomalias_zscore'),
        'vw_anomalias_zscore'[metrica] = _Metrica &&
        'vw_anomalias_zscore'[id_filial] = _Filial &&
        'vw_anomalias_zscore'[data_referencia] = _Data)
    VAR _TotalDireto = COALESCE(COUNTROWS(_BaseDireta), 0)
    VAR _AvaliadosDireto = COALESCE(COUNTROWS(FILTER(_BaseDireta,
        NOT ISBLANK('vw_anomalias_zscore'[zscore]))), 0)
    VAR _AnomaliasDireto = COALESCE(COUNTROWS(FILTER(_BaseDireta,
        'vw_anomalias_zscore'[status_zscore] = "ANOMALIA_Z")), 0)
    VAR _DentroDireto = COALESCE(COUNTROWS(FILTER(_BaseDireta,
        'vw_anomalias_zscore'[status_zscore] = "DENTRO_LIMITE_Z")), 0)
    VAR _NaoAvaliadosDireto = _TotalDireto - _AvaliadosDireto
    VAR _TaxaDireta = DIVIDE(_AnomaliasDireto, _AvaliadosDireto)
    VAR _ResultadoDimensoes = CALCULATETABLE(
        ROW("Total_Dim", [ZScore Total Observações],
            "Avaliados_Dim", [ZScore Avaliados],
            "Anomalias_Dim", [ZScore Anomalias],
            "Dentro_Dim", [ZScore Dentro do Limite],
            "Nao_Avaliados_Dim", [ZScore Não Avaliados],
            "Taxa_Dim", [ZScore Taxa de Anomalias],
            "Z_Max_Dim", MAX('vw_anomalias_zscore'[zscore])),
        TREATAS({_Metrica}, 'vw_anomalias_zscore'[metrica]),
        TREATAS({_Filial}, 'filiais_pe'[id_filial]),
        TREATAS({_Data}, 'Calendario'[Date])
    )
    RETURN ADDCOLUMNS(
        _ResultadoDimensoes,
        "Total_Direto", _TotalDireto,
        "Anomalias_Direto", _AnomaliasDireto,
        "Resultado", IF(
            [Total_Dim] = _TotalDireto &&
            [Avaliados_Dim] = _AvaliadosDireto &&
            [Anomalias_Dim] = _AnomaliasDireto &&
            [Dentro_Dim] = _DentroDireto &&
            [Nao_Avaliados_Dim] = _NaoAvaliadosDireto &&
            ABS([Taxa_Dim] - _TaxaDireta) < 0.000000000001 &&
            ABS([Z_Max_Dim] - _ZSQL) < 0.000001 &&
            [Anomalias_Dim] >= 1,
            "APROVADO", "DIVERGENCIA")
    )
)
ORDER BY [Metrica_Teste]
```
