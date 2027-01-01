-- Paper-trading platform: the whole database layout as if it lived in ONE PostgreSQL database.
--
-- GENERATED from the real migrations, not written by hand (docs/database/build-schema.py):
--   auth    <- identity-edge/auth   EF Core migration `Initial` (dotnet ef migrations script 0)
--   ledger  <- trading/ledger       EF Core migration `Initial` (dotnet ef migrations script 0)
--   marketdata <- market-data/market-data-api EF Core migration `Initial` (dotnet ef migrations script 0)
--   ticks   <- market-data/tick-writer/migrations/0001..0003 (plain SQL)
-- The EF bookkeeping table (__EFMigrationsHistory) is left out.
--
-- In the running system these are FOUR separate databases (auth, ledger, marketdata, ticks) owned by three services; no
-- service reads another's tables (ADR-003). This file merges them only for documentation and for reuse in another
-- project. Needs PostgreSQL 17 with the TimescaleDB extension (the ticks part). Run it on an empty database.
-- Verified by applying it to timescale/timescaledb:2.17.2-pg17 (2026-11-22).

CREATE EXTENSION IF NOT EXISTS timescaledb;

-- ============================================================================
-- AUTH (identity-edge/auth)
-- ============================================================================
CREATE TABLE users (
    id uuid NOT NULL,
    email text NOT NULL,
    password_hash text NOT NULL,
    display_name text,
    status text NOT NULL DEFAULT 'active',
    created_at timestamp with time zone NOT NULL DEFAULT (now()),
    updated_at timestamp with time zone NOT NULL DEFAULT (now()),
    CONSTRAINT "PK_users" PRIMARY KEY (id),
    CONSTRAINT ck_users_display_name_length CHECK (display_name IS NULL OR char_length(display_name) BETWEEN 1 AND 50),
    CONSTRAINT ck_users_email_shape CHECK (char_length(email) BETWEEN 3 AND 254 AND email !~ '[[:space:][:cntrl:]]'),
    CONSTRAINT ck_users_password_hash_argon2id CHECK (password_hash LIKE '$argon2id$%'),
    CONSTRAINT ck_users_status CHECK (status IN ('active','banned'))
);

CREATE TABLE refresh_tokens (
    id uuid NOT NULL,
    user_id uuid NOT NULL,
    token_hash bytea NOT NULL,
    family_id uuid NOT NULL,
    issued_at timestamp with time zone NOT NULL,
    expires_at timestamp with time zone NOT NULL,
    consumed_at timestamp with time zone,
    revoked_at timestamp with time zone,
    replaced_by uuid,
    CONSTRAINT "PK_refresh_tokens" PRIMARY KEY (id),
    CONSTRAINT ck_refresh_tokens_consumed_after_issue CHECK (consumed_at IS NULL OR consumed_at >= issued_at),
    CONSTRAINT ck_refresh_tokens_expiry_after_issue CHECK (expires_at > issued_at),
    CONSTRAINT ck_refresh_tokens_hash_is_sha256 CHECK (octet_length(token_hash) = 32),
    CONSTRAINT ck_refresh_tokens_not_replaced_by_itself CHECK (replaced_by IS NULL OR replaced_by <> id),
    CONSTRAINT ck_refresh_tokens_replaced_only_when_consumed CHECK (replaced_by IS NULL OR consumed_at IS NOT NULL),
    CONSTRAINT ck_refresh_tokens_revoked_after_issue CHECK (revoked_at IS NULL OR revoked_at >= issued_at),
    CONSTRAINT "FK_refresh_tokens_refresh_tokens_replaced_by" FOREIGN KEY (replaced_by) REFERENCES refresh_tokens (id) ON DELETE RESTRICT,
    CONSTRAINT "FK_refresh_tokens_users_user_id" FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE
);

CREATE TABLE user_roles (
    user_id uuid NOT NULL,
    role text NOT NULL,
    CONSTRAINT "PK_user_roles" PRIMARY KEY (user_id, role),
    CONSTRAINT ck_user_roles_role CHECK (role IN ('trader','admin')),
    CONSTRAINT "FK_user_roles_users_user_id" FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE
);

