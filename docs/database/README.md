# The database of the platform

Written 2026-11-21 from the real migrations (E3.1, E6.1, E1.1), extended 2026-11-22 with E4.1. If a migration changes, this page and `schema.sql` change in the same WP ([AGENTS.md](../../AGENTS.md): a doc that contradicts the code is a bug).

| File | What it is |
|---|---|
| [schema.sql](schema.sql) | The whole layout as if it were **one** database. Generated, applied to a fresh TimescaleDB 2.17.2 on PostgreSQL 17 without errors. Meant to be reused. |
| [build-schema.py](build-schema.py) | The generator (the commands are in its header). Never edit `schema.sql` by hand. |
| [benchmarks.sql](benchmarks.sql) | The script behind the numbers 1 to 4 in section 4. Runs on a database created from `schema.sql`. |
| [benchmarks-instrument-search.sql](benchmarks-instrument-search.sql) | The script behind number 5 (instrument search). Runs on any empty database with `pg_trgm`. |

## 1. Who owns what

The running system has **four** databases, each owned by one service ([ADR-003](../agent/decisions/ADR-003-no-shared-code.md): no shared code, and no service reads another's tables). `schema.sql` merges them only for documentation.

| Database | Server (dev stack) | Owner service | Schema lives in | Format |
|---|---|---|---|---|
| `auth` | `pg-auth`, port 5433 | `identity-edge/auth` | `src/Auth.Api/Infrastructure/Persistence/Migrations` | EF Core migrations plus hand-written SQL |
| `ledger` | `pg-ledger`, port 5434 | `trading/ledger` | `src/Ledger.Api/Infrastructure/Persistence/Migrations` | EF Core migrations plus hand-written SQL |
| `marketdata` | `timescale`, port 5435 | `market-data/market-data-api` | `src/MarketData.Api/Infrastructure/Persistence/Migrations` | EF Core migrations plus hand-written SQL |
| `ticks` | `timescale`, port 5435 | `market-data/tick-writer` | `migrations/*.sql` | plain SQL, embedded in the binary |

The empty database and its login are created by the dev stack (`deploy/compose/init/*.sh`); the service creates everything inside it with its `migrate` command, run as a one-shot job, not at API start-up. The `marketdata` database (same server as `ticks`, its own login) holds the instruments, loaded from the seed file of [contracts/instruments](../../contracts/instruments/FORMAT.md) by `MarketData.Api migrate` (E4.1). `symbol` is plain text in every other table: a foreign key cannot cross databases, and the contracts are the agreement.

## 2. Tables

### auth
| Table | Purpose | Key columns |
|---|---|---|
| `users` | one row per person | `id` (uuid, also the account id in the ledger, [ADR-012](../agent/decisions/ADR-012-contract-conventions.md)), `email` (unique ignoring case), `password_hash` (argon2id only, by a CHECK), `status` (`active`, `banned`), `banned_at` (set exactly when banned, by the CHECK `ck_users_banned_at_matches_status`; E17.2) |
| `user_roles` | roles of a user | PK (`user_id`, `role`), role is `trader` or `admin` ([ADR-016](../agent/decisions/ADR-016-roles-mapped-to-permissions.md)) |
| `refresh_tokens` | rotating refresh tokens | `token_hash` (SHA-256, unique, the token itself is never stored), `family_id` (all tokens of one login), `consumed_at`, `revoked_at`, `replaced_by` |

### ledger (the money path)
| Table | Purpose | Key columns |
|---|---|---|
| `accounts` | cash of one user | `id` = user id, `cash_micro`, `reserved_micro`, `version`; CHECKs: cash and reservation never negative, reservation never above cash |
| `orders` | market and limit orders | `side`, `type`, `status` (`open`, `filled`, `cancelled`, `rejected`), `quantity`, `limit_price`, `reserved_micro` |
| `fills` | execution of an order | `order_id` **unique** (one fill per order), price, quantity, `notional_micro`, `slippage_bps` (0 to 9999; the slippage this fill was priced with, E6.5) |
| `ledger_entries` | append-only money movements | `kind` (`initial_deposit`, `buy_fill`, `sell_fill`), signed `amount_micro`, optional `order_id` and `fill_id` |
| `positions` | shares held | PK (`account_id`, `symbol`), `quantity`, `committed_quantity` (promised to open sells), `cost_basis_micro`, `realized_pnl_micro` |
| `outbox` | events waiting for Kafka | `id` (identity = publish order), `topic`, `key`, `payload` (jsonb), `published_at` |
| `idempotency_keys` | one row per request key | PK (`account_id`, `key`), `request_hash`, `status`, stored response |

Money columns are `bigint` in fixed scales ([ADR-010](../agent/decisions/ADR-010-money-representation.md): price and quantity at 8 decimals, cash in micro-USD). No `numeric`, `real` or `double` column exists, and a test reads `information_schema` to prove it.

### marketdata
| Table | Purpose | Key columns |
|---|---|---|
| `instruments` | the tradable symbols, upserted from `instruments.json` | `symbol` (PK, CHECK `^[A-Z0-9]{2,20}$`), `name`, `exchange`, `currency` (`USD`), `tick_size` (`bigint`, scale 8, greater than 0), `status` (`active`, `disabled`), `synthetic`; since E17.4 `status_version` and `status_published_version` (`bigint`, default 0, CHECK `status_published_version <= status_version` and `status_version >= 0`) and `status_changed_at`: the row is the outbox of the `instrument-status` topic (an admin change raises the version; the relay marks it published after Kafka confirms), and the seed no longer sets the status of a row with `status_version > 0` |
| `watchlists` | a user's named lists (E4.5) | `id`, `user_id` (no FK: users live in the auth database), `name` (CHECK: not blank, at most 64 characters), index `(user_id, created_at)` |
| `watchlist_symbols` | the symbols of a list, in order | PK `(watchlist_id, position)` (position 0 to 49 by a CHECK), `symbol` (FK to `instruments`, RESTRICT), unique `(watchlist_id, symbol)`; deleting a list cascades |

### ticks (TimescaleDB)
| Object | Purpose |
|---|---|
| `ticks` | hypertable, 1-day chunks; `UNIQUE (symbol, ts, seq)` makes redelivery harmless (`ON CONFLICT DO NOTHING`) |
| `bars_1m` | continuous aggregate (real-time), open/high/low/close/volume/trade count per symbol and minute |
| `bars_5m`, `bars_1d` | hierarchical aggregates built on `bars_1m` |
| `refresh_bars(from, to)` | procedure the writer calls after a batch |

## 3. Guards in the database, not only in code

The schema refuses bad data whatever the code does; each line below has a named test (real PostgreSQL via Testcontainers).

| Promise | Mechanism |
|---|---|
| No negative cash, no reservation above cash | CHECKs on `accounts` |
| No second fill for one order | `UNIQUE (order_id)` on `fills` |
| A fill agrees with its order (account, symbol, side, quantity); a ledger entry agrees with its fill | composite foreign keys |
| Cannot sell more than owned | `committed_quantity <= quantity` on `positions` |
| History is never rewritten | triggers: `ledger_entries` and `fills` are append-only, `orders` and `accounts` cannot be deleted, a terminal order status cannot change, `TRUNCATE` is refused (also with `CASCADE`) |
| One request key per account | primary key on `idempotency_keys` |
| Only a hash is stored | CHECK on `password_hash`, a 32-byte CHECK on `token_hash` |
| A token is replaced only after it was consumed | CHECKs on `refresh_tokens` |

## 4. Indexes, and what they were for

Every index below has a reason tied to a query a later WP will run. Primary keys are not repeated.

| Index | Serves |
|---|---|
| `ix_orders_account_cursor` `(account_id, created_at DESC, id DESC)` | the order list of one account with cursor pagination (E6.7) |
| `ix_orders_open_limit_by_symbol` `(symbol) WHERE status='open' AND type='limit'` (partial) | the order engine's rebuild from open orders (E6.11, E7.4) |
| `ix_outbox_unpublished` `(id) WHERE published_at IS NULL` (partial) | the relay's next batch, in order (E6.6) |
| `ux_fills_order` `(order_id)`, `ux_ledger_entries_fill` `(fill_id)` | uniqueness: one fill per order, one entry per fill |
| `ux_orders_fill_target`, `ux_fills_entry_target` | targets of the composite foreign keys |
| `ix_ledger_entries_account` `(account_id, id)` | history and reconciliation of one account (E8.4, E16.1) |
| `ux_users_email_lower` `(lower(email))` | login by email, case-insensitive |
| `ux_refresh_tokens_hash`, `ix_refresh_tokens_family`, `ix_refresh_tokens_user` | the rotation `UPDATE ... WHERE token_hash = ...`, revoking a whole family, a user's tokens (E1.5) |
| `ix_instruments_symbol_trgm` and `ix_instruments_name_trgm` (GIN, `gin_trgm_ops`, the second on `lower(name)`) | prefix and typo search on instruments (E4.1): `LIKE 'abc%'` and the similarity operator `%` both use them |
| `ix_instruments_symbol_prefix` `(symbol text_pattern_ops)` | one- and two-letter symbol prefixes, which a trigram index cannot serve (it needs 3 characters) |
| `ix_instruments_status_unpublished` `(symbol) WHERE status_published_version < status_version` (partial) | the status relay's poll (E17.4): only the rows whose latest change is not on the topic yet, so the poll stays cheap however many instruments exist |
| `ticks_symbol_ts_seq_key` `(symbol, ts, seq)` | idempotent insert, and "ticks of one symbol in a time range" |
| `ticks_ts_idx` (made by TimescaleDB) | time-range scans, chunk exclusion |

**Index review (2026-11-21), found, not yet acted on.** EF Core adds an index for every foreign key by itself. Five of those are candidates for removal, each for its own reason: `IX_ledger_entries_fill_id_account_id_order_id` (covered by `ux_ledger_entries_fill` for lookups by `fill_id`), `IX_fills_order_id_account_id_symbol_side_quantity` (its first column is already unique in `ux_fills_order`), `IX_fills_account_id` (superseded by `ux_fills_entry_target` only if no query filters fills by account alone; E8.4 may), `IX_refresh_tokens_replaced_by` and `IX_idempotency_keys_order_id` (rarely queried). Dropping them is a candidate change for the next schema WP, to be decided with real queries in hand; every index costs write time, and the ledger and tick tables are write-heavy.

### Measured examples (real `EXPLAIN (ANALYZE, BUFFERS)`)

Method: a throwaway TimescaleDB 2.17.2 / PostgreSQL 17 container on the developer's Windows laptop, a database built from `schema.sql`, **synthetic** data (400,000 orders over 200 accounts, 1,000,200 outbox rows of which 200 unpublished, 3,000,000 ticks over 3 days and 5 symbols), `VACUUM ANALYZE`, warm cache. The script is [benchmarks.sql](benchmarks.sql). The whole script was run twice; the ranges below span both runs (number 5 ran once, on 162,912 synthetic instruments). These are laptop timings of a small dataset, good for the *shape* of the improvement, not for capacity planning.

| # | Query | Without the index | With it | What the plan shows |
|---|---|---|---|---|
| 1 | Next 20 orders of one account (cursor page, 400k orders) | 11.5 to 20.5 ms, about 6,800 buffers | 0.05 to 0.18 ms, 23 buffers | no index on `account_id` led to a full scan of an unrelated composite index, plus a sort; with `ix_orders_account_cursor` the rows come out already ordered and the `LIMIT` stops after 20 |
| 2 | Open limit orders of one symbol (4,000 of 400,000 rows are open limits) | 20 ms, parallel sequential scan, 6,894 buffers | 1.4 to 2.5 ms, 90 buffers | the partial index holds only the 1% that matter: **48 kB**, against 2,736 kB for a full index on `symbol` and 22 MB for the cursor index |
| 3 | Next 100 unpublished outbox rows, `FOR UPDATE SKIP LOCKED` (1,000,200 rows, 200 unpublished) | 47 to 91 ms, scans all 1,000,000 published rows | 0.2 to 0.4 ms, 3 index buffers | the partial index is **16 kB**, a full `(id, published_at)` index is 30 MB; its size follows the backlog, not the history |
| 4a | One day of 1-minute bars of one symbol, from raw ticks | 67 ms (200,000 ticks aggregated) | 1.5 to 1.8 ms from `bars_1m` | chunk exclusion already leaves one 1-day chunk; the continuous aggregate returns 1,440 pre-computed rows |
| 4b | Daily bars of one symbol over 3 days | 138 ms (600,000 ticks) | 0.14 ms from `bars_1d` | the hierarchy `bars_1d` on `bars_1m` on `ticks` |
| 5 | Typo search `BTCUDST` over 162,912 instruments (second script, [benchmarks-instrument-search.sql](benchmarks-instrument-search.sql)) | 517 ms, parallel sequential scan | 0.97 ms; prefix search `BTC` 0.81 ms; two-letter prefix `BT` 0.11 ms from the btree | a bitmap-OR of three index scans (symbol trigram, name trigram, symbol prefix); the three indexes cost 3.8 + 8.8 + 3.9 MB for 162,912 rows |

What to say about them: (5) a trigram index turns a fuzzy match from a scan of every row into a few index probes, and a different index kind (btree `text_pattern_ops`) is still needed for queries shorter than a trigram; (1) an index must match the `WHERE` and the `ORDER BY` together; (2) and (3) a partial index is the right size for a hot subset and stays tiny as history grows; (4) pre-aggregation moves work from read time to write time, and the "real-time" aggregate still includes ticks newer than the last refresh. Plans, `Buffers` counts and the full raw output come from the script, so the numbers are reproducible, not remembered.

## 5. Normalization

### The honest review
The schema was modelled normalized from the start, so there was no "before" to fix. Here is the review of what we have, table by table, against the normal forms, and the places where we deliberately step outside them.

| Level | Result |
|---|---|
| 1NF (atomic values, no repeating groups) | Holds. Roles are rows in `user_roles`, not a list in `users`. The two `jsonb` columns, `outbox.payload` and `idempotency_keys.response_body`, are deliberate exceptions: they are opaque documents the database never queries inside (an event to publish, a response to replay verbatim). |
| 2NF (no partial dependency on part of a composite key) | Holds. The composite keys are `positions (account_id, symbol)`, `idempotency_keys (account_id, key)` and `user_roles (user_id, role)`; every other column depends on the whole key (a position's quantity depends on account *and* symbol). |
| 3NF / BCNF (no dependency between non-key columns) | Holds, except for the deliberate cases below. For example `users` stores no role, `orders` stores no account email, `fills` stores no user data. |

### Deliberate denormalization
Each of these duplicates a fact on purpose, and the database checks the copy so it cannot drift.

| Duplicate | Why | How it is kept true |
|---|---|---|
| `accounts.cash_micro` equals the sum of `ledger_entries` | a balance read must not scan history, and overspend is guarded by a row lock and a CHECK on the balance | nightly reconciliation (E16.1) compares them |
| `fills.account_id`, `symbol`, `side`, `quantity` repeat the order's | the composite foreign key `(order_id, account_id, symbol, side, quantity)` makes a mismatched fill impossible | a fill that disagrees with its order is refused by the database |
| `ledger_entries.account_id` and `order_id` repeat the fill's | same reason, and the history of an account is read without a join | composite foreign key to `fills` |
| `orders.reserved_micro` and `positions.committed_quantity` against `accounts.reserved_micro` | the reservation is checked in one row under a lock | the money-path transaction updates both; E6.12 tests it under parallel orders |
| `bars_1m`, `bars_5m`, `bars_1d` hold what `ticks` already contain | read speed (example 4 above) | they are materialized views refreshed by the writer, so they are derived data, not copies that can be edited |
| `symbol` as text in every table | instruments are a contract seed file, and databases cannot reference each other | the contract; a symbol outside the seed is rejected at ingestion |

### Thought experiment: what a naive design would have looked like
*This is an illustration for the presentation, not a record of work we did: no unnormalized version of this schema ever existed in the repository.* Imagine the whole account in one wide table:

`trades(user_email, password_hash, role1, role2, cash, order_id, symbol, side, qty, price, fill_price, fill_qty, order_status, position_qty_after, ...)`

It breaks all three normal forms, and each break produces a classic anomaly that our design rules out:

| Break | Anomaly it would cause | What we have instead |
|---|---|---|
| `role1`, `role2` columns (1NF: repeating group) | a third role means a schema change; "who is admin" is a search across columns | `user_roles`, one row per role, a CHECK on the role names |
| `cash` repeated on every trade row of a user (2NF/3NF: depends on the user, not the trade) | update anomaly: two rows disagree about the same balance; deleting the last trade deletes the balance | one `accounts` row per user, changed under a row lock |
| `user_email` and `password_hash` repeated per trade (3NF) | changing a password means updating thousands of rows, or missing some | the user is one row in `users`, in another database altogether |
| order and fill columns in one row | an order that is not filled yet needs NULL fill columns, and a "second fill" is just another column that nobody forbids | `fills` is its own table with `UNIQUE (order_id)` |
| `position_qty_after` stored per trade | the current position is the last row by time: a race decides it | `positions` with `quantity >= committed_quantity >= 0` as a CHECK |

The design question we answered each time was the same: is this fact stored once? If it is stored twice for speed, who proves the two agree?

## 6. What is not here yet
- Watchlist storage (E4.5, E11): no schema exists yet. It will live in the `marketdata` database next to `instruments`.
- Redis keys (latest price, stream tickets) are not a database schema: their shape is in `contracts/` ([ADR-008](../agent/decisions/ADR-008-published-read-models.md)).
- Retention and compression of `ticks` are off by default and set by environment variables (E3.1).
