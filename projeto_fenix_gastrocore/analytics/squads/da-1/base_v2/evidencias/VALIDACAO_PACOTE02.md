# Validacao tecnica - Pacote 02

Data: 28/12/2026

## Objetivo

Garantir a instalacao idempotente das seis views DA1,
padronizar os testes de aceite e distinguir a reprovacao
esperada do Quality Gate de falhas inesperadas de SQL.

## Rastreabilidade

- PR 45: 3729431d91e66e558c8271984e5ff4859350c977
- PR 46: ec8a24dc502dfdcf6e60c03558546085b38f47ed
- PR 47: 07400eb37d43ffdbc845f96622081e22e574c4e0
- Branch: fix/s3-idempotencia-aceite-v2
- PostgreSQL 16 em container isolado.
- Container: fenix-pacote02-teste.
- Banco oficial nao utilizado nos testes.

## Resultados comprovados

| Verificacao | Resultado |
|---|---|
| Bronze v2 | 20824 registros |
| Silver v2 | 20807 registros |
| Duplicidades exatas removidas | 17 |
| Falhas de conversao | 0 |
| Primeira instalacao | 13/13 testes |
| Segunda instalacao | 13/13 testes |
| Views preservadas | 6/6 |
| Divergencias nas views | 0 |
| Ocorrencias do Gate | 97 |
| Divergencias de negocio no Gate | 0 |
| Teste negativo do instalador | Reprovacao detectada |
| Rollback das seis views | Confirmado |
| Erro SQL inesperado no Gate | Rejeitado |

## Views validadas

- analytics.vw_curva_abc
- analytics.vw_curva_abc_divergencias
- analytics.vw_previsao_sazonal
- analytics.vw_estoque_utilizavel
- analytics.vw_depara_insumos
- analytics.vw_previsao_estoque_integrada

As duas instalacoes preservaram OIDs, definicoes,
comentarios e conteudo integral das seis views.

A comparacao de dados utilizou EXCEPT ALL bidirecional,
preservando a multiplicidade dos registros.

## Testes de aceite

- teste_curva_abc
- teste_divergencias
- teste_previsao
- teste_medias
- teste_estoque
- grao_previsao
- previsao_preservada
- depara
- cobertura
- saldo_sem_duplicacao
- escopo
- saldo_por_filial
- lote_EST_0038

Todos os 13 testes retornaram true nas duas instalacoes.

## Quality Gate

- ERRO: 36
- ALERTA: 49
- INFO: 12
- Total: 97

A reprovacao de qualidade esperada foi identificada
corretamente nas duas execucoes.

A comparacao inicial apresentou divergencias exclusivamente
na coluna executado_em, cujo default e now().

A comparacao integral dos sete campos de negocio apresentou
zero divergencias.

O timestamp executado_em foi excluido somente da comparacao
de regressao, permanecendo preservado na tabela original.

O executor do Gate e especifico para a base v2 auditada.
A aprovacao da regressao nao representa aprovacao da
qualidade dos dados.

## Testes negativos

Uma copia temporaria do executor completo recebeu uma
falha controlada em teste_curva_abc.

O executor retornou codigo 3 e a mensagem:

ACEITE REPROVADO: total=13, falhas=1, testes=teste_curva_abc

O rollback preservou OIDs, definicoes, comentarios
e conteudo integral das seis views.

Uma copia temporaria do Gate recebeu uma consulta a uma
coluna inexistente. O executor rejeitou a falha inesperada.

As 97 ocorrencias originais permaneceram preservadas.

## Indicadores preservados

- CMV realizado: R$ 7.587.670,86.
- ABC: 6 insumos A, 4 B e 2 C.
- Divergencias ABC: 3 lancamentos.
- Previsao: 420 grupos e 3596 observacoes validas.
- Estoque: 130 lotes, dos quais 119 utilizaveis.
- Saldo utilizavel: 5425 KG, 695,20 UN e 60,30 GL.
- Integracao provisoria: 70 grupos.
- Saldo integrado sem repeticao semanal: 2036 KG.

## Limitacoes e pendencias

- Base sintetica e periodo historico limitado.
- Equivalencias entre consumo e estoque provisorias.
- Saldo de estoque nao aditivo por dia da semana.
- P06 tecnicamente encaminhada, sem homologacao CESIC.
- Issue 32: validacao restrita as seis views DA1.
- Issue 33: documentacao e modelagem no Pacote 03.
- Aprovacao tecnica interna nao equivale a homologacao.

## Parecer

A03, A04, A05, A07, A08, A10 e A11 validados
no ambiente isolado e no escopo descrito.

Publicacao e merge devem respeitar as dependencias
entre os PRs 45, 46 e 47.
