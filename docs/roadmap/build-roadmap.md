# Paper-Trading Platform: Build Roadmap

2026-11-03

> The detailed source for every epic and work package. The short version with status is [docs/agent/ROADMAP.md](../agent/ROADMAP.md); principles are in [docs/CONSTITUTION.md](../CONSTITUTION.md). Decisions taken after this roadmap was written (repo layout, .NET slices, no shared code, versions, branching) are in [docs/agent/decisions/](../agent/decisions/) and win where they differ from the "proposal" wording below.

## How the roadmap is built

The build is cut into six layers. Each layer holds epics, each epic holds sub-epics, and each sub-epic holds work packages (WPs): one WP is one task a coding agent can finish alone, inside one folder, with checks that say when it is done.

**Rules every WP follows**

1. **One domain.** A WP edits only its own folder. A change to a contract (OpenAPI, event schema, tick format) is its own WP.
2. **Contract first.** Layer 0 freezes the contracts, so services can be built in parallel against them.
3. **Testable "done when".** Each WP names checks that run with one command inside its folder.
4. **Declared inputs.** A WP lists the WPs it needs. It never needs another agent's unmerged work.
5. **Runs locally.** Everything starts from the docker-compose stack from E0.4.
6. **Global rules still apply.** Money is never a float, and every consumer tolerates redelivery.

**Domains (a proposal: repo structure is not decided yet)**

| Folder | Language | Epics |
|---|---|---|
| `contracts/` | OpenAPI, JSON Schema | E0 |
| `deploy/` (compose, k8s, terraform) | YAML, HCL | E0, E14a, E14b |
| `tools/dataset-prep/` | Python | E2a |
| `services/ingestion/` | Go | E2, E13 |
| `services/tick-writer/` | Go | E3 |
| `services/order-engine/` | Go | E7 |
| `services/stream-gateway/` | Go | E5 |
| `services/auth/` | .NET | E1 |
| `services/gateway/` | .NET (YARP) | E12 |
| `services/market-data-api/` | .NET | E4 |
| `services/ledger/` | .NET | E6, E8, E16 |
| `services/ml/` | Python | E9 |
| `services/leaderboard/` | .NET | E10 |
| `web/dashboard/` | Angular | E11, E11b |
| `docs/` | Markdown, PlantUML | E15 |

**Reading the tables.** Size is relative scope, not time: **S** = one module or one endpoint, **M** = a few files and one integration point, **L** = several concerns, usually a database and a queue. Type tags: `logic`, `concurrency`, `sql`, `security`, `infra`, `ui`, `test`, `docs`, `spec`. A ★ marks a good candidate for comparing agents (see the next section). E12 is a new epic ID for the API gateway, which the earlier plan did not list as its own epic.

## Comparing agents and modes

To compare agents fairly, give each one the same WP from the same starting commit, change one variable at a time, and score every run with the same sheet.

**Protocol**

1. **Freeze the base.** After a WP's dependencies are merged, tag the repo (for example `wp/E6.3-base`). Every contender starts from that tag.
2. **Same spec, same checks.** Hand over the WP row plus the spec template from the last section. Keep a few checks hidden from the agent and run them afterwards.
3. **One variable per experiment.** The variable is the agent, the mode (plan first or direct, with or without a repo instruction file, sub-agents or not), the model, or the effort level.
4. **Isolated runs.** One branch or worktree per run. Only the run you pick merges, and later WPs start from that result, so contenders never build on each other's mistakes.
5. **Same fields every time**, recorded when the run ends.

**What to record per run**

- Acceptance checks passed (n of N) and hidden checks passed
- Build and lint clean (yes or no)
- Files changed outside the WP's folder (should be 0)
- Human interventions: messages you had to send after the first prompt
- Review findings after a fresh-eyes review, by severity
- Cost or tokens, and wall-clock time as measured, not estimated

**Starter set: one WP per kind of work**

| WP | Type | Why it separates agents |
|---|---|---|
| E6.3 Money primitives | logic | Exact answers, and the float trap is easy to fall into |
| E7.1 Order book structure | logic | Algorithm checked against a naive reference with property tests |
| E5.4 Conflation | concurrency | Timing and shared state, testable with a fake clock |
| E3.1 Timescale schema | sql | Needs a real database to verify constraints and aggregates |
| E1.5 Refresh rotation | security | Reuse, races and hashing: easy to get subtly wrong |
| E11.5 Stream client | ui | Reconnect, backoff and state resync |
| E3.6 Replay integration test | test | Writing the tests, not the feature |
| E0.4 Compose stack | infra | YAML and health checks, judged by whether it comes up |

Two extra task shapes worth trying once code exists: ask an agent to review another agent's merged result (do the findings agree?), and plant a known bug and ask for a fix.

**One caution.** If a WP is vague, the comparison measures the spec, not the agent. Run each WP once with your baseline agent first and fix the ambiguities it exposes.

## Build order

Six layers, each ending in something you can run. The longest dependency chain runs through the order engine.

| Layer | Name | You can run | Epics |
|---|---|---|---|
| 0 | Foundations | Repo, contracts, dev stack, CI | E0 |
| 1 | Market viewer | Replayed prices on a chart, no login | E2a, E2, E3, E4, E11.1 to E11.3 |
| 2 | Live and personal | Register, log in, live watchlist | E1, E12, E5, E4.5, E11.4 to E11.6 |
| **3** | **Paper trading** | **First complete app: market orders** | **E6.1 to E6.7, E8, E11.7, E11.9**; right after it, admin: E17.1 to E17.3, E2.7, E17.6 ([ADR-018](../agent/decisions/ADR-018-admin-in-core.md)) |
| 4 | Limit orders | Limit orders filled by the order engine | E6.8 to E6.12, E7, E11.8; admin: E17.4, E17.5, E17.7 |
| 5 | Local Kubernetes | Whole app on a local cluster (kind) | E14a |

