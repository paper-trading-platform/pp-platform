\set ON_ERROR_STOP on
\pset pager off
\echo ===== DATA =====
INSERT INTO accounts(id, cash_micro) SELECT gen_random_uuid(), 100000000000 FROM generate_series(1,200);

INSERT INTO orders(id, account_id, symbol, side, type, status, quantity, limit_price, reserved_micro, created_at, updated_at)
SELECT gen_random_uuid(), a.id, (ARRAY['BTCUSDT','ETHUSDT','BNBUSDT','SOLUSDT','XRPUSDT'])[1+(g%5)], 'buy',
       CASE WHEN g%100=0 THEN 'limit' ELSE 'market' END,
       CASE WHEN g%100=0 THEN 'open' ELSE 'filled' END,
       100000000,
       CASE WHEN g%100=0 THEN 6000000000000 END,
       CASE WHEN g%100=0 THEN 600000000 ELSE 0 END,
       now() - (g || ' minutes')::interval, now()
FROM accounts a, generate_series(1,2000) g;

INSERT INTO outbox(topic, key, payload, published_at)
SELECT 'order-events', 'acc-' || (g%200), '{"n":1}'::jsonb, now() FROM generate_series(1,1000000) g;
INSERT INTO outbox(topic, key, payload)
SELECT 'order-events', 'acc-' || (g%200), '{"n":1}'::jsonb FROM generate_series(1,200) g;

INSERT INTO ticks(symbol, ts, seq, price, qty, side)
SELECT s, TIMESTAMPTZ '2026-01-01 00:00:00+00' + (g * 432 || ' milliseconds')::interval, g,
       5000000000000 + ((g * 7919) % 100000) * 1000, 1 + (g % 50) * 1000000, 'buy'
FROM unnest(ARRAY['BTCUSDT','ETHUSDT','BNBUSDT','SOLUSDT','XRPUSDT']) s, generate_series(1::bigint,600000) g;
CALL refresh_bars(TIMESTAMPTZ '2026-01-01 00:00:00+00', TIMESTAMPTZ '2026-01-04 00:00:00+00');
VACUUM ANALYZE;
SELECT 'orders' t, count(*) FROM orders UNION ALL SELECT 'outbox', count(*) FROM outbox UNION ALL SELECT 'ticks', count(*) FROM ticks;

SELECT id AS acc FROM accounts LIMIT 1 \gset
SELECT created_at AS cur_ts, id AS cur_id FROM orders WHERE account_id = :'acc' ORDER BY created_at DESC, id DESC OFFSET 1000 LIMIT 1 \gset

\echo ===== E1 orders page: WITH ix_orders_account_cursor (run twice, second counts) =====
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF) SELECT id, symbol, side, status, created_at FROM orders WHERE account_id = :'acc' AND (created_at, id) < (:'cur_ts', :'cur_id') ORDER BY created_at DESC, id DESC LIMIT 20;
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF) SELECT id, symbol, side, status, created_at FROM orders WHERE account_id = :'acc' AND (created_at, id) < (:'cur_ts', :'cur_id') ORDER BY created_at DESC, id DESC LIMIT 20;
DROP INDEX ix_orders_account_cursor;
\echo ===== E1 orders page: WITHOUT the index =====
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF) SELECT id, symbol, side, status, created_at FROM orders WHERE account_id = :'acc' AND (created_at, id) < (:'cur_ts', :'cur_id') ORDER BY created_at DESC, id DESC LIMIT 20;
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF) SELECT id, symbol, side, status, created_at FROM orders WHERE account_id = :'acc' AND (created_at, id) < (:'cur_ts', :'cur_id') ORDER BY created_at DESC, id DESC LIMIT 20;
CREATE INDEX ix_orders_account_cursor ON orders (account_id, created_at DESC, id DESC);

