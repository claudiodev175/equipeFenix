# Fenix GastroCore - Infraestrutura

## 1. Banco de dados

A infraestrutura utiliza PostgreSQL 16 via Docker Compose.

Serviço:
- Nome: fenix-gastrocore-db
- Banco: gastrocore
- Usuário local padrão: gastrocore
- Porta: 5432

A senha padrão do Compose é exclusiva para desenvolvimento local.
Para ambientes compartilhados, configure uma senha própria no arquivo .env.

## 2. Schemas

São criados automaticamente:

- bronze: ingestão dos dados de origem.
- silver: dados tratados e validados.
- analytics: camada analítica.

## 3. Inicialização

No terminal, na raiz do projeto:

```bash
docker compose up -d --wait db
```

Verificar o estado:

```bash
docker compose ps
```

Verificar os schemas:

```bash
docker compose exec db psql -U gastrocore -d gastrocore -c "\dn"
```

## 4. Pipeline

O arquivo run_all.sh foi preparado para executar, nesta ordem:

1. Bronze
2. Silver
3. Gold

Contrato inicial dos scripts:

- analytics/squads/da-1/python/bronze.py
- analytics/squads/da-1/python/silver.py
- analytics/squads/da-1/python/gold.py

Os scripts serão implementados nas respectivas demandas.
A execução completa falhará explicitamente enquanto algum deles estiver ausente.

Para executar no WSL ou Linux:

```bash
chmod +x run_all.sh
./run_all.sh
```

## 5. Persistência

Os dados do PostgreSQL ficam no volume Docker:

fenix_gastrocore_postgres_data

Parar o serviço sem remover os dados:

```bash
docker compose down
```

Não utilizar `docker compose down -v` sem autorização:
essa opção remove o volume e os dados persistidos.

## 6. Schema original

O arquivo schema.sql v0.3.0 permanece preservado.
Ele não é executado automaticamente nesta inicialização.

Sua evolução para v0.4.0 deverá ser controlada por migração versionada.