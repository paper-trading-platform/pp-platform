# Local compose stack

`docker-compose.yml` defines portable service topology. `docker-compose.local.yml` adds
local ports and runtime configuration; `deploy/Makefile` applies both files. Copy
`.env.example` to `.env`, replace its dummy values with local-only secrets, then run
`make -C deploy up`. `make -C deploy test` verifies container health, Kafka topics,
TimescaleDB setup, and the S3 bucket.

| Service | Host address | Purpose |
|---|---|---|
| Kafka | `localhost:29092` | Event broker |
| Auth PostgreSQL | `localhost:5433` | Identity service database |
| Ledger PostgreSQL | `localhost:5434` | Ledger service database |
| TimescaleDB | `localhost:5435` | Tick-writer and market-data databases |
| Valkey | `localhost:6379` | Cache and ticket store |
| SeaweedFS S3 | `http://localhost:8333` | Tick object storage (path-style S3 API) |

`check.sh` is only the checklist. The checks themselves are `init/kafka-topics.sh verify`,
`init/seaweedfs-bucket.sh verify` and `checks/timescale.sql`; add new checks there.

The `nuke` target deletes local volumes after an interactive confirmation.

Kafka disables automatic topic creation. Its init job creates every topic in
`contracts/events/topics.yaml` using the configured replication factor (1 locally;
set `KAFKA_TOPIC_REPLICATION_FACTOR=3` in a cloud override). The `ticks` topic is
also capped by both retention time and bytes. This is a local-only capacity override
of the E0.3 contract's replay retention; the check verifies the exact values resolved
from `.env`.

**Compacted topics (E17.1a).** A topic whose entry in `contracts/events/topics.yaml` says
`cleanup: compact` (today `instrument-status`) gets `cleanup.policy=compact`. A topic without
`cleanup:` is `delete`, Kafka's default; any other value fails the init job, naming the topic.
The init job creates a new topic with its policy and, for a topic that already exists, sets the
policy in place with `kafka-configs.sh --alter` (the topic is not deleted and its data stays). So a
stack whose `instrument-status` was made before this change (created, but not compacted) is fixed by
the next `make -C deploy up`. Retention is unchanged
(it is harmless under compaction). `verify` checks the policy of every topic: a compacted topic must
say exactly `compact` (`compact,delete` fails), and a `delete` topic must show `delete` or nothing. To check one by hand:

```bash
docker compose -p compose --env-file compose/.env -f compose/docker-compose.yml -f compose/docker-compose.local.yml \
  exec kafka /opt/kafka/bin/kafka-topics.sh --bootstrap-server kafka:9092 --describe --topic instrument-status
# Configs: cleanup.policy=compact,retention.ms=...
```

Kafka prints only the configs that were set. After `make -C deploy up` every topic shows its policy
(`create` sets `delete` explicitly too); a topic that was never altered shows no `cleanup.policy`.
The unit checks of the topic script need no Docker and no broker: `make -C deploy test-unit`
(`compose/tests/kafka-topics.sh`, with fixtures in `compose/tests/fixtures/`). `make -C deploy test`
runs them first.

## The application profile (E0.15)

`docker-compose.app.yml` adds the Layer 1 services on top of the dependency stack: `tick-writer-migrate` and
`market-data-api-migrate` (one-shot jobs), `tick-writer`, `market-data-api`, `ingestion` and `dashboard`. The build contexts are the
domain repos inside the umbrella (`market-data/`, `web/`), so run `make clone` in the umbrella first.

```bash
make -C deploy up-app     # dependency stack + demo data + the services; returns when everything is healthy or completed
make -C deploy test-app   # real checks: bars, prices, the API, the dashboard, no duplicate ticks
make -C deploy down       # stops everything; the volumes stay, so ticks survive
```

- **Order, by health and completion, never by sleeping:** the databases and Kafka (`make up`), then the two migrations, then
  `tick-writer` and `market-data-api`, then `ingestion`, which autostarts the replay at boot (`REPLAY_AUTOSTART_DATASET`).
- **Demo data:** `make -C deploy demo-data` (run by `up-app`) writes `data/datasets/demo-synth` (3 symbols, 1 UTC day, seed 7) with
  the generator of E2a.5 and its `instruments.json` (E2a.7), unless it exists. It needs `uv`. `data/` is gitignored.
- **Host ports:** only `market-data-api` (`MARKET_DATA_API_PORT`, 8080) and the dashboard (`DASHBOARD_PORT`, 8088). The replay's
  control API (ingestion :8081) is not published and needs an admin token with `replay:control` since E2.7: use it through the
  gateway (`/api/admin/replay/*`). The replay state without a token is on the ops port
  (`docker compose ... exec ingestion wget -qO- http://127.0.0.1:9101/healthz`).
