-- Fenix GastroCore
-- Inicialização dos schemas da arquitetura de dados.
-- Esta etapa não altera nem substitui o schema.sql v0.3.0.

CREATE SCHEMA IF NOT EXISTS bronze;
CREATE SCHEMA IF NOT EXISTS silver;
CREATE SCHEMA IF NOT EXISTS analytics;

COMMENT ON SCHEMA bronze IS
'Camada de ingestão e preservação dos dados de origem';

COMMENT ON SCHEMA silver IS
'Camada de dados tratados, tipados e validados';

COMMENT ON SCHEMA analytics IS
'Camada analítica e de disponibilização dos dados';