Alongside from Layer 3: E15 docs and demo, never cut, and E13 load test and metrics (Core since [ADR-019](../agent/decisions/ADR-019-load-test-in-core-extended-on-paper.md); all its inputs are merged). E9, E16, E10, E11b and E14b are design only: they are not built, and E15.6 writes them up as the final document's extensions chapter.

Administration (E17) is Core since [ADR-018](../agent/decisions/ADR-018-admin-in-core.md) (2026-12-13); the load test (E13) since [ADR-019](../agent/decisions/ADR-019-load-test-in-core-extended-on-paper.md) (2026-12-13).

Layer 3 is the first complete app, so stopping there still leaves a working product.

**Where agents can run in parallel**

- **Start at once:** E0.1, E0.7, E6.3 (money primitives) and E7.1 (order book) need nothing else.
- **After E0.1:** E0.2, E0.3 and E0.5 run in parallel. E0.4 follows E0.3, and E0.8 follows E0.4 and E0.5.
- **Layer 1 has four lanes** that only meet at the integration test E3.6: data prep (E2a), ingestion (E2), the pipeline (E3), and the API with the chart (E4, E11).
- **Longest chain**, which sets how early limit orders can finish: E0.3, E0.4, E3.2, E3.4, E6.5, E6.8, E6.10, E7.3, E7.5. E6.5 can start earlier against a Redis you seed by hand.
- **Cut order if time runs short** ([ADR-018](../agent/decisions/ADR-018-admin-in-core.md), [ADR-019](../agent/decisions/ADR-019-load-test-in-core-extended-on-paper.md)): E7 (fall back to E7.F), then E14a, then E13, then the Layer 4 half of E17 (E17.4, E17.5, E17.7). Never E15 (with E15.6), the money path (E6.3 to E6.5, E6.12), the Layer 3 half of E17 (E17.1 to E17.3, E2.7, E17.6) or a runnable main branch. The design-only epics are not in the cut order: they are not built.

## Layers 0 and 1: foundations, data and the price pipeline

After these two layers, replayed prices flow from files through Kafka into the database and onto a chart, with no login. Everything is Core scope.

### E0 Foundations

Folders: repo root, `contracts/`, `deploy/compose/`. Layer 0. Nothing depends on anything else here except as shown.

| ID | Sub-epic | Work package | Done when | Needs | Size · type |
|---|---|---|---|---|---|
| E0.1 | Repo | Repo skeleton | Folders from the domain table exist. Each service folder has a README and a `make test` target. Root `make up` and `make test` run, even if they do little yet. | none | S · infra |
| E0.2 | Contracts | Tick file format | Spec for the tick file: columns, integer price and quantity scales, time unit, per-symbol `seq`, sort order, manifest with checksums. A sample file and a validation script are included. | E0.1 | S · spec ★ |
| E0.3 | Contracts | Kafka event schemas | JSON Schemas for `ticks`, `order-events`, `anomalies` and the DLQ envelope. Keys (symbol, account id), partition counts and the versioning rule are written down. A schema check runs in CI. | E0.1 | M · spec ★ |
| E0.4 | Dev stack | Compose stack | `make up` starts one Kafka broker, two Postgres instances, TimescaleDB, Redis and object storage (MinIO). Health checks are green and the topics from E0.3 exist. | E0.1, E0.3 | M · infra ★ |
| E0.5 | Contracts | OpenAPI v0 | OpenAPI files for auth, market data, ledger, admin replay and stream ticket. Lint passes. The error format and cursor pagination are defined once and reused. | E0.1 | M · spec |
| E0.6 | CI | Minimal CI | A change in a folder builds, tests and lints that folder only. Contract lint runs. A broken schema fails the build. | E0.1 | S · infra |
| E0.6-md | CI | CI for pp-market-data (pilot) | `make lint test`, the contract-pin check and a secret scan run on every pull request and push to `main`; the pin job needs the `CONTRACTS_READ_TOKEN` secret. | E0.6, E0.10 | S · infra |
| E0.6-tr | CI | CI for pp-trading | The pilot's three workflows, for this repo. | E0.6-md | S · infra |
| E0.6-ie | CI | CI for pp-identity-edge | The pilot's three workflows, for this repo. | E0.6-md | S · infra |
| E0.6-web | CI | CI for pp-web | The pilot's three workflows, for this repo. | E0.6-md | S · infra |
| E0.7 | Decisions | Undecided topics written down | Short decision notes for repo structure, testing strategy and branch rules, plus an open-questions list for deployment and CI/CD. Nothing here is decided today. | none | S · docs |
| E0.8 | Verification | End-to-end smoke script | A script runs against the compose stack: registers a user, starts a replay, places a market order and checks the portfolio. It fails until Layer 3 exists, then serves as the acceptance check for Layer 3, E14a.6 and E14b.3. | E0.4, E0.5 | S · test ★ |
| E0.9 | Decisions | Separate contracts and service repositories | Record the target multi-repository topology and contract conformance policy. It creates no repository, release or CI workflow. | E0.3 | M · docs |
| E0.10 | Contracts | Contract pins | A pin in `contracts.version` is one exact `contracts/vX.Y.Z` naming an existing tag; one command checks every domain repo's pin; the CI recipe to fetch the pinned release is documented. The downloadable bundle with checksums is deferred (owner, 2026-11-10): the tag is the release. | E0.9 | S · infra |
| E0.11 | Verification | Platform contract compatibility report | Report each service's pinned and supported contract releases; an old release cannot retire before the report shows every affected service migrated. | E0.10; service adoption WPs. Deferred (owner, 2026-11-10) until services pin different releases | M · test |
| E0.14 | Contracts | Instrument seed format and replay-clock wording | `contracts/instruments/` format, schema and samples; bars and read-model wording follow ADR-017; released as `contracts/v0.4.0`. Added in Layer 1 planning (2026-11-10). | E0.5 | S · spec |
| E0.15 | Dev stack | Layer 1 app profile | `make -C deploy up-app` brings up ingestion, tick-writer, market-data-api and the dashboard on the E0.4 stack with a demo dataset; a check reads real bars and prices. Added in Layer 1 planning. | E0.4, E2.6, E3.2, E4.1, E11.1 and the rest of Layer 1 | M · infra |
| E0.16 | Contracts | Pin pp-market-data and pp-web to v0.4.0 | Both `contracts.version` files name `contracts/v0.4.0`; `check-pins` and CI green. Added in Layer 1 planning. | E0.14 | S · infra |
| E0.17 | Contracts | Tick validator accepts every positive 8-decimal value | `validate.mjs` accepts 0.50000000 and 0.10000000, still rejects zero, 9 decimals and negatives; released as `contracts/v0.4.1`. Added after the E2a.1 review. | E0.2 | S · spec |
| E0.24 | Dev stack | Ledger in compose | In `deploy/compose/`: `ledger-migrate` and `ledger` services from the E14a.2 image, with pg-ledger, Valkey, Kafka and market-data-api wired; the gateway's `ledger` cluster answers; Kafka for market-data-api (E17.4's relay); `checks/app.sh` (`make test-app`) places one market order through the gateway ([spec](../wp/E0.24.md)). Unblocks E13.2 and E13.5. | E14a.2, E17.4, E12.6 | M · infra |

### E2a Dataset prep tool

Folder `tools/dataset-prep/`, Python, Layer 1. Turns provider files into our tick format so nothing else depends on a provider.

| ID | Sub-epic | Work package | Done when | Needs | Size · type |
|---|---|---|---|---|---|
| E2a.1 | Format | Tick file library | Reads and writes the E0.2 format. A sample round-trips exactly, bad rows are rejected, and the manifest carries checksums. | E0.2 | S · logic |
| E2a.2 | Adapters | Binance trade adapter | Converts Binance aggregate-trade files to our ticks: integer scaling for 8 decimals, per-symbol `seq`, UTC microseconds. A golden-file test uses a small real sample. | E2a.1 | M · logic ★ |
| E2a.3 | Adapters | Download script | Fetches monthly files, resumes, verifies checksums, and prints a clear message when the host is unreachable. You run it yourself, since the agent sandbox may not reach the host. | E2a.1 | S · infra |
| E2a.4 | Adapters | Bars-to-ticks bridge (plan C) | Turns 1-minute candles into synthetic ticks, seeded and marked synthetic. Re-aggregating the ticks reproduces each candle's open, high, low and close exactly. | E2a.1 | M · logic |
| E2a.5 | Generator | Synthetic generator (plan D) | Seeded and deterministic for N symbols, with volatility clustering. The same seed gives byte-identical files. Property tests cover price above 0 and non-decreasing time. | E2a.1 | M · logic ★ |
| E2a.6 | Quality | Dataset check CLI | Reports time order, `seq` gaps, price at or below 0, duplicates and per-symbol counts. Exits non-zero on an error. | E2a.1 | S · test |
| E2a.7 | Catalogue | Instrument seed | Instrument file for the 30 to 50 real symbols: symbol, name, exchange, currency, tick size, status. The 500-symbol scale is a load-test multiplication (E13.1), not real data. | E2a.1 | S · logic |
| E2a.8 | Sources | Data source probe | A CLI probes every planned source (plans A to C) from the owner's machine and writes `report.json` and `report.md` with a plan A to D recommendation and a download estimate; offline fixtures pass with no network. Added by the owner (2026-11-10); its report picks the adapter WP. | none | M · infra ★ |

### E2 Ingestion and replay

Folder `services/ingestion/`, Go, Layer 1. Requirements FR-8.

| ID | Sub-epic | Work package | Done when | Needs | Size · type |
|---|---|---|---|---|---|
| E2.1 | Reading | Tick file reader | Streams files from disk or object storage and merges symbols in time order. A 1 GB file reads in constant memory. | E0.2 | M · logic ★ |
| E2.2 | Pacing | Replay scheduler | Plays at 1x to 100x from tick timestamps without drift. Pause, resume and speed changes take effect within one tick interval. Tested with a fake clock. | E2.1 | M · concurrency ★ |
| E2.3 | Publishing | Kafka producer wrapper | Idempotent, `acks=all`, key = symbol, keeps the file's `seq`. A bounded queue gives back-pressure. Rate and queue depth are exposed as metrics. | E0.3, E0.4 | M · logic |
| E2.4 | Publishing | Validation and DLQ | An invalid tick goes to `ticks.dlq` with a reason and valid ticks carry on. Counts are exposed. | E2.3 | S · logic |
| E2.5 | Control | Replay control API | Start, pause, resume, stop and set speed. The state machine rejects illegal transitions. Admin only, enforced by the gateway. | E2.2 | S · logic |
| E2.6 | Ops | Health and metrics | `/healthz`, ticks per second, producer queue depth, current replay position. | E2.2 | S · infra |
| E2.7 | Control | In-service permission check (E17's Layer 3 half, ADR-018) | Ingestion verifies the JWT with auth's keys and requires `replay:control` on the control API (ADR-016 defense in depth). Added in Layer 1 planning, because E2.5 ships without auth. | E2.5, E1.4 | S · security |

### E3 Tick pipeline

Folder `services/tick-writer/` (Go) plus its migrations, Layer 1. Requirements FR-4, write side.

| ID | Sub-epic | Work package | Done when | Needs | Size · type |
|---|---|---|---|---|---|
| E3.1 | Storage | Timescale schema | Migrations create the ticks hypertable with a unique `(symbol, ts, seq)`, a 1-minute continuous aggregate, 5-minute and 1-day rollups, compression after 7 days and retention at 90 days (both off by default and configurable, per ADR-017). Verified on a real database. | E0.4 | M · sql ★ |
| E3.2 | Consumer | Consumer harness | Consumer group with manual commit after processing, cooperative rebalancing, and a shutdown that flushes pending work. | E0.3, E0.4 | M · concurrency |
| E3.3 | Writer | Batched inserter | Flushes at 5,000 rows or 200 ms. Uses `ON CONFLICT DO NOTHING`. Redelivering a batch leaves the row count unchanged. | E3.1, E3.2 | M · sql ★ |
| E3.4 | Cache | Latest-price updater | Writes the latest price per symbol to Redis only when the tick is newer by time and `seq`. Writes are pipelined. | E3.2 | S · logic |
| E3.5 | Quality | Data-quality rules | A price at or below 0, or an implausible timestamp, goes to `ticks.dlq` with the reason. | E3.2 | S · logic |
| E3.6 | Verification | Replay integration test | Replay N ticks, kill the writer midway, restart it. The row count equals N with no duplicates, and the latest price matches the last tick. | E2.3, E3.3, E3.4 | M · test ★ |

### E4 Market data API

Folder `services/market-data-api/`, .NET, Layers 1 and 2. Requirements FR-2 and FR-4, read side.

| ID | Sub-epic | Work package | Done when | Needs | Size · type |
|---|---|---|---|---|---|
| E4.1 | Catalogue | Instrument search | Seeded from E2a.7. Prefix and fuzzy search with cursor pagination, p95 under 100 ms on the seeded data. | E0.5, E2a.7, E3.1 | M · sql |
| E4.2 | Catalogue | Instrument detail | Returns the instrument with its latest price and day change. | E4.1, E3.4 | S · logic |
| E4.3 | Prices | Latest prices | Up to 50 symbols from Redis with an `asOf` time. An unknown symbol is reported, not an error for the whole call. | E3.4 | S · logic |
| E4.4 | Bars | Bars endpoint | 1-minute, 5-minute and 1-day bars. `from`, `to`, `limit` up to 1000, cursor = bar start. The open bar carries `final=false`. | E3.1 | M · sql ★ |
| E4.5 | Personal | Watchlists | Create, read, update and delete per user from the token, with a symbol limit. | E1.4 | S · logic |

## Layers 2 and 3: identity, live prices and paper trading

After Layer 3 a user can register, watch live prices and place market orders: the first complete app. Everything is Core scope.

### E1 Identity

Folder `services/auth/`, .NET, Layer 2. Requirements FR-1. Security-critical, so review these WPs more closely than the rest.

| ID | Sub-epic | Work package | Done when | Needs | Size · type |
|---|---|---|---|---|---|
| E1.1 | Data | Auth database | Migrations for users and refresh tokens. The admin user is seeded from environment variables. | E0.4 | S · sql |
| E1.2 | Accounts | Register | Email is unique, the password has at least 10 characters and is hashed with argon2id. A duplicate email gives a clean error. No password is ever logged. | E0.5, E1.1 | S · security |
| E1.3 | Tokens | Login and access token | Returns a 15-minute JWT and a 7-day refresh token stored hashed. A wrong password and an unknown email look identical to the caller. | E1.2 | M · security |
| E1.4 | Tokens | Roles and public keys | Roles `trader` and `admin`. Admin routes reject trader tokens. A public-key endpoint lets other services verify tokens locally (a proposed way to share keys). | E1.3 | S · security |
| E1.5 | Tokens | Refresh rotation and logout | Each refresh issues a new token and invalidates the old one. Logout revokes. A reused old token is rejected. Two concurrent refreshes with one token give exactly one success. | E1.3 | M · security ★ |
| E1.6 | Stream | Stream ticket | `POST /stream-ticket` stores a one-time ticket in Redis for 30 seconds, bound to the user and rate limited. | E1.3, E0.4 | S · security |

### E12 API gateway

Folder `services/gateway/`, .NET with YARP, Layer 2. Not listed as an epic before; it is small but everything else sits behind it.

| ID | Sub-epic | Work package | Done when | Needs | Size · type |
|---|---|---|---|---|---|
| E12.1 | Routing | Routes | Routes to auth, market data, ledger and the ingestion admin API. An unknown path returns 404. One health endpoint reports all backends. | E0.5 | S · infra |
| E12.2 | Security | Token check and role policy | Verifies the JWT with the keys from E1.4. Admin routes need the `admin` role. Invalid or expired tokens get 401. | E1.4, E12.1 | M · security |
| E12.3 | Cross-cutting | CORS and request id | CORS is limited to the dashboard origin. A request id is created and passed to every backend. | E12.1 | S · infra |
| E12.6 | Routing | Ingestion's health | `GET /health` asks ingestion's open `/healthz` (ops port 9101) instead of `/status`, which needs an admin token since E2.7, so it can be 200 again ([spec](../wp/E12.6.md)). Blocks E0.24. | E12.1, E2.7 | S · infra |

### E5 Stream gateway

Folder `services/stream-gateway/`, Go, Layer 2. Requirements FR-3. The place where fan-out is the real scaling problem.

| ID | Sub-epic | Work package | Done when | Needs | Size · type |
|---|---|---|---|---|---|
| E5.1 | Connection | SSE endpoint | Accepts a ticket and consumes it atomically (`GETDEL`). Checks `Origin`. Sends a heartbeat every 20 seconds. Ends the session after 1 hour. | E1.6 | M · security |
| E5.2 | Connection | Subscription limits | At most 20 symbols per connection and 3 connections per user. A clear error for the 21st symbol or the 4th connection. | E5.1 | S · logic |
| E5.3 | Fan-out | Price hub | Consumes `ticks` and routes each tick to the connections subscribed to that symbol. One slow client never blocks another. | E5.1, E0.3 | M · concurrency ★ |
| E5.4 | Fan-out | Conflation | Per client, the newest price per symbol every 250 ms. A fake-clock test shows at most 4 messages per second per symbol. | E5.3 | M · concurrency ★ |
| E5.5 | Protection | Slow-consumer rules | Bounded buffer per client, write deadline, disconnect on overflow. A stalled client is dropped while the others keep receiving. | E5.3 | M · concurrency ★ |
| E5.6 | Orders | Order event channel | Consumes `order-events` and routes to the owner's connections. Events are never dropped and carry a rising sequence id. | E5.1, E6.6 | M · logic |

### E6 Ledger and orders

Folder `services/ledger/`, .NET, Layers 3 and 4. Requirements FR-5. The money path: E6.1 to E6.7 are Layer 3, E6.8 to E6.12 are Layer 4. Which guard prevents overspending (row lock, isolation level or version column) is still an open design choice; E6.12 records the decision.

| ID | Sub-epic | Work package | Done when | Needs | Size · type |
|---|---|---|---|---|---|
| E6.1 | Data | Ledger schema | Migrations for accounts, orders, fills, ledger entries, positions, outbox and idempotency keys. Money columns are integers or `NUMERIC`. Constraints forbid negative cash and a second fill for one order. | E0.4 | M · sql ★ |
| E6.2 | Data | Lazy account creation | The first authenticated call creates the account with 100,000 virtual USD. Parallel first calls create exactly one. | E6.1, E1.4 | S · sql |
| E6.3 | Money | Money primitives | Money and quantity types with fixed scales, slippage in basis points, fixed rounding rules, and no float anywhere. Property tests cover the arithmetic. | none | S · logic ★ |
| E6.4 | Orders | Idempotency-Key handling | On `POST /orders`: an in-flight duplicate gets 409, a completed duplicate replays the stored response, the same key with another body is rejected. The key is stored in the same transaction as the order. | E6.1 | M · logic ★ |
| E6.5 | Orders | Market order flow | One transaction: check the key, lock the account row, validate, take the latest price from Redis plus slippage, write the order, fill, ledger entries, position and outbox row. A sell cannot exceed owned shares. | E6.1, E6.3, E6.4, E3.4 | L · logic ★ |
| E6.6 | Orders | Outbox relay | Publishes outbox rows to `order-events` in order. A crash between the write and the publish never loses an event. Duplicates are allowed. | E6.1, E0.3 | M · logic |
| E6.7 | Orders | Order queries | Get by id and a list with status filter and cursor. Every endpoint checks the order belongs to the caller. | E6.5 | S · security |
| E6.8 | Limit orders | Create limit order | Validates tick size and quantity limits. A buy reserves cash, a sell commits shares. The order stays `open`. | E6.5 | M · logic |
| E6.9 | Limit orders | Cancel | A conditional update from `open` to `cancelled` releases the reservation. A cancel racing a fill has exactly one winner. | E6.8 | M · concurrency ★ |
| E6.10 | Limit orders | Internal fill endpoint | Idempotent fill for the order engine: conditional update plus a unique fill. A buy fills at the lower of limit and tick price, a sell at the higher. A repeated call changes nothing. | E6.8 | M · logic ★ |
| E6.11 | Limit orders | Open-orders snapshot | Internal paged endpoint returning all open limit orders, for the engine's rebuild. | E6.8 | S · sql |
| E6.12 | Safety | Overspend test suite | Parallel orders on one account never push cash below zero. The chosen guard is documented. | E6.5 | M · test ★ |

### E8 Portfolio

Inside `services/ledger/`, read-only, Layer 3. Requirements FR-6. Starts once the E6 schema is frozen.

| ID | Sub-epic | Work package | Done when | Needs | Size · type |
|---|---|---|---|---|---|
| E8.1 | Summary | Account summary | Cash, reserved cash, positions value and equity from one consistent read. | E6.5 | S · sql |
| E8.2 | Positions | Positions and unrealized P&L | Quantity, average cost, market value at the latest price and unrealized P&L. Tests use hand-computed examples. | E6.5, E3.4 | M · logic ★ |
| E8.3 | Positions | Realized P&L | Average-cost realized P&L per sell, including partial sells. A table of buy and sell sequences drives the tests. | E8.2 | M · logic ★ |
| E8.4 | History | Order and fill history | Cursor-paginated, newest first. | E6.5 | S · sql |

### E11 Dashboard

Folder `web/dashboard/`, Angular, Layers 1 to 4. Core screens only; extras are E11b.

| ID | Sub-epic | Work package | Done when | Needs | Size · type |
|---|---|---|---|---|---|
| E11.1 | Shell | App skeleton | Angular workspace, routing, an API client generated from OpenAPI, and environment config. Builds and serves inside compose. | E0.5 | M · ui |
| E11.2 | Market | Instrument list and search | A search box and results. Selecting a symbol opens its page. | E11.1, E4.1 | S · ui |
| E11.3 | Market | Price chart | Chart with a 1m, 5m and 1d switch from the bars endpoint. The last bar updates from latest prices. | E11.2, E4.4 | M · ui ★ |
| E11.4 | Auth | Login screens | Register, log in and log out. Refresh happens silently. Protected routes redirect to login. | E11.1, E1.3, E1.5 | M · ui |
| E11.5 | Live | Stream client | Gets a ticket and opens an `EventSource`. Reconnects with backoff, jitter and a fresh ticket. After a reconnect it re-fetches order state over REST. Unit-tested with a fake `EventSource`. | E11.4, E5.1 | M · ui ★ |
| E11.6 | Live | Watchlist with live prices | Add and remove symbols. Prices update live, and a changed list reconnects the stream. | E11.5, E4.5 | S · ui |
| E11.7 | Trading | Order ticket | Market and limit forms. One idempotency key per submit attempt, reused on retry. Error states are shown. | E11.4, E6.5 | M · ui |
| E11.8 | Trading | Orders list and cancel | Orders with live status from order events, and a cancel button. | E11.7, E6.7, E5.6 | S · ui |
| E11.9 | Portfolio | Portfolio screen | Summary, positions, P&L and history. | E8.1, E8.2, E8.3, E8.4 | M · ui |

## Layers 4 and 5: limit orders, local Kubernetes and the written deliverable

Layer 4 adds the order engine for limit orders. Layer 5 runs the whole app on local Kubernetes. Documentation and the demo run alongside from Layer 3 and are never cut; so does the load test (E13), which can be cut.

### E7 Order engine

Folder `services/order-engine/`, Go, Layer 4. Requirement 5.13. Built last in the Core.

| ID | Sub-epic | Work package | Done when | Needs | Size · type |
|---|---|---|---|---|---|
| E7.1 | Book | Order book structure | Per-symbol buy and sell limit orders sorted by price. Insert, remove and "all orders crossed by price P" are efficient. Property tests compare it with a naive scan. | none | M · logic ★ |
| E7.2 | Triggering | Tick consumer and trigger loop | Consumes `ticks` and collects the orders each tick crosses. Ticks at or below the last seen `seq` for a symbol are ignored. | E7.1, E0.3 | M · concurrency |
| E7.3 | Fills | Fill client | Calls the E6.10 endpoint with a key derived from the order id. Retries with backoff and a circuit breaker. An "already filled" answer counts as success. | E7.2, E6.10 | M · logic |
| E7.4 | Recovery | Book rebuild | On start, loads open orders from E6.11, then applies `order-events` (opened, cancelled, filled). No order is missing and none is phantom after a restart. | E7.1, E6.11, E6.6 | M · logic ★ |
| E7.5 | Verification | Race and restart test | Duplicate ticks, a restart midway and cancel-versus-fill races all end with exactly one fill per order and correct cash. | E7.3, E7.4, E6.9 | M · test ★ |
| E7.F | Fallback | Naive trigger in the Ledger | Used only if E7 slips. Inside `services/ledger/`, a timer scans open limit orders against the latest prices. If that slips too, the app stays market-only. | E6.10 | M · logic |

### E14a Local Kubernetes

Folder `deploy/k8s/` plus a Dockerfile per service, Layer 5.

| ID | Sub-epic | Work package | Done when | Needs | Size · type |
|---|---|---|---|---|---|
| E14a.1 | Images | Go service images | Multi-stage, non-root images with a health check for the four Go services. | E2.6, E3.2, E5.1, E7.2 | S · infra |
| E14a.2 | Images | .NET service images | The same for auth, gateway, market data and ledger. Auth, gateway and market data got theirs in E1.7, E0.19 and E0.15; the WP builds the ledger's, pulled forward for the E13 load test ([spec](../wp/E14a.2.md)). | E1.1, E12.1, E4.1, E6.1 | S · infra |
| E14a.3 | Images | Python and web images | Dataset prep tool, and the Angular build served by nginx. | E11.1, E2a.1 | S · infra |
| E14a.4 | Cluster | kind cluster and base manifests | A script creates the cluster. A Kustomize base has a Deployment, Service, probes, config and secrets per service. | E14a.1, E14a.2, E14a.3 | M · infra |
| E14a.5 | Cluster | Dependencies in the cluster | Kafka, Postgres, TimescaleDB, Redis and MinIO run with persistent volumes. Topics and migrations run as jobs. | E14a.4 | M · infra |
| E14a.6 | Cluster | Local overlay and smoke test | `make k8s-up` brings up the whole app. The end-to-end script from E0.8 passes against it. | E14a.5, E0.8 | M · test ★ |

### E15 Documentation and demo

Folder `docs/`, Core, working from Layer 3 onward. Never cut: these are the graded deliverables.

| ID | Sub-epic | Work package | Done when | Needs | Size · type |
|---|---|---|---|---|---|
| E15.1 | Architecture | Diagrams | Context and container diagrams in PlantUML match the code. Sequence diagrams exist for a market order, a limit order, a stream reconnect and a replay. They render at plantuml.com. | E0.1 | S · docs |
| E15.2 | Decisions | Decision records | One page per key choice (database per service, Kafka, SSE, money as integers, idempotency), each naming the rejected alternative. | E0.7 | S · docs |
| E15.3 | API | API reference | Generated from the OpenAPI files and committed to `docs/`. | E0.5 | S · docs |
| E15.4 | Demo | Demo scenario and seed | A scripted scenario with seeded users and a chosen replay speed, plus a rehearsal checklist. | E0.8 | S · docs |
| E15.5 | Deliverable | Final document and video | The document with every required section, and the video storyboard and recording. | all Core | M · docs |
| E15.6 | Deliverable | Extensions chapter | The final document's section on how the system could be extended: E9, E10, E11b, E14b and E16, each with what it adds, where it fits the architecture and what it would cost, written from the design-only tables below and their ADRs ([ADR-019](../agent/decisions/ADR-019-load-test-in-core-extended-on-paper.md)). | E15.1 | S · docs |

### E13 Load test and metrics

Core since [ADR-019](../agent/decisions/ADR-019-load-test-in-core-extended-on-paper.md), alongside Layers 3 to 5 like E15; every input is merged, so it can start now. Shows the capacity numbers hold, or shows where they don't. One folder per WP. Ingestion and tick-writer already serve `/metrics` (ingest counters, the tick-writer's consumer lag). Grafana and k6 run as unmodified images in a dev-only compose profile (ADR-019 point 4).

