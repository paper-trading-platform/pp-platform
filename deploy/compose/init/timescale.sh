#!/bin/sh
set -eu

postgres_user=${POSTGRES_USER:-postgres}
postgres_db=${POSTGRES_DB:-postgres}

psql --username "$postgres_user" --dbname "$postgres_db" \
  --set=tickwriter_password="$TICKWRITER_DB_PASSWORD" \
  --set=marketdata_password="$MARKETDATA_DB_PASSWORD" \
  --set=reader_password="$MARKETDATA_READER_PASSWORD" <<'SQL'
CREATE EXTENSION IF NOT EXISTS timescaledb;
SELECT format('CREATE ROLE tickwriter LOGIN PASSWORD %L', :'tickwriter_password')
WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'tickwriter') \gexec
SELECT format('CREATE ROLE marketdata LOGIN PASSWORD %L', :'marketdata_password')
WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'marketdata') \gexec
SELECT format('CREATE ROLE marketdata_reader LOGIN PASSWORD %L', :'reader_password')
WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'marketdata_reader') \gexec
SELECT 'CREATE DATABASE ticks OWNER tickwriter'
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'ticks') \gexec
SELECT 'CREATE DATABASE marketdata OWNER marketdata'
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'marketdata') \gexec
GRANT CONNECT ON DATABASE ticks TO marketdata_reader;
SQL

psql --username "$postgres_user" --dbname ticks \
  --command "CREATE EXTENSION IF NOT EXISTS timescaledb"
psql --username "$postgres_user" --dbname marketdata \
  --command "CREATE EXTENSION IF NOT EXISTS timescaledb"
