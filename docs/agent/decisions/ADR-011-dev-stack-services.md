# ADR-011: Dev-stack services and their licenses: Kafka, Postgres, TimescaleDB (TSL accepted), Valkey, SeaweedFS
<!-- agent-kit 1.7: template adr -->

Status: Accepted · Date: 2026-11-04

## Context
E0.4 runs the infrastructure in docker-compose. The roadmap named Redis and MinIO, but both changed license: Redis 7.4 and later is RSALv2, SSPL or AGPLv3, and MinIO is AGPLv3 and stopped publishing free binaries and images in 2025. The TimescaleDB features that E3.1 needs (continuous aggregates, compression, retention policies) are under the Timescale License (TSL), which is source-available, not open source. Our rule requires an ADR for anything that isn't permissive.

## Options considered
| Need | Option | License | Notes |
|---|---|---|---|
| Event log | **Apache Kafka (`apache/kafka` image, KRaft, one broker)** | Apache-2.0 | no ZooKeeper |
| Relational | **PostgreSQL (official image)** | PostgreSQL License (permissive) | two instances: auth and ledger |
| Time series | **TimescaleDB** | TSL for the features we need | allows unmodified use inside our own application; forbids offering it as a database service |
| Time series | Plain Postgres with materialized views | permissive | rewrites E3.1; more code to test |
| Cache, tickets | **Valkey** | BSD-3 | a Redis 7.2 fork with the same protocol (GETDEL, Lua, pipelines); every Redis client works |
| Cache, tickets | Redis | RSAL, SSPL or AGPL | needs an ADR |
| Object storage | **SeaweedFS (S3 API)** | Apache-2.0 | S3-compatible; keeps "disk or object storage" for E2.1 |
| Object storage | MinIO | AGPL; no free images | — |

## Decision
The compose stack runs Apache Kafka (KRaft, one broker), two PostgreSQL instances (auth, ledger), one TimescaleDB instance, Valkey, and SeaweedFS with its S3 gateway. **The Timescale License is accepted**: TimescaleDB is used unmodified, as the database of our own application, and never offered to others as a service. The docs keep saying "Redis" for the protocol and client libraries; the server is Valkey. Image tags are pinned in E0.4.

The TimescaleDB instance holds two databases:
- `ticks`, owned by tick-writer;
- `marketdata`, owned by market-data-api.

market-data-api reads the bar views in `ticks` through a read-only role ([ADR-008](ADR-008-published-read-models.md)).

## Consequences
- E0.4 and E14a.5 use these images (the roadmap's MinIO becomes SeaweedFS).
- Clients: any Redis client library talks to Valkey, and any S3 client to SeaweedFS (path-style addressing).
- If the project is ever offered as a hosted service (E14b), the TSL terms are checked again first.

## Revisit if
TimescaleDB's license terms change, a managed database (E14b) lacks the extension, or Valkey and a client library diverge.