| ID | Sub-epic | Work package | Done when | Needs | Size · type |
|---|---|---|---|---|---|
| E13.1 | Load | Symbol multiplication | In `market-data/ingestion/`: a load mode multiplies symbols to reach 100,000 ticks per second, with the output marked synthetic. | E2.3 | M · logic |
| E13.2a | Metrics | Stream gateway metrics | In `identity-edge/stream-gateway/`: `/metrics` with open connections, events sent and slow-consumer drops. | E5.4, E5.6 | S · infra |
| E13.2b | Metrics | Ledger metrics | In `trading/ledger/`: `/metrics` with order latency from request to fill as a histogram. | E6.5 | S · infra |
| E13.2 | Metrics | Prometheus and Grafana | In `deploy/compose/`: a compose profile with Prometheus and Grafana shows ingest rate, consumer lag, stream connections and order latency on one dashboard. | E13.2a, E13.2b, E2.6, E3.2 | M · infra |
| E13.3 | Load | SSE client swarm | In `tools/sse-swarm/`: a Go tool opens 5,000 SSE connections and reports delivery latency and memory use. | E5.4 | M · test ★ |
| E13.4 | Load | REST load scripts | In `tools/load-rest/`: k6 scripts for market orders and bars, reporting p95. | E6.5, E4.4 | S · test |
| E13.5 | Report | Capacity report | In `docs/`: a table of estimated against measured numbers, with the bottleneck named. Rates come from `ingestion_ticks_published_total` (acknowledged), never "published minus synthetic" (E13.1's synthetic counter counts at queueing). | E13.1 to E13.4 | S · docs |

### E17 Administration

Core since [ADR-018](../agent/decisions/ADR-018-admin-in-core.md). One folder per WP; contract first. The first five come right after Layer 3, the last three with Layer 4.

| ID | Sub-epic | Work package | Done when | Needs | Size · type |
|---|---|---|---|---|---|
| E17.1 | Contracts | Admin API | OpenAPI for the admin user list, ban and unban, and instrument disable and enable; `users:manage` and `instruments:manage` become issued permissions; an instrument-status event schema (ADR-018 D1). Lint and the contract checks pass. | ADR-018 | M · spec |
| E17.2 | Auth | Ban and unban | In `identity-edge/auth/`: `admin` gets `users:manage`; a ban sets `status = banned` and revokes every refresh-token family of the user; unban sets `active`; an admin user list, cursor-paginated. An admin cannot ban themselves. | E17.1 | M · security |
| E17.3 | Gateway | Admin routes | Routes and per-route permissions for the new admin operations; negative tests for trader tokens. | E17.1 | S · security |
| E2.7 | Control | Ingestion's own check | (in E2 above) | E2.5, E1.4 | S · security |
| E17.6 | Admin | Replay control screen | Start, pause, resume, stop and speed from the UI, visible only with `replay:control` (was E11b.1). | E2.5, E11.4 | S · ui |
| E17.4 | Market data | Instrument disable and enable | In market-data-api: an `instruments:manage` endpoint changes the status and publishes the change (ADR-018 D1). Served at `/admin/instruments/{symbol}/disable` and `/enable`: the gateway removes only `/api` (E17.3), unlike the public `/instruments…` routes. | E17.1 | M · logic |
| E17.1a | Deploy | Compacted instrument-status topic | In `deploy/compose/`: the topic script applies `cleanup.policy=compact` from `topics.yaml`'s `cleanup:` field, and its verify mode checks it (follow-up of E17.1's review). | E17.1 | S · infra |
| E17.5 | Ledger | Refuse disabled instruments | The ledger keeps a local copy of instrument status from the event and refuses new orders for a disabled one with `instrument-disabled`; it is not ready until it has caught up to the topic's end (contracts `events/VERSIONING.md`). Money path rules apply. | E17.4, E17.1a, E6.5 | M · logic |
| E17.7 | Admin | Users and instruments screens | The user list with ban and unban, the instrument list with disable and enable, each visible only with its permission. | E17.2, E17.3, E17.4 | M · ui |

