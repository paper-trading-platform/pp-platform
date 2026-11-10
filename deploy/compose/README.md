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

This line exists so a pull request touches only `deploy/` and starts `ci-deploy`. Do not merge it.

This file is touched only to start the E0.6 deploy workflow. Do not merge this branch.
