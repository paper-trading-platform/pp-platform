# Architecture
<!-- agent-kit 1.7: template architecture -->

## Overview
Today the repo is a **skeleton**. Every folder exists with its `AGENTS.md` (scope, strategy, WPs) and a stub `make test`, and no service code exists yet. The intended shape is the context diagram in [product.md](product.md#how-it-fits) and the layers in [ROADMAP.md](ROADMAP.md). This document describes only what exists. Each WP that adds a module, a table or a flow updates it in the same PR.

```mermaid
flowchart TB
  root[repo root: AGENTS.md, Makefile, docs/] --> contracts[contracts/]
  root --> deploy[deploy/]
  root --> tools[tools/dataset-prep/, tools/e2e-smoke/]
  root --> services[services/*: 10 service folders]
  root --> web[web/dashboard/]
  contracts -. read by .-> services
  contracts -. read by .-> web
  contracts -. read by .-> tools
```

## Target repository topology

The current monorepo is the migration source, not the target delivery layout. Under [ADR-014](decisions/ADR-014-separate-service-repositories-and-versioned-contracts.md), every service will have its own repository and pin an immutable release from the canonical `pp-trade-contracts` repository. No repositories, release bundles, or compatibility CI exist yet.

```mermaid
flowchart LR
  contractsRepo[pp-trade-contracts] -->|versioned release bundle| serviceRepos[Service repositories]
  serviceRepos -->|local generation and validation| serviceCode[Service-local code]
  serviceCode -->|JSON events| kafka[Kafka]
```

## Layers and dependency direction
- **Current monorepo:** until migration, the only allowed folder dependency is on `contracts/` (OpenAPI, JSON Schema, the tick format), read-only. No folder imports code from another ([ADR-003](decisions/ADR-003-no-shared-code.md)).
- **Target repositories:** each service pins a release bundle from `pp-trade-contracts`. It may generate types and validation adapters locally, but never imports another service's runtime code or edits a vendored contract copy ([ADR-014](decisions/ADR-014-separate-service-repositories-and-versioned-contracts.md)).
- **Between services at runtime:** HTTP through the gateway, using contracts from `contracts/`, and Kafka topics defined in `contracts/`. No service reads another service's storage, except tick-writer's published read models: the bar views and the latest-price keys, defined in `contracts/` ([ADR-008](decisions/ADR-008-published-read-models.md)).
- **Inside a .NET service:** vertical slices ([conventions/dotnet.md](conventions/dotnet.md)). Each slice depends on the service's own domain and infrastructure folders, never on another slice.
- **Inside a Go service:** packages by feature under the service's internal folder, with `main` only wiring ([conventions/go.md](conventions/go.md)).

## Modules
| Module | Job | Entry point |
|---|---|---|
| contracts | Shared, versioned contracts: OpenAPI, event schemas, the tick format (E0.2, E0.3, E0.5). Skeleton only | `contracts/AGENTS.md` |
| deploy | Compose stack (E0.4), kind manifests (E14a), Terraform (E14b). Skeleton only | `deploy/AGENTS.md` |
| tools/dataset-prep | Provider files and generators to tick files (E2a, Python). Skeleton only | `tools/dataset-prep/AGENTS.md` |
| services/ingestion | Replay tick files into Kafka; admin replay API (E2, E13, Go). Skeleton only | `services/ingestion/AGENTS.md` |
| services/tick-writer | Kafka ticks to TimescaleDB and Redis latest prices (E3, Go). Skeleton only | `services/tick-writer/AGENTS.md` |
| services/stream-gateway | SSE fan-out of prices and order events (E5, Go). Skeleton only | `services/stream-gateway/AGENTS.md` |
| services/order-engine | Limit-order book and trigger loop (E7, Go). Skeleton only | `services/order-engine/AGENTS.md` |
| services/auth | Users, JWT, refresh rotation, stream tickets (E1, .NET). Skeleton only | `services/auth/AGENTS.md` |
| services/gateway | YARP routing, token and role checks, CORS (E12, .NET). Skeleton only | `services/gateway/AGENTS.md` |
| services/market-data-api | Instruments, latest prices, bars, watchlists (E4, .NET). Skeleton only | `services/market-data-api/AGENTS.md` |
| services/ledger | Accounts, orders, fills, positions, outbox, portfolio (E6, E8, E16, .NET). Skeleton only | `services/ledger/AGENTS.md` |
| services/leaderboard | Rankings (E10, .NET, Extended). Skeleton only | `services/leaderboard/AGENTS.md` |
| services/ml | Volatility and anomaly helper (E9, Python, Extended). Skeleton only | `services/ml/AGENTS.md` |
| web/dashboard | Angular UI (E11, E11b). Skeleton only | `web/dashboard/AGENTS.md` |
| tools/e2e-smoke | End-to-end smoke test of the running platform (E0.8, Go). Skeleton only | `tools/e2e-smoke/AGENTS.md` |

## Data model
No tables exist yet. Planned ownership (one database or schema per service): auth (users, refresh tokens), ledger (accounts, orders, fills, ledger entries, positions, outbox, idempotency keys), tick-writer (the ticks hypertable and aggregates in TimescaleDB), market-data-api (instruments, watchlists). The diagram and the table are added by the WPs that create the first migrations (E1.1, E3.1, E4.1, E6.1).

How schema changes ship: migrations live inside the owning service's folder and run at service start in local environments. In kind they run as jobs (E14a.5). Changes are expand-then-contract, so the previous version of a service can still read the new schema.

## Main flows
None run yet. The flows that will matter most, each documented when it ships: replay to chart (Layer 1), login to live watchlist (Layer 2), market order to portfolio (Layer 3), limit order fill by the engine (Layer 4), stream reconnect and resync.

## External services
| Service | Used for | When it fails |
|---|---|---|
| None at runtime | Historical data files are downloaded once by a person (E2a.3) and stored on disk or in SeaweedFS ([ADR-011](decisions/ADR-011-dev-stack-services.md)) | Not a runtime dependency |

## Security model
Not built yet. Decided boundaries:
- the gateway verifies JWTs locally with auth's public keys and enforces the `admin` role on admin routes;
- SSE uses one-time tickets, never a JWT in a URL;
- every ledger endpoint checks that the order or account belongs to the caller;
- internal endpoints (the fill and snapshot endpoints for the order engine) are not routed by the gateway.

The details are recorded as each security WP lands. See [critical.md](critical.md).

## Gotchas