## Design-only epics (formerly Extended)

Not built ([ADR-019](../agent/decisions/ADR-019-load-test-in-core-extended-on-paper.md)). Their tables stay as the design, and E15.6 writes them up as the final document's extensions chapter. E13 moved to Core. If time ever remains after Layer 5, any of these can become a WP again with the owner's OK.

### E9 ML helper

Folder `services/ml/`, Python. Requirements FR-7. The class ML project is a separate piece of work (mushroom classification with decision trees), so this epic is a small stand-alone feature with no learned model required. A later, optional idea is reusing the decision-tree code on discretized market features to label a volatility regime.

| ID | Sub-epic | Work package | Done when | Needs | Size · type |
|---|---|---|---|---|---|
| E9.1 | Models | EWMA volatility | A pure function over 1-minute returns. Known-answer tests pass. | E0.3 | S · logic ★ |
| E9.2 | Models | Rolling z-score detector | Flags returns beyond k standard deviations on a rolling window. A series with injected spikes is caught, with a bounded false-positive rate. | E0.3 | S · logic ★ |
| E9.3 | Service | Stream processor | Consumes `ticks`, builds 1-minute returns and publishes `AnomalyFlagged` to `anomalies`. Safe to restart. | E9.2, E0.4 | M · logic |
| E9.4 | Service | Forecast and anomaly endpoints | `GET /instruments/{symbol}/forecast` and `/anomalies?from=`. The forecast refreshes daily. | E9.1, E9.3 | M · logic |
| E9.5 | Safety | Graceful degradation | In `services/market-data-api/`: 300 ms timeout and a circuit breaker, returning `available=false`. Trading and streaming are unaffected when ML is down. | E9.4, E4.2 | S · logic ★ |
| E9.6 | Delivery | Anomaly push | In `services/stream-gateway/`: forwards `anomalies` to clients subscribed to that symbol. | E5.3, E9.3 | S · logic |

