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
  control API (ingestion :8081) has no authentication in Layer 1 and is not published; reach it from inside the network
  (`docker compose ... exec ingestion wget -qO- http://127.0.0.1:8081/status`).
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
