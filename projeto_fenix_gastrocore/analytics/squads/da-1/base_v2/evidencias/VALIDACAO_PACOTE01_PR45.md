# Validacao tecnica - Pacote 01 / PR #45

Data: 28/12/2026
Projeto: Fenix GastroCore - Sprint 3
Ambiente: PostgreSQL 16 isolado
Container: fenix-pacote01-teste

## Objetivo

Preservar as tabelas Silver v2 e suas dependencias
durante a recarga transacional.

## Resultados comprovados

| Tabela | Bronze | Silver | Duplicidades |
|---|---:|---:|---:|
| filiais_pe | 5 | 5 | 0 |
| consumo_cmv | 8644 | 8640 | 4 |
| desperdicio_rdc216 | 4864 | 4860 | 4 |
| processamento_proteinas | 438 | 436 | 2 |
| requisicoes_compras | 438 | 436 | 2 |
| cardapios_faturamento | 2162 | 2160 | 2 |
| estoque_lotes | 130 | 130 | 0 |
| termometria_rdc216 | 4143 | 4140 | 3 |
| Total | 20824 | 20807 | 17 |

- Falhas de conversao: 0.
- Objetos preservados: 14/14.
- Resultados de aceite aprovados: 26/26.
- Divergencias de conteudo: 0.
- Comparacao bidirecional por EXCEPT ALL.
- Identidades das tabelas e views preservadas.

## Views verificadas

- analytics.vw_curva_abc
- analytics.vw_curva_abc_divergencias
- analytics.vw_previsao_sazonal
- analytics.vw_estoque_utilizavel
- analytics.vw_depara_insumos
- analytics.vw_previsao_estoque_integrada

## Impressoes digitais da Silver

| Tabela | Impressao |
|---|---|
| cardapios_faturamento | 232fbcae01c2e08126fd5c0d3783b9b3 |
| consumo_cmv | c6f5ed632046e11a56afe7dd22b6b674 |
| desperdicio_rdc216 | 61c6860b4ba84b7a5157fc3a8e684815 |
| estoque_lotes | f73a02e3b616cc2c38904d9103b4581a |
| filiais_pe | 9524670e04f5cc51b90a7b4706a2a72d |
| processamento_proteinas | 2f1bf45cecd500ef3b68d78bb080c88e |
| requisicoes_compras | 4194f89d1416843a91d12e9644e4786a |
| termometria_rdc216 | 02b67654bb3b0c28565875e0ff8beb0c |

## Quality Gate

- ERRO: 36.
- ALERTA: 49.
- INFO: 12.
- Total: 97.
- Impressao: e5d887a641433c81e4689098c53d0c5f.
- Codigo de saida observado: 3.

A mensagem GATE V2 REPROVADO foi emitida
apos a persistencia das ocorrencias.

A reprovacao de qualidade esperada nao representa
falha tecnica da recarga.

## Indicadores analiticos reproduzidos

- CMV realizado: R$ 7.587.670,86.
- Curva ABC: 6 insumos A, 4 B e 2 C.
- Divergencias ABC: 3.
- Grupos sazonais: 420.
- Integracao provisoria: 70 grupos.
- Equivalencias pendentes: 105 grupos.
- Sem correspondencia: 245 grupos.
- Saldo candidato integrado: 2036 kg.

O saldo de estoque nao deve ser somado
entre os dias da semana.

## Integridade dos arquivos

SHA-256 do SQL no fechamento documental:

7a6d6cedd1412abc11be059464ab60dc5b1e67af9b6e34ced6fa1831e60a07d9

SHA-256 do guia no fechamento documental:

17e502932c229c2ae0baa683deb2dd1a98f95f324525e7ef16b24fb70d6e7267

## Limitacoes

- Comparacao operacional desconsidera _processed_at.
- Comparacao integral entre duas execucoes corrigidas.
- Testes de aceite conferidos pelos resultados exibidos.
- Idempotencia individual das views ainda pendente.
- P06 resolvida internamente quanto a fonte.
- Equivalencias de arroz e feijao provisorias.
- Banco oficial nao recebeu a correcao.
- Homologacao CESIC pendente.

## Parecer

Aprovado tecnicamente no escopo do Pacote 01,
em ambiente controlado.

Este documento consolida os resultados dos testes
anteriores e nao representa uma nova execucao.