CREATE INDEX ix_refresh_tokens_family ON refresh_tokens (family_id);

CREATE INDEX "IX_refresh_tokens_replaced_by" ON refresh_tokens (replaced_by);

CREATE INDEX ix_refresh_tokens_user ON refresh_tokens (user_id);

CREATE UNIQUE INDEX ux_refresh_tokens_hash ON refresh_tokens (token_hash);

CREATE UNIQUE INDEX ux_users_email_lower ON users (lower(email));



ALTER TABLE users ADD banned_at timestamp with time zone;

UPDATE users SET banned_at = updated_at WHERE status = 'banned' AND banned_at IS NULL;

ALTER TABLE users ADD CONSTRAINT ck_users_banned_at_matches_status CHECK ((status = 'banned') = (banned_at IS NOT NULL));

-- ============================================================================
-- LEDGER (trading/ledger): the money path
-- ============================================================================
CREATE TABLE accounts (
    id uuid NOT NULL,
    cash_micro bigint NOT NULL,
    reserved_micro bigint NOT NULL DEFAULT 0,
    version bigint NOT NULL DEFAULT 0,
    created_at timestamp with time zone NOT NULL DEFAULT (now()),
    CONSTRAINT "PK_accounts" PRIMARY KEY (id),
    CONSTRAINT ck_accounts_cash_not_negative CHECK (cash_micro >= 0),
    CONSTRAINT ck_accounts_reserved_not_negative CHECK (reserved_micro >= 0),
    CONSTRAINT ck_accounts_reserved_within_cash CHECK (reserved_micro <= cash_micro)
);

CREATE TABLE outbox (
    id bigint GENERATED BY DEFAULT AS IDENTITY,
    topic text NOT NULL,
    key text NOT NULL,
    payload jsonb NOT NULL,
    created_at timestamp with time zone NOT NULL DEFAULT (now()),
    published_at timestamp with time zone,
    CONSTRAINT "PK_outbox" PRIMARY KEY (id),
    CONSTRAINT ck_outbox_key_length CHECK (char_length(key) BETWEEN 1 AND 200),
    CONSTRAINT ck_outbox_topic_length CHECK (char_length(topic) BETWEEN 1 AND 200)
);

CREATE TABLE orders (
    id uuid NOT NULL,
    account_id uuid NOT NULL,
    symbol text NOT NULL,
    side text NOT NULL,
    type text NOT NULL,
    status text NOT NULL,
    quantity bigint NOT NULL,
    limit_price bigint,
    reserved_micro bigint NOT NULL DEFAULT 0,
    created_at timestamp with time zone NOT NULL DEFAULT (now()),
    updated_at timestamp with time zone NOT NULL DEFAULT (now()),
    version bigint NOT NULL DEFAULT 0,
    CONSTRAINT "PK_orders" PRIMARY KEY (id),
    CONSTRAINT ux_orders_fill_target UNIQUE (id, account_id, symbol, side, quantity),
    CONSTRAINT ck_orders_limit_price_shape CHECK ((type = 'limit' AND limit_price IS NOT NULL AND limit_price > 0) OR (type = 'market' AND limit_price IS NULL)),
    CONSTRAINT ck_orders_market_never_open CHECK (NOT (type = 'market' AND status = 'open')),
    CONSTRAINT ck_orders_quantity_positive CHECK (quantity > 0),
    CONSTRAINT ck_orders_reservation_only_open_limit_buy CHECK (reserved_micro = 0 OR (side = 'buy' AND type = 'limit' AND status = 'open')),
    CONSTRAINT ck_orders_reserved_not_negative CHECK (reserved_micro >= 0),
    CONSTRAINT ck_orders_side CHECK (side IN ('buy','sell')),
    CONSTRAINT ck_orders_status CHECK (status IN ('open','filled','cancelled','rejected')),
    CONSTRAINT ck_orders_symbol_length CHECK (char_length(symbol) BETWEEN 1 AND 32),
    CONSTRAINT ck_orders_type CHECK (type IN ('market','limit')),
    CONSTRAINT "FK_orders_accounts_account_id" FOREIGN KEY (account_id) REFERENCES accounts (id) ON DELETE RESTRICT
);

