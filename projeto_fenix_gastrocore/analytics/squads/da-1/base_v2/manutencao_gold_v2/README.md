# Fênix GastroCore | Manutenção Gold v2

## Operação manual no WSL

A rotina usa Docker e psql do contêiner PostgreSQL. Execute no diretório deste arquivo. Não há agendamento automático. O instalador original permanece separado. Nunca use laboratorio.sql como instalador.

1. Aguarde a confirmação da carga completa Silver v2 e do respectivo controle de qualidade. Evite outra carga Silver até o fim da aplicação. Verifique o destino e a disponibilidade de backup. A conta precisa de acesso aos schemas, leitura e bloqueio SHARE nas fontes, TEMP no banco e leitura, INSERT, UPDATE e bloqueio nas cinco tabelas Gold.
2. Em uma janela autorizada, simule. A simulação exercita a escrita em transação com reversão. Não é uma consulta somente leitura.

```bash
bash executar.sh simular fenix-gastrocore-db gastrocore gastrocore
```

3. Confira banco, executor, alterações por tabela, GOLD_V2_SIMULACAO_OK e psql_rc=0. Se a Silver mudou desde a simulação, repita. Após autorização de aplicação, execute uma única vez.

```bash
bash executar.sh aplicar fenix-gastrocore-db gastrocore gastrocore
```

4. Exija GOLD_V2_COMMIT_OK e psql_rc=0 antes de liberar o consumo. Guarde o log indicado pelo executor. A pasta padrão é ~/.local/state/fenix_gold_v2 no WSL, configurável por GOLD_LOG_DIR. Proteja os logs, que podem incluir detalhes de erro. Cada execução abre sessão própria e registra horários UTC, alvo, operador do banco, linhas alteradas e resultado. Não há tabela de controle permanente.

## Controles e recuperação

- O SQL usa comandos psql e assume sessão nova sem transação externa. Sem parâmetro aplicar, simula. ON_ERROR_STOP encerra o cliente em erro e o PostgreSQL reverte a transação não confirmada ao fechar a conexão. Se a conexão cair durante COMMIT, trate o resultado como indeterminado e confira o estado antes de repetir.
- O bloqueio SHARE ROW EXCLUSIVE NOWAIT em ordem fixa precede a leitura do maior unidade_sk. Não há espera por outro escritor Gold. Em conflito, aguarde e simule novamente. As fontes ficam em SHARE até o fim, bloqueando alterações Silver durante a leitura. Consultas comuns continuam permitidas. Limites de 10 segundos para espera por bloqueio e 120 segundos por comando.
- Identidade de unidade por id_filial. Uma nova filial recebe chave acima do máximo. O calendário mantém datas anteriores, preenche lacunas, preserva feriado e considera as sete fontes do instalador. Cada fato usa sua PK original. As cinco projeções temporárias desaparecem ao encerrar a sessão. ON CONFLICT só atualiza linhas distintas. EXCEPT ALL em ambos os sentidos compara cada projeção e destino, incluindo nulos, além da conferência de cobertura das fontes.
- O arquivo Fenix_base_v2_cesic/sql/05_silver_v2.sql reconstrói as tabelas Silver e deduplica linhas idênticas. Não define tombstones ou autorização de exclusão. A rotina não exclui linhas Gold. Filial ou chave de fato desaparecida, redução de linhas em um grupo CMV, ID de consumo nulo ou repetido, ou referência ausente impedem a publicação. Em erro, investigue a entrega Silver, inclusive reclassificações de grupo, antes de autorizar uma reconciliação. Não contorne as proteções.
- O CMV agregado não armazena os IDs individuais anteriores. Substituições dentro de um mesmo grupo sem redução de contagem não são distinguíveis de correções. A sincronização reflete a agregação atual. A rotina não comprova sozinha que uma entrega Silver está completa.
- Fontes de referência no WSL: ~/fenix_gold_v2/instalacao_bz0ozj/01_instalar_gold_v2.sql e padrão de UPSERT de ~/revisao_gold/pacote/gold_modular/database/gold/. Nenhum deles é executado pelo sincronizador.

## Testes isolados

```bash
bash testar.sh
```

Exige imagem postgres:16 local. O teste cria um contêiner próprio sem rede ou volumes de dados existentes, usa tmpfs, carrega apenas dados sintéticos e encerra o contêiner ao sair. A definição de laboratório reproduz as projeções e restrições das seções 2 a 6 do instalador. Os erros de redução de grupo, dimensão ausente e concorrência são intencionais. O teste compara conteúdo e xmin de todas as linhas antes e depois. Saída capturada em resultado_testes.txt.