### E16 Hardening

Folders `services/ledger/`, `services/stream-gateway/`.

| ID | Sub-epic | Work package | Done when | Needs | Size · type |
|---|---|---|---|---|---|
| E16.1 | Integrity | Nightly reconciliation | A job checks that cash equals the sum of ledger entries and positions equal fills, and reports mismatches. A planted error is detected. | E6.5 | M · sql ★ |
| E16.2 | Streaming | Resume after reconnect | `Last-Event-ID` resume for order events inside a replay window. | E5.6 | M · logic |

### E10 Leaderboard

Folder `services/leaderboard/`, .NET, plus small changes elsewhere. Requirements FR-9. Not part of the minimal product.

| ID | Sub-epic | Work package | Done when | Needs | Size · type |
|---|---|---|---|---|---|
| E10.1 | Clock | Simulated market clock | Ingestion publishes the replay clock on `market-clock`, aware of pause and speed. | E2.2 | S · logic |
| E10.2 | Identity | Display name | In `services/auth/`: a public display name separate from the email. | E1.3 | S · logic |
| E10.3 | Scoring | Equity at one snapshot | Values all accounts at the same price snapshot. Score = (end equity − start equity) / start equity, tested with hand-made accounts. | E8.1, E10.1 | M · logic ★ |
| E10.4 | Serving | Snapshot job and ranking | Every 5 minutes and at period close, writes a Redis sorted set and Postgres history. Only accounts with at least one fill in the period are ranked. | E10.3 | M · logic |
| E10.5 | Serving | Leaderboard endpoint | `GET /leaderboard?period=` returns the top 50 and the caller's own rank, showing display names only. | E10.4, E10.2 | S · logic |