CREATE TABLE positions (
    account_id uuid NOT NULL,
    symbol text NOT NULL,
    quantity bigint NOT NULL,
    committed_quantity bigint NOT NULL,
    cost_basis_micro bigint NOT NULL,
    realized_pnl_micro bigint NOT NULL,
    updated_at timestamp with time zone NOT NULL DEFAULT (now()),
    CONSTRAINT "PK_positions" PRIMARY KEY (account_id, symbol),
    CONSTRAINT ck_positions_committed_not_negative CHECK (committed_quantity >= 0),
    CONSTRAINT ck_positions_committed_within_quantity CHECK (committed_quantity <= quantity),
    CONSTRAINT ck_positions_cost_basis_not_negative CHECK (cost_basis_micro >= 0),
    CONSTRAINT ck_positions_no_cost_without_shares CHECK (quantity > 0 OR cost_basis_micro = 0),
    CONSTRAINT ck_positions_quantity_not_negative CHECK (quantity >= 0),
    CONSTRAINT ck_positions_symbol_length CHECK (char_length(symbol) BETWEEN 1 AND 32),
    CONSTRAINT "FK_positions_accounts_account_id" FOREIGN KEY (account_id) REFERENCES accounts (id) ON DELETE RESTRICT
);

CREATE TABLE fills (
    id uuid NOT NULL,
    order_id uuid NOT NULL,
    account_id uuid NOT NULL,
    symbol text NOT NULL,
    side text NOT NULL,
    quantity bigint NOT NULL,
    price bigint NOT NULL,
    notional_micro bigint NOT NULL,
    filled_at timestamp with time zone NOT NULL DEFAULT (now()),
    CONSTRAINT "PK_fills" PRIMARY KEY (id),
    CONSTRAINT ux_fills_entry_target UNIQUE (id, account_id, order_id),
    CONSTRAINT ck_fills_notional_not_negative CHECK (notional_micro >= 0),
    CONSTRAINT ck_fills_price_positive CHECK (price > 0),
    CONSTRAINT ck_fills_quantity_positive CHECK (quantity > 0),
    CONSTRAINT ck_fills_side CHECK (side IN ('buy','sell')),
    CONSTRAINT ck_fills_symbol_length CHECK (char_length(symbol) BETWEEN 1 AND 32),
    CONSTRAINT "FK_fills_accounts_account_id" FOREIGN KEY (account_id) REFERENCES accounts (id) ON DELETE RESTRICT,
    CONSTRAINT fk_fills_order_match FOREIGN KEY (order_id, account_id, symbol, side, quantity) REFERENCES orders (id, account_id, symbol, side, quantity) ON DELETE RESTRICT
);

CREATE TABLE idempotency_keys (
    account_id uuid NOT NULL,
    key text NOT NULL,
    request_hash text NOT NULL,
    status text NOT NULL,
    order_id uuid,
    response_status integer,
    response_body jsonb,
    created_at timestamp with time zone NOT NULL DEFAULT (now()),
    completed_at timestamp with time zone,
    CONSTRAINT "PK_idempotency_keys" PRIMARY KEY (account_id, key),
    CONSTRAINT ck_idempotency_keys_hash_length CHECK (char_length(request_hash) BETWEEN 1 AND 200),
    CONSTRAINT ck_idempotency_keys_key_length CHECK (char_length(key) BETWEEN 1 AND 200),
    CONSTRAINT ck_idempotency_keys_response CHECK ((status = 'in_progress' AND response_status IS NULL AND response_body IS NULL AND completed_at IS NULL) OR (status = 'completed' AND response_status IS NOT NULL AND response_body IS NOT NULL AND completed_at IS NOT NULL)),
    CONSTRAINT ck_idempotency_keys_status CHECK (status IN ('in_progress','completed')),
    CONSTRAINT "FK_idempotency_keys_accounts_account_id" FOREIGN KEY (account_id) REFERENCES accounts (id) ON DELETE RESTRICT,
    CONSTRAINT "FK_idempotency_keys_orders_order_id" FOREIGN KEY (order_id) REFERENCES orders (id) ON DELETE RESTRICT
);

