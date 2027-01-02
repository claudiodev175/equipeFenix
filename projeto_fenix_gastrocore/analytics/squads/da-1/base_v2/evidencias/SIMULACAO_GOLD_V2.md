# Simulação controlada de 02/01/2027

Evidência preservada da execução anterior. O [log da sessão 19888](simulacao_gold_v2.log.txt) registra o modo simular, o ROLLBACK e o retorno 0. As cinco projeções tiveram zero inserções ou alterações. Não houve aplicação definitiva.

A comparação anterior retornou igualdade completa antes e depois. Cada linha inclui o nome da tabela, a quantidade e o SHA-256 da concatenação em ordem de conteúdo das linhas JSONB com xmin. Abaixo, os valores comuns às duas leituras. Os hashes incluem a versão transacional local e não servem de referência para outra instância.

```text
dim_unidade|5|11cf4573242845c6e09f4e734c9d41c54e2709c179a8c200d2cde5d53e64980c
dim_tempo|180|df5312f7eb2084dfa00b0cf143e5af9f26535affa84ef2962e760442a37d9b4a
fato_cmv|3600|2fc1a984162493752481ded8e5ef1c8e4c999f6708035f608884d29a7e6dc753
fato_desperdicio|4860|43d42a4a7fdac6c639636eb816e35ac09643fdcdd5e440349c73848f3c1d7cef
fato_termometria|4140|41911e596338285c5ae1fd61968915c53e1f6a2042d8115a05960a685d9a14e4
```

A Silver conferiu com os registros distintos da Bronze no momento da simulação. O resultado não substitui nova simulação quando mudar a origem.
