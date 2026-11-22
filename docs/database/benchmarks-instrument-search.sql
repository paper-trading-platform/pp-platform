-- Instrument search (E4.1): what the trigram indexes buy. Run on an empty database of a PostgreSQL 17 / TimescaleDB container:
--   docker exec -i <container> psql -U postgres -d <empty db> -v ON_ERROR_STOP=1 < docs/database/benchmarks-instrument-search.sql
-- The table and indexes are the ones of market-data-api's migration `Initial` (the columns that matter for search).
\set ON_ERROR_STOP on
\pset pager off
CREATE EXTENSION IF NOT EXISTS pg_trgm;
CREATE TABLE instruments (
    symbol text PRIMARY KEY,
    name text NOT NULL,
    exchange text NOT NULL DEFAULT 'X',
    currency text NOT NULL DEFAULT 'USD',
    tick_size bigint NOT NULL DEFAULT 1000000,
    status text NOT NULL DEFAULT 'active',
    synthetic boolean NOT NULL DEFAULT true
);
-- 200,000 synthetic instruments: random 3 to 8 letter symbols, two-word names built from random words
INSERT INTO instruments (symbol, name)
SELECT DISTINCT ON (s) s, initcap(w1) || ' ' || w2 || ' / Tether'
FROM (
    SELECT upper(substr(md5(g::text), 1, 3 + (g % 6))) AS s,
           substr(md5((g * 7)::text), 1, 5 + (g % 4)) AS w1,
           substr(md5((g * 13)::text), 1, 6) AS w2
    FROM generate_series(1, 200000) g
) x;
INSERT INTO instruments (symbol, name) VALUES ('BTCUSDT', 'Bitcoin / Tether'), ('BTCBUSD', 'Bitcoin / Binance USD') ON CONFLICT DO NOTHING;
VACUUM ANALYZE instruments;
SELECT count(*) AS instruments FROM instruments;

\echo ===== WITHOUT the search indexes (only the primary key) =====
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF)
SELECT symbol, name FROM (
  SELECT *, CASE WHEN symbol = 'BTCUDST' THEN 0 WHEN symbol LIKE 'BTCUDST%' THEN 1 WHEN lower(name) LIKE 'btcudst%' THEN 2 ELSE 3 END AS rank
  FROM instruments
  WHERE symbol LIKE 'BTCUDST%' OR lower(name) LIKE 'btcudst%' OR symbol % 'BTCUDST' OR lower(name) % 'btcudst') r
ORDER BY rank, symbol LIMIT 51;

CREATE INDEX ix_instruments_symbol_trgm ON instruments USING gin (symbol gin_trgm_ops);
CREATE INDEX ix_instruments_name_trgm ON instruments USING gin (lower(name) gin_trgm_ops);
CREATE INDEX ix_instruments_symbol_prefix ON instruments (symbol text_pattern_ops);
ANALYZE instruments;

\echo ===== WITH the trigram indexes: typo search =====
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF)
SELECT symbol, name FROM (
  SELECT *, CASE WHEN symbol = 'BTCUDST' THEN 0 WHEN symbol LIKE 'BTCUDST%' THEN 1 WHEN lower(name) LIKE 'btcudst%' THEN 2 ELSE 3 END AS rank
  FROM instruments
  WHERE symbol LIKE 'BTCUDST%' OR lower(name) LIKE 'btcudst%' OR symbol % 'BTCUDST' OR lower(name) % 'btcudst') r
ORDER BY rank, symbol LIMIT 51;

\echo ===== WITH the indexes: prefix search "BTC" =====
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF)
SELECT symbol, name FROM (
  SELECT *, CASE WHEN symbol = 'BTC' THEN 0 WHEN symbol LIKE 'BTC%' THEN 1 WHEN lower(name) LIKE 'btc%' THEN 2 ELSE 3 END AS rank
  FROM instruments
  WHERE symbol LIKE 'BTC%' OR lower(name) LIKE 'btc%' OR symbol % 'BTC' OR lower(name) % 'btc') r
ORDER BY rank, symbol LIMIT 51;

\echo ===== two-letter prefix "BT": a trigram index cannot help, the btree does =====
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF)
SELECT symbol FROM instruments WHERE symbol LIKE 'BT%' ORDER BY symbol LIMIT 51;

\echo ===== index sizes =====
SELECT indexname, pg_size_pretty(pg_relation_size(quote_ident(indexname)::regclass)) AS size FROM pg_indexes WHERE tablename = 'instruments' ORDER BY 1;