CREATE TABLE ledger_entries (
    id bigint GENERATED BY DEFAULT AS IDENTITY,
    account_id uuid NOT NULL,
    kind text NOT NULL,
    amount_micro bigint NOT NULL,
    order_id uuid,
    fill_id uuid,
    created_at timestamp with time zone NOT NULL DEFAULT (now()),
    CONSTRAINT "PK_ledger_entries" PRIMARY KEY (id),
    CONSTRAINT ck_ledger_entries_amount_not_zero CHECK (amount_micro <> 0),
    CONSTRAINT ck_ledger_entries_kind CHECK (kind IN ('initial_deposit','buy_fill','sell_fill')),
    CONSTRAINT ck_ledger_entries_kind_sign_link CHECK ((kind = 'initial_deposit' AND amount_micro > 0 AND fill_id IS NULL AND order_id IS NULL) OR (kind = 'buy_fill' AND amount_micro < 0 AND fill_id IS NOT NULL AND order_id IS NOT NULL) OR (kind = 'sell_fill' AND amount_micro > 0 AND fill_id IS NOT NULL AND order_id IS NOT NULL)),
    CONSTRAINT "FK_ledger_entries_accounts_account_id" FOREIGN KEY (account_id) REFERENCES accounts (id) ON DELETE RESTRICT,
    CONSTRAINT fk_ledger_entries_fill_match FOREIGN KEY (fill_id, account_id, order_id) REFERENCES fills (id, account_id, order_id) ON DELETE RESTRICT
);

CREATE INDEX "IX_fills_account_id" ON fills (account_id);

CREATE INDEX "IX_fills_order_id_account_id_symbol_side_quantity" ON fills (order_id, account_id, symbol, side, quantity);

CREATE UNIQUE INDEX ux_fills_order ON fills (order_id);

CREATE INDEX "IX_idempotency_keys_order_id" ON idempotency_keys (order_id);

CREATE INDEX ix_ledger_entries_account ON ledger_entries (account_id, id);

CREATE INDEX "IX_ledger_entries_fill_id_account_id_order_id" ON ledger_entries (fill_id, account_id, order_id);

CREATE UNIQUE INDEX ux_ledger_entries_fill ON ledger_entries (fill_id);

CREATE INDEX ix_orders_account_cursor ON orders (account_id, created_at DESC, id DESC);

CREATE INDEX ix_orders_open_limit_by_symbol ON orders (symbol) WHERE status = 'open' AND type = 'limit';

CREATE INDEX ix_outbox_unpublished ON outbox (id) WHERE published_at IS NULL;

CREATE FUNCTION forbid_change() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION '% is append-only: % is not allowed', TG_TABLE_NAME, TG_OP USING ERRCODE = 'restrict_violation';
END;
$$;

CREATE FUNCTION forbid_delete() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION '% rows are never deleted (% is not allowed)', TG_TABLE_NAME, TG_OP USING ERRCODE = 'restrict_violation';
END;
$$;

CREATE FUNCTION orders_guard() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF NEW.account_id <> OLD.account_id OR NEW.symbol <> OLD.symbol OR NEW.side <> OLD.side
       OR NEW.type <> OLD.type OR NEW.quantity <> OLD.quantity
       OR NEW.limit_price IS DISTINCT FROM OLD.limit_price THEN
        RAISE EXCEPTION 'an order does not change after it is placed' USING ERRCODE = 'restrict_violation';
    END IF;
    IF OLD.status <> 'open' AND NEW.status <> OLD.status THEN
        RAISE EXCEPTION 'order % is already % and stays so', OLD.id, OLD.status USING ERRCODE = 'restrict_violation';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER ledger_entries_no_change BEFORE UPDATE OR DELETE ON ledger_entries FOR EACH ROW EXECUTE FUNCTION forbid_change();