- **Another dataset:** set `REPLAY_DATASET` (and `REPLAY_SPEED`, 1 to 100) in `compose/.env`, for example `binance-2025-11_2026-10`
  from the first real run, make sure its folder has an `instruments.json` (`make first-real STEP=instruments` in
  `market-data/dataset-prep`), and run `make -C deploy up-app` again. A replay is pushed through the same pipeline: ticks are
  stored once (the table's unique key), so starting it twice never duplicates anything.
- **Replay clock (ADR-017):** `price:latest:<SYMBOL>` only moves forward. Replaying an *older* dataset after a newer one
  stores its ticks and bars but does not move the latest price, so the dashboard shows no live movement for it; reset with
  `make -C deploy nuke` (it deletes all volumes after a confirmation).
- **The root `make up` stays the dependency stack only.** The dashboard is at `http://localhost:8088/market`.
- **Passwords in connection URLs:** `TICKWRITER_DB_PASSWORD` goes into a `postgres://` URL, so use letters, digits, `-`, `_`
  and `.` only (no `@`, `:`, `/`, `?`, `#` or `%`).

## Auth and the gateway (E0.19)

`make -C deploy up-app` also starts `auth-migrate` (one-shot: migrations and the first admin), `auth` and `gateway`:

| Service | Address | Notes |
|---|---|---|
| gateway | `http://localhost:8089` (`GATEWAY_PORT`) | the contract's paths (`/api/auth/...`, `/api/market/...`, `/api/ledger/...`, `/api/admin/replay/...`); checks tokens and permissions; `/health` is 200 when auth, market-data-api, the ledger and ingestion are all up |
| auth | not published | reached by the gateway and the dashboard over the `edge` network (alias `auth-edge`) |

- **Secrets:** `make -C deploy app-secrets` (run by `up-app`) writes `ADMIN_EMAIL`, `ADMIN_PASSWORD` and `AUTH_JWT_PRIVATE_KEY_PEM` to your `compose/.env` (gitignored) when they are missing, and never changes a value that is set. The admin sign-in is the first two. Nothing secret is printed.
- **Trust:** auth believes `X-Forwarded-For` only from the `edge` subnet (`EDGE_SUBNET`, default `172.30.0.0/24`), which holds auth, the gateway and the dashboard. If the subnet clashes with a network of yours, change `EDGE_SUBNET` in `.env`.
- **The dashboard** sends everything under `/api/` through the gateway (`GATEWAY_UPSTREAM`, E11.10) and learns the stream URL from `/config.json` (`STREAM_BASE_URL`, which follows `STREAM_PORT`). The old `/api/market-data/` path to the market-data API still works (deprecated).
- `make -C deploy test-app` checks all of it against the running stack: register, sign in, `/me`, trader 403 and admin 200 on the replay control, a stream ticket in Valkey (TTL, the user's id, `GETDEL` once), refresh rotation and reuse, and that a peer outside the edge network cannot choose its own client address.
- **Local development only:** the secrets are in the environment of the containers, so `docker inspect` and `docker compose config` show them (do not paste their output anywhere); Kubernetes will use secrets or a file mount. Every published port is bound to `127.0.0.1`, so nothing here is reachable from other machines (Valkey and the databases have no password beyond the ones in `.env`).
- If you clear `ADMIN_PASSWORD` in `.env` while the auth database volume survives, `app-secrets` makes a new password but the old admin stays in the database: run `make -C deploy nuke`, or reset that admin's password.
- The edge subnet also contains the network's gateway address (`.1`); on Linux a process on the host can reach the containers from it. For a local stack that is fine; a stricter setup gives the three services fixed addresses and trusts only those.

## The stream gateway (E0.21)

`make -C deploy up-app` also starts `stream-gateway`, the SSE service that sends live prices to the browser:

| Service | Address | Notes |
|---|---|---|
| stream-gateway | `http://localhost:8090` (`STREAM_PORT`), bound to `127.0.0.1` | `GET /stream?ticket=...&symbols=...`; `/healthz` (the process) and `/readyz` (503 once Kafka has been silent for two minutes) |

- **Why a port of its own:** the contract ([stream.yaml](../../contracts/openapi/stream.yaml)) keeps `/stream` outside `/api` and outside the gateway. The browser gets a one-time ticket from `POST /api/auth/stream-ticket` (through the gateway at `http://localhost:8089`) and opens the stream here, cross-origin from the dashboard.
- **`STREAM_ALLOWED_ORIGIN`** is set to `http://localhost:${DASHBOARD_PORT:-8088}`, the dashboard's origin, and must match the browser's `Origin` exactly. **Open the dashboard as `http://localhost:8088`, not `http://127.0.0.1:8088`**: the stream refuses the second (403 `forbidden-origin`). A same-origin proxy would send no `Origin` at all and be refused too.
- It reads prices from the `ticks` topic from the end (no history), so a stream shows a price only once the replay emits one; if the replay has finished, start it again through the admin route (`POST /api/admin/replay/start`).
- Limits (per process): 20 symbols a connection, 3 open connections a user.
- `make -C deploy test-app` opens real streams: a wrong `Origin` is a 403 that does not use up the ticket, a good ticket gives `: connected` and real `price` events (checked with the error types `ticket-invalid`, `too-many-symbols` and `too-many-connections`), the same ticket the second time is a 401, 21 symbols is a 400 that keeps the ticket, the 4th connection is a 429 and a freed slot works again, a token in the URL does not authenticate, and only `127.0.0.1` is published.

## The ledger (E0.24)

`make -C deploy up-app` also starts `ledger-migrate` (one-shot: the database migrations) and `ledger`, from one image built in `trading/ledger/`:

| Service | Address | Notes |
|---|---|---|
| ledger | not published | reached through the gateway (`/api/ledger/...`); its metrics (9104) are for Prometheus inside the network (E13.2) |

- **What an order needs:** auth's keys, market-data-api (is the symbol active?) and the latest price in Valkey. None is needed at start. The price is read for every order; auth's keys (5 to 10 minutes) and an instrument's status (60 s) are cached, so while auth or market-data-api is down orders are refused once those run out. The first order just after market-data-api starts can be a 500 too: its first answer may take longer than the 2 s the ledger waits. Nothing is stored, so send it again with the same key.
- **Order events:** the ledger publishes them to `order-events`, and the stream gateway sends each user their own on `/stream`.
- **Instrument status:** market-data-api now has Kafka too (`MARKETDATA_KAFKA_BOOTSTRAP_SERVERS`), so an admin's disable or enable is announced on `instrument-status` (E17.4).
- **The gateway does not wait for the ledger:** if the ledger is down, sign-in and prices still work, and `/health` is 503 naming it.
- **`ledger-migrate` fails to sign in?** Postgres sets the `LEDGER_DB_*` user up only when its volume is first made. If you changed `LEDGER_DB_PASSWORD` later, put the old value back, or reset everything with `make -C deploy nuke` (it deletes all local data). Its line `Cannot load library libgssapi_krb5.so.2` is harmless.
- `make -C deploy test-app` buys 0.001 of the first demo symbol as a new user and checks that a retry with the same key does not buy twice, that cash falls by exactly the fill's notional, that another user gets 404, and that the event reaches the stream. It also disables one other demo symbol as the admin for a few seconds and enables it again.

## Linux with SELinux (Fedora and similar)
With SELinux enforcing, a container cannot read the files that compose bind-mounts (the init scripts, `contracts/events/topics.yaml`, `data/datasets`), and Postgres stops at `ls: /docker-entrypoint-initdb.d/...: Permission denied`. Label them once, from the umbrella root, before the first `up-app` (found on a Fedora machine during E0.21; the compose files are unchanged because `:z` would relabel a large dataset folder recursively):

```bash
chcon -R -t container_file_t deploy/compose/init contracts/events/topics.yaml data
```

Run it again after `make -C deploy demo-data` creates a new dataset folder, and delete the volumes of a failed first start (`make -C deploy nuke`), since Postgres does not re-run its init scripts on a half-made data directory.

## Dashboard and watchlist checks (E0.22)
`make -C deploy test-app` also checks that the dashboard serves `/config.json` with the stream URL of `STREAM_PORT` (not cacheable), that `/api/` on the dashboard's own address is the gateway (market reads work, protected routes say 401), and that watchlists work through the gateway and keep two users apart (create with `Location`, owner reads and deletes, the other user gets 404 and sees none, a damaged token is 401). Market-data-api validates the token itself against auth's key set at `http://auth:8080/.well-known/jwks.json` (E4.5; no setting is needed in compose).

## Who the gateway believes about the client (E0.23)
The gateway trusts `X-Forwarded-For` only from the `edge` network (`Gateway__TrustedProxies` = `EDGE_SUBNET`, as auth trusts the same network for the gateway). The dashboard's nginx reaches the gateway over that network by the alias `gateway-edge` (the plain name `gateway` can resolve to the default network, which is not trusted), writes the browser's address, and the gateway passes exactly that one address on to auth, so auth's rate limits count per client. From any other network, and from the host through the published port, a forged `X-Forwarded-For` is ignored. `make -C deploy test-app` checks both ways with throwaway containers on each network. From the host every browser looks like the docker bridge address, so on one machine all users still share a bucket; the separation shows with clients that come from different addresses.
 **Known limit (dev stack):** on Linux the host owns the edge network's bridge address (`.1`), so a process on the host that talks to the gateway's container address on the edge network (not the published port) is a trusted proxy and can choose its client address. The host user is trusted in a dev stack anyway; a stricter setup trusts only the dashboard's own address (a fixed `ipv4_address` for it). Docker's choice of network for the published port matters too: the host check in `test-app` pins that it is not the edge network.
