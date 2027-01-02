# Gold v2 | Guia de continuidade

A equipe pode revisar os SQL e usar as evidências sem executar cargas. As cinco tabelas já existem no ambiente de referência. Não execute os instaladores nessa base.

## Linhagem e granularidade

| Objeto analytics | Fonte | Grão e chave |
|---|---|---|
| dim_unidade | silver_v2.filiais_pe | Uma filial por id_filial, unidade_sk estável |
| dim_tempo | Datas das sete fontes operacionais Silver | Um dia por data, tempo_sk em AAAAMMDD |
| fato_cmv | consumo_cmv | Dia, unidade e insumo |
| fato_desperdicio | desperdicio_rdc216 | Origem e ID do descarte |
| fato_termometria | termometria_rdc216 | Origem e ID da aferição |

As três fatos referenciam unidade_sk e tempo_sk. O calendário considera consumo, cardápios, descartes, aferições, processamento, requisições e recebimentos. O calendário do PBIP cobre anos completos. Preserve Calendario e filiais_pe e seus filtros por data e id_filial. Não importe cópias das fatos.

| View de consumo | Uso |
|---|---|
| vw_cmv_desvio | Desvio por grupo. Para consolidar, dividir o desvio em reais pelo orçamento positivo. |
| vw_rdc216_desperdicio | Filial, dia, turno e descarte. Somar pesos e PAX elegíveis antes de dividir. Custos ausentes permanecem nulos. |
| vw_rdc216_termometria | Uma aferição. Usar conformes sobre elegíveis. Avaliação provisória com dados sintéticos, sem certificação sanitária. |
| vw_anomalias_zscore | [S3-07](S3_07_ANOMALIAS_ZSCORE_V2.md) agrega referências estatísticas às observações. |

A Curva ABC global e suas divergências dependem do consumo Silver. A S3-07 também usa proteínas Silver diretamente. Agendar o consumo analítico somente após confirmar a consistência das duas camadas.

## Arquivos e ordem de uso

1. Em ambiente novo e autorizado com a base histórica compatível, usar a Bronze, Silver, Gate e seis views do Pacote 03 já presentes no PR #45. Consultar o README da base. Os scripts em [sql/gold_v2](../sql/gold_v2/) preservam as proteções e as referências fixas do lote de instalação.
2. Somente para essa instalação inicial, a ordem é 01 (dimensões e fatos), 02 (CMV), 03 (desperdício), 04 (termometria). Usar psql -X -v ON_ERROR_STOP=1 em sessões separadas. Conferir os logs originais em [evidencias](../evidencias/). A instalação histórica pode recusar outra população. Nunca remover as proteções para forçar reexecução.
3. A S3-07 depende de 01 a 03 e de silver_v2.processamento_proteinas. Os [scripts da S3-07](S3_07_ANOMALIAS_ZSCORE_V2.md) incluem verificações específicas do snapshot de 01/01/2027. O arquivo consolidado de regressão não foi executado separadamente. Não há autorização de reinstalação.
4. Para tabelas existentes, consultar a [rotina manual](../manutencao_gold_v2/README.md). Ela mantém as cinco tabelas e não executa os instaladores. O laboratório usa PostgreSQL isolado. A [simulação anterior](../evidencias/SIMULACAO_GOLD_V2.md) terminou em ROLLBACK. Não houve necessidade de aplicar.

## Dependência de atualização

O script original 05_silver_v2.sql usa remoção e recriação de tabelas. Views que dependem diretamente da Silver podem impedir essa operação. Antes de uma nova carga, resolver a estratégia de preservação das dependências em ambiente isolado. Não usar CASCADE. Não automatizar run_all.sh nem acionar o pipeline modular antigo contra a Gold v2. Nenhuma automação recorrente foi confirmada.

## Evidências e limite de uso

A [execução em laboratório](../manutencao_gold_v2/resultado_testes.txt) foi aprovada com dados sintéticos. A [simulação controlada](../evidencias/SIMULACAO_GOLD_V2.md) de 02/01/2027 reconciliou 12.785 registros nas cinco tabelas. Nenhuma inclusão ou atualização foi indicada. O ROLLBACK preservou os cinco hashes SHA-256. O modo aplicar não foi executado no banco vigente. O acionamento é manual e reproduzível, ainda sem integração ao pipeline Silver.

Os registros originais de [instalação](../evidencias/evidencia_instalacao.txt), [CMV](../evidencias/evidencia_vw_cmv_desvio.txt), [desperdício](../evidencias/evidencia_vw_rdc216_desperdicio.txt) e [termometria](../evidencias/evidencia_vw_rdc216_termometria.txt) documentam a base histórica. Os volumes podem mudar em cargas futuras.