CREATE TRIGGER ledger_entries_no_truncate BEFORE TRUNCATE ON ledger_entries FOR EACH STATEMENT EXECUTE FUNCTION forbid_change();

CREATE TRIGGER fills_no_change BEFORE UPDATE OR DELETE ON fills FOR EACH ROW EXECUTE FUNCTION forbid_change();

CREATE TRIGGER fills_no_truncate BEFORE TRUNCATE ON fills FOR EACH STATEMENT EXECUTE FUNCTION forbid_change();

CREATE TRIGGER orders_no_delete BEFORE DELETE ON orders FOR EACH ROW EXECUTE FUNCTION forbid_delete();

CREATE TRIGGER orders_no_truncate BEFORE TRUNCATE ON orders FOR EACH STATEMENT EXECUTE FUNCTION forbid_delete();

CREATE TRIGGER orders_guard BEFORE UPDATE ON orders FOR EACH ROW EXECUTE FUNCTION orders_guard();

CREATE TRIGGER accounts_no_delete BEFORE DELETE ON accounts FOR EACH ROW EXECUTE FUNCTION forbid_delete();

CREATE TRIGGER accounts_no_truncate BEFORE TRUNCATE ON accounts FOR EACH STATEMENT EXECUTE FUNCTION forbid_delete();



ALTER TABLE fills ADD slippage_bps smallint NOT NULL DEFAULT 0;

ALTER TABLE fills ADD CONSTRAINT ck_fills_slippage_range CHECK (slippage_bps BETWEEN 0 AND 9999);

-- ============================================================================
-- MARKETDATA (market-data/market-data-api): instruments and their search indexes
-- ============================================================================
CREATE EXTENSION IF NOT EXISTS pg_trgm;

CREATE TABLE instruments (
    symbol text NOT NULL,
    name text NOT NULL,
    exchange text NOT NULL,
    currency text NOT NULL,
    tick_size bigint NOT NULL,
    status text NOT NULL,
    synthetic boolean NOT NULL,
    updated_at timestamp with time zone NOT NULL DEFAULT (now()),
    CONSTRAINT "PK_instruments" PRIMARY KEY (symbol),
    CONSTRAINT ck_instruments_currency CHECK (currency = 'USD'),
    CONSTRAINT ck_instruments_exchange CHECK (btrim(exchange) <> ''),
    CONSTRAINT ck_instruments_name CHECK (btrim(name) <> ''),
    CONSTRAINT ck_instruments_status CHECK (status IN ('active','disabled')),
    CONSTRAINT ck_instruments_symbol CHECK (symbol ~ '^[A-Z0-9]{2,20}$'),
    CONSTRAINT ck_instruments_tick_size CHECK (tick_size > 0)
);

CREATE INDEX ix_instruments_symbol_trgm ON instruments USING gin (symbol gin_trgm_ops);

CREATE INDEX ix_instruments_name_trgm ON instruments USING gin (lower(name) gin_trgm_ops);

CREATE INDEX ix_instruments_symbol_prefix ON instruments (symbol text_pattern_ops);



CREATE TABLE watchlists (
    id uuid NOT NULL,
    user_id uuid NOT NULL,
    name text NOT NULL,
    created_at timestamp with time zone NOT NULL,
    updated_at timestamp with time zone NOT NULL,
    CONSTRAINT "PK_watchlists" PRIMARY KEY (id),
    CONSTRAINT ck_watchlists_name CHECK (btrim(name) <> '' AND char_length(name) <= 64)
);

