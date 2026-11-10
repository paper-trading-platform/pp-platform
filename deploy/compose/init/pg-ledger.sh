#!/bin/sh
set -eu

postgres_user=${POSTGRES_USER:-postgres}
postgres_db=${POSTGRES_DB:-postgres}

psql --username "$postgres_user" --dbname "$postgres_db" \
  --set=database_name="$LEDGER_DB_NAME" \
  --set=service_user="$LEDGER_DB_USER" \
  --set=service_password="$LEDGER_DB_PASSWORD" <<'SQL'
SELECT format('CREATE ROLE %I LOGIN PASSWORD %L', :'service_user', :'service_password')
WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = :'service_user') \gexec
SELECT format('CREATE DATABASE %I OWNER %I', :'database_name', :'service_user')
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = :'database_name') \gexec
SQL