\echo ===== E2 open limit orders of one symbol: WITH partial index =====
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF) SELECT id, account_id, side, quantity, limit_price FROM orders WHERE status = 'open' AND type = 'limit' AND symbol = 'BTCUSDT';
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF) SELECT id, account_id, side, quantity, limit_price FROM orders WHERE status = 'open' AND type = 'limit' AND symbol = 'BTCUSDT';
DROP INDEX ix_orders_open_limit_by_symbol;
\echo ===== E2 WITHOUT the partial index =====
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF) SELECT id, account_id, side, quantity, limit_price FROM orders WHERE status = 'open' AND type = 'limit' AND symbol = 'BTCUSDT';
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF) SELECT id, account_id, side, quantity, limit_price FROM orders WHERE status = 'open' AND type = 'limit' AND symbol = 'BTCUSDT';
CREATE INDEX ix_orders_open_limit_by_symbol ON orders (symbol) WHERE status = 'open' AND type = 'limit';
CREATE INDEX ix_orders_symbol_full ON orders (symbol);
\echo ===== E2 index sizes =====
SELECT indexname, pg_size_pretty(pg_relation_size(quote_ident(indexname)::regclass)) AS size FROM pg_indexes WHERE tablename = 'orders' AND indexname IN ('ix_orders_open_limit_by_symbol','ix_orders_symbol_full','ix_orders_account_cursor') ORDER BY 1;
DROP INDEX ix_orders_symbol_full;

\echo ===== E3 outbox relay batch: WITH partial index =====
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF) SELECT id, topic, key, payload FROM outbox WHERE published_at IS NULL ORDER BY id LIMIT 100 FOR UPDATE SKIP LOCKED;
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF) SELECT id, topic, key, payload FROM outbox WHERE published_at IS NULL ORDER BY id LIMIT 100 FOR UPDATE SKIP LOCKED;
DROP INDEX ix_outbox_unpublished;
\echo ===== E3 WITHOUT the partial index =====
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF) SELECT id, topic, key, payload FROM outbox WHERE published_at IS NULL ORDER BY id LIMIT 100 FOR UPDATE SKIP LOCKED;
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF) SELECT id, topic, key, payload FROM outbox WHERE published_at IS NULL ORDER BY id LIMIT 100 FOR UPDATE SKIP LOCKED;
CREATE INDEX ix_outbox_unpublished ON outbox (id) WHERE published_at IS NULL;
CREATE INDEX ix_outbox_full_tmp ON outbox (id, published_at);
\echo ===== E3 index sizes =====
SELECT indexname, pg_size_pretty(pg_relation_size(quote_ident(indexname)::regclass)) AS size FROM pg_indexes WHERE tablename = 'outbox' ORDER BY 1;
DROP INDEX ix_outbox_full_tmp;

\echo ===== E4 one day of 1-minute bars of one symbol: raw ticks =====
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF) SELECT time_bucket(INTERVAL '1 minute', ts) b, first(price, ts), max(price), min(price), last(price, ts), sum(qty) FROM ticks WHERE symbol = 'BTCUSDT' AND ts >= '2026-01-02' AND ts < '2026-01-03' GROUP BY 1 ORDER BY 1;
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF) SELECT time_bucket(INTERVAL '1 minute', ts) b, first(price, ts), max(price), min(price), last(price, ts), sum(qty) FROM ticks WHERE symbol = 'BTCUSDT' AND ts >= '2026-01-02' AND ts < '2026-01-03' GROUP BY 1 ORDER BY 1;
\echo ===== E4 the same from the continuous aggregate bars_1m =====
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF) SELECT bucket_start, open, high, low, close, volume FROM bars_1m WHERE symbol = 'BTCUSDT' AND bucket_start >= '2026-01-02' AND bucket_start < '2026-01-03' ORDER BY bucket_start;
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF) SELECT bucket_start, open, high, low, close, volume FROM bars_1m WHERE symbol = 'BTCUSDT' AND bucket_start >= '2026-01-02' AND bucket_start < '2026-01-03' ORDER BY bucket_start;
\echo ===== E4 three days of daily bars: raw ticks vs bars_1d =====
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF) SELECT time_bucket(INTERVAL '1 day', ts) b, max(price), min(price), sum(qty) FROM ticks WHERE symbol = 'BTCUSDT' GROUP BY 1 ORDER BY 1;
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF) SELECT bucket_start, high, low, volume FROM bars_1d WHERE symbol = 'BTCUSDT' ORDER BY bucket_start;
\echo ===== sizes =====
SELECT 'ticks' rel, pg_size_pretty(hypertable_size('ticks')) size;
\echo ===== E5 redundant indexes check (fills, ledger_entries) =====
SELECT indexrelid::regclass AS idx, pg_size_pretty(pg_relation_size(indexrelid)) size FROM pg_index WHERE indrelid IN ('fills'::regclass, 'ledger_entries'::regclass) ORDER BY 1::text;