CREATE TABLE watchlist_symbols (
    watchlist_id uuid NOT NULL,
    position integer NOT NULL,
    symbol text NOT NULL,
    CONSTRAINT "PK_watchlist_symbols" PRIMARY KEY (watchlist_id, position),
    CONSTRAINT ck_watchlist_symbols_position CHECK (position >= 0 AND position < 50),
    CONSTRAINT "FK_watchlist_symbols_instruments_symbol" FOREIGN KEY (symbol) REFERENCES instruments (symbol) ON DELETE RESTRICT,
    CONSTRAINT "FK_watchlist_symbols_watchlists_watchlist_id" FOREIGN KEY (watchlist_id) REFERENCES watchlists (id) ON DELETE CASCADE
);

CREATE INDEX "IX_watchlist_symbols_symbol" ON watchlist_symbols (symbol);

CREATE UNIQUE INDEX ux_watchlist_symbols_symbol ON watchlist_symbols (watchlist_id, symbol);

CREATE INDEX ix_watchlists_user_created ON watchlists (user_id, created_at);



ALTER TABLE instruments ADD status_changed_at timestamp with time zone;

ALTER TABLE instruments ADD status_published_version bigint NOT NULL DEFAULT 0;

ALTER TABLE instruments ADD status_version bigint NOT NULL DEFAULT 0;

ALTER TABLE instruments ADD CONSTRAINT ck_instruments_status_published CHECK (status_published_version <= status_version);

ALTER TABLE instruments ADD CONSTRAINT ck_instruments_status_version CHECK (status_version >= 0);

CREATE INDEX ix_instruments_status_unpublished ON instruments (symbol) WHERE status_published_version < status_version;

-- ============================================================================
-- TICKS (market-data/tick-writer): TimescaleDB hypertable, bars as continuous aggregates
-- ============================================================================

-- ---- 0001_ticks.sql ----
-- The ticks table: one row per trade, exactly once. Prices and quantities are bigint at scale 8.
-- Timestamps keep their dataset values (ADR-017): nothing here depends on now().
CREATE TABLE ticks (
    symbol      text        NOT NULL,
    ts          timestamptz NOT NULL,
    seq         bigint      NOT NULL,
    price       bigint      NOT NULL,
    qty         bigint      NOT NULL,
    side        text        NOT NULL,
    dataset_id  text,
    ingested_at timestamptz NOT NULL DEFAULT now(),
    -- A unique index on a hypertable has to contain the time column.
    CONSTRAINT ticks_symbol_ts_seq_key UNIQUE (symbol, ts, seq),
    CONSTRAINT ticks_price_positive CHECK (price > 0),
    CONSTRAINT ticks_qty_positive CHECK (qty > 0),
    CONSTRAINT ticks_seq_positive CHECK (seq >= 1),
    CONSTRAINT ticks_side_known CHECK (side IN ('buy', 'sell', 'unknown'))
);

-- One chunk per UTC day: a replayed day is a few million rows at most, and a day is also the unit
-- of the aggregate refresh below.
SELECT create_hypertable('ticks', 'ts', chunk_time_interval => INTERVAL '1 day');

-- ---- 0002_bars.sql ----
-- The published bar views (contracts/read-models/README.md): bars_1m, bars_5m, bars_1d.
-- Names, column order and types are a contract; do not change them here.

-- first() and last() take one ordering value with a < operator. Ties in ts are common (many
-- trades in one microsecond), so the order is the pair (ts, seq) as one exact number:
-- microseconds since the epoch times 10^19 (more than any bigint seq) plus seq. The subtraction
-- keeps the expression immutable, which a continuous aggregate requires (extract on a timestamptz is not).

