-- Acceptance check for the TimescaleDB instance (E0.4). Run by check.sh with ON_ERROR_STOP;
-- any RAISE EXCEPTION makes psql exit non-zero and shows the message.
DO $$
BEGIN
  IF (SELECT count(*) FROM pg_database WHERE datname IN ('ticks', 'marketdata')) <> 2 THEN
    RAISE EXCEPTION 'databases ticks and marketdata must both exist';
  END IF;

  IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'marketdata_reader') THEN
    RAISE EXCEPTION 'role marketdata_reader does not exist';
  END IF;

  IF NOT has_database_privilege('marketdata_reader', 'ticks', 'CONNECT') THEN
    RAISE EXCEPTION 'role marketdata_reader cannot CONNECT to database ticks';
  END IF;
END
$$;