### E11b Dashboard extras

Folder `web/dashboard/`.

| ID | Sub-epic | Work package | Done when | Needs | Size · type |
|---|---|---|---|---|---|
| E11b.1 | Admin | Replay control screen | Moved to Core as E17.6 ([ADR-018](../agent/decisions/ADR-018-admin-in-core.md)). | | |
| E11b.2 | Insight | Anomaly and forecast panel | Shows flags and forecasts with the text "informational only, not financial advice" next to each. | E9.4, E9.6 | S · ui |
| E11b.3 | Ranking | Leaderboard page | Weekly, monthly and all-time tabs and the caller's rank. | E10.5 | S · ui |

### E14b GCP deployment

Folder `deploy/terraform/` and a `gcp` Kustomize overlay.

| ID | Sub-epic | Work package | Done when | Needs | Size · type |
|---|---|---|---|---|---|
| E14b.1 | Terraform | Project and network | Terraform creates the network, an image registry and a GKE Autopilot cluster in an EU region. `terraform plan` is clean. | E14a.4 | M · infra |
| E14b.2 | Terraform | Data services | A recorded decision and its implementation for Postgres, Redis, Kafka and TimescaleDB (check which managed services support the TimescaleDB extension before choosing). | E14b.1 | M · infra |
| E14b.3 | Overlay | GCP overlay and deploy | Images are pushed, the app is reachable through a load balancer, and the end-to-end script passes. | E14b.2, E14a.6 | M · infra |
| E14b.4 | Cost | Budget alert and teardown | A budget alert exists and one command destroys everything. | E14b.1 | S · infra |

## Backlog and the WP spec template

The backlog is documented in the design but not planned. Any of these can become a WP later; none is needed for the minimal product.

| Item | Requirement |
|---|---|
| Ban and unban users: moved to Core as E17.2 (ADR-018); freezing the account comes after Layer 4 | 1.6 |
| Rate limit on login and register | 1.8 |
| Disable and enable an instrument: moved to Core as E17.4, E17.5 (ADR-018) | 2.4 |
| Graceful drain on deploy | 3.11 |
| Internal query for recent raw ticks | 4.7 |
| Replay checkpoint across restarts | 8.4 |
| One live data adapter (Alpaca IEX or Binance) | 8.6 |
| Equity curve from daily snapshots | 6.5 |
| CSV export of fills | 6.7 |
| Flat commission per order | 5.10 |
| Stop orders | 5.15 |
| Persisted anomaly flags | 7.5 |
| Versioned model artifacts | 7.6 |
| SMA-crossover backtest report | 7.7 |
| Cold-tier archive job (Parquet export) | design only |

**Spec template.** The template now lives in [docs/wp/_template.md](../wp/_template.md) (extended with the base tag, critical-area and result sections). Copy it to `docs/wp/<ID>.md` before handing a WP to an agent.

**Next step.** Pick the 8 starter WPs, expand each into a spec file with real acceptance checks, and run the baseline agent on them before any comparison.