-- Real-time aggregation (materialized_only = false): a read sees the materialized buckets plus the
-- ticks not yet materialized, so a view is right even if no refresh ever ran. WITH NO DATA: nothing
-- is refreshed here (a refresh cannot run inside the migration's transaction); see refresh_bars.
CREATE MATERIALIZED VIEW bars_1m
WITH (timescaledb.continuous, timescaledb.materialized_only = false) AS
SELECT
    symbol,
    time_bucket(INTERVAL '1 minute', ts) AS bucket_start,
    first(price, (extract(epoch FROM (ts - TIMESTAMPTZ '1970-01-01 00:00:00+00')) * 1000000 * 10000000000000000000 + seq)) AS open,
    max(price) AS high,
    min(price) AS low,
    last(price, (extract(epoch FROM (ts - TIMESTAMPTZ '1970-01-01 00:00:00+00')) * 1000000 * 10000000000000000000 + seq)) AS close,
    sum(qty)::bigint AS volume,
    count(*) AS trade_count
FROM ticks
GROUP BY symbol, time_bucket(INTERVAL '1 minute', ts)
WITH NO DATA;

-- Hierarchical aggregates on bars_1m. Buckets of bars_1m never share a start, so open and close
-- follow bucket_start; volume and trade_count are sums (cast back to bigint: sum(bigint) is numeric).
CREATE MATERIALIZED VIEW bars_5m
WITH (timescaledb.continuous, timescaledb.materialized_only = false) AS
SELECT
    symbol,
    time_bucket(INTERVAL '5 minutes', bucket_start) AS bucket_start,
    first(open, bucket_start) AS open,
    max(high) AS high,
    min(low) AS low,
    last(close, bucket_start) AS close,
    sum(volume)::bigint AS volume,
    sum(trade_count)::bigint AS trade_count
FROM bars_1m
GROUP BY symbol, time_bucket(INTERVAL '5 minutes', bucket_start)
WITH NO DATA;

CREATE MATERIALIZED VIEW bars_1d
WITH (timescaledb.continuous, timescaledb.materialized_only = false) AS
SELECT
    symbol,
    time_bucket(INTERVAL '1 day', bucket_start) AS bucket_start,
    first(open, bucket_start) AS open,
    max(high) AS high,
    min(low) AS low,
    last(close, bucket_start) AS close,
    sum(volume)::bigint AS volume,
    sum(trade_count)::bigint AS trade_count
FROM bars_1m
GROUP BY symbol, time_bucket(INTERVAL '1 day', bucket_start)
WITH NO DATA;

-- ---- 0003_refresh_bars.sql ----
-- Refresh of the bar views over the range that was written, not over a window relative to now()
-- (ADR-017 section 3: a replay writes the past). There is no refresh policy: the writer (E3.3)
-- calls this after it has written a range, debounced, never per row:
--
--     CALL refresh_bars(first_ts, to_ts);
--
-- Semantics, per view (bars_1m, then the rollups bars_5m and bars_1d): the buckets that START at or
-- after from_ts (rounded down to the bucket) and END at or before to_ts are refreshed. A bucket that
-- to_ts falls inside is left alone on purpose: after a refresh a view reads the materialized
-- buckets plus the ticks newer than the refreshed range, so refreshing a half-finished bucket
-- would hide the ticks still to come until the next refresh. Pass the last tick's ts for live data
-- (the open bucket stays real-time), and a ts after the range for a finished range (for example the
-- last tick plus one day) so that its last buckets are materialized too.
--
-- Call it outside a transaction block (refresh_continuous_aggregate commits as it goes). The three
-- refreshes are separate commits: if one fails, the earlier ones stay and the call can be repeated.
CREATE PROCEDURE refresh_bars(from_ts timestamptz, to_ts timestamptz)
LANGUAGE plpgsql AS $$
DECLARE
    window_start timestamptz;
    window_end   timestamptz;
BEGIN
    IF from_ts IS NULL OR to_ts IS NULL OR to_ts < from_ts THEN
        RAISE EXCEPTION 'refresh_bars needs from_ts <= to_ts, got % and %', from_ts, to_ts;
    END IF;

    window_start := time_bucket(INTERVAL '1 minute', from_ts);
    window_end := time_bucket(INTERVAL '1 minute', to_ts);
    IF window_end > window_start THEN
        CALL refresh_continuous_aggregate('bars_1m', window_start, window_end);
    END IF;

    window_start := time_bucket(INTERVAL '5 minutes', from_ts);
    window_end := time_bucket(INTERVAL '5 minutes', to_ts);
    IF window_end > window_start THEN
        CALL refresh_continuous_aggregate('bars_5m', window_start, window_end);
    END IF;

    window_start := time_bucket(INTERVAL '1 day', from_ts);
    window_end := time_bucket(INTERVAL '1 day', to_ts);
    IF window_end > window_start THEN
        CALL refresh_continuous_aggregate('bars_1d', window_start, window_end);
    END IF;
END
$$;

-- Procedures can be run by everyone unless that is taken away: only the owner refreshes.
REVOKE ALL ON PROCEDURE refresh_bars(timestamptz, timestamptz) FROM PUBLIC;

-- ---- 0004_refresh_frontier.sql ----
-- refresh_bars that cannot lose a refresh (found by the replay test, E3.6).
--
-- 0003 refreshed exactly the range its caller named. That is right only while one long-lived caller remembers every range it
-- wrote. Three things broke it:
--
--   * a gap. Writer A refreshes up to 12:30 and the views' watermark moves to 12:30. Writer B, which only wrote ticks after 12:40,
--     refreshes 12:40 to 12:50. The watermark moves to 12:50 and the buckets between 12:30 and 12:40, which no refresh ever covered,
--     are neither materialized nor on-the-fly any more: their ticks vanish from the views.
--   * a stale bucket. A bucket was materialized when the watermark passed it. A writer that is behind then writes late ticks into
--     that bucket and refreshes only up to its own, lower, last tick: the bucket ends after that tick, so it is left alone and
--     keeps the old numbers (missing ticks).
--   * a crash. The range a writer still has to refresh lives in its memory. A writer killed after it stored ticks and before its
--     next refresh takes that range with it, and nothing refreshes those buckets again.
--
-- TimescaleDB keeps a durable invalidation log of every insert below a view's watermark, and a refresh recomputes exactly the
-- invalidated and not-yet-materialized regions inside its window. So the window now starts at the beginning of time (NULL): a call
-- repairs everything pending, whoever wrote it, and costs little when nothing is. from_ts is kept for compatibility and only checked.
-- The window ends at the bucket that holds the later of to_ts and the frontier (bars_refresh_frontier.through, the latest to_ts any
-- caller refreshed up to, only moving forward), so a lagging writer cannot end its window before buckets that are materialized
-- already. The bucket that holds the frontier is left alone, as in 0003, so the open buckets stay real-time.
CREATE TABLE bars_refresh_frontier (
    id      boolean     PRIMARY KEY DEFAULT true CONSTRAINT bars_refresh_frontier_single_row CHECK (id),
    through timestamptz NOT NULL
);

-- Procedures can be run by everyone unless that is taken away; the table is the owner's.
REVOKE ALL ON bars_refresh_frontier FROM PUBLIC;

CREATE OR REPLACE PROCEDURE refresh_bars(from_ts timestamptz, to_ts timestamptz)
LANGUAGE plpgsql AS $$
DECLARE
    frontier     timestamptz;
    eff_to       timestamptz;
    window_end   timestamptz;
BEGIN
    IF from_ts IS NULL OR to_ts IS NULL OR to_ts < from_ts THEN
        RAISE EXCEPTION 'refresh_bars needs from_ts <= to_ts, got % and %', from_ts, to_ts;
    END IF;

    SELECT through INTO frontier FROM bars_refresh_frontier;
    eff_to := GREATEST(to_ts, COALESCE(frontier, to_ts));

    window_end := time_bucket(INTERVAL '1 minute', eff_to);
    CALL refresh_continuous_aggregate('bars_1m', NULL, window_end);

    window_end := time_bucket(INTERVAL '5 minutes', eff_to);
    CALL refresh_continuous_aggregate('bars_5m', NULL, window_end);

    window_end := time_bucket(INTERVAL '1 day', eff_to);
    CALL refresh_continuous_aggregate('bars_1d', NULL, window_end);

    INSERT INTO bars_refresh_frontier (id, through) VALUES (true, eff_to)
    ON CONFLICT (id) DO UPDATE SET through = GREATEST(bars_refresh_frontier.through, EXCLUDED.through);
END
$$;
