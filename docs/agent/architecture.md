# Architecture
<!-- agent-kit 1.7: template architecture -->

## Overview
The system is split into **five git repos** ([ADR-015](decisions/ADR-015-domain-repos-with-umbrella.md)). This one, **pp-platform**, is the umbrella: rules, docs, ADRs, WP specs, `contracts/`, `deploy/` and `tools/e2e-smoke/`. Four **domain repos** are cloned inside it by `make clone` (gitignored here), and each holds a few components. People and agents always open the umbrella folder, so it works like one place. `repos.json` lists the repos, and `repos.lock.json` pins their commits at base tags and layer tags.

Contracts (E0.2, E0.3) exist. Every component is still a **skeleton**: its `AGENTS.md` (scope, strategy, WPs) and a stub `make test`. This document describes only what exists; each WP that adds a module, a table or a flow updates it in the same change. The intended product shape is in [product.md](product.md#how-it-fits) and [ROADMAP.md](ROADMAP.md).

```mermaid
flowchart TB
  subgraph platform[pp-platform: the umbrella, this repo]
    docs[AGENTS.md, docs/, ADRs, WP specs]
    contracts[contracts/: tagged releases contracts/vX.Y.Z]
    deploy[deploy/]
    e2e[tools/e2e-smoke/]
  end
  md[market-data/ = pp-market-data: dataset-prep, ingestion, tick-writer, market-data-api, ml]
  tr[trading/ = pp-trading: ledger, order-engine, leaderboard]
  ie[identity-edge/ = pp-identity-edge: auth, gateway, stream-gateway]
  web[web/ = pp-web: dashboard]
  contracts -. pinned release .-> md
  contracts -. pinned release .-> tr
  contracts -. pinned release .-> ie
  contracts -. pinned release .-> web
```

## Layers and dependency direction
- **Between components:** the only allowed dependency is on the contracts, read-only, and never on another component's code ([ADR-003](decisions/ADR-003-no-shared-code.md)). That holds inside a domain repo too: two components in the same repo still share no code.
- **Contract releases:** each domain repo pins a contracts tag in its `contracts.version` file. Locally, components read `../../contracts/` from the umbrella. Generated types and validators stay inside the component; nobody edits a copy of a contract ([ADR-014](decisions/ADR-014-separate-service-repositories-and-versioned-contracts.md), as amended by ADR-015).
- **Between services at runtime:** HTTP through the gateway, and Kafka topics, both defined in `contracts/`. No service reads another service's storage, except tick-writer's published read models: the bar views and the latest-price keys, defined in `contracts/` ([ADR-008](decisions/ADR-008-published-read-models.md)).
- **Inside a .NET service:** vertical slices ([conventions/dotnet.md](conventions/dotnet.md)). Each slice depends on the service's own domain and infrastructure folders, never on another slice.
- **Inside a Go service:** packages by feature under the service's internal folder, with `main` only wiring ([conventions/go.md](conventions/go.md)).

## Modules
| Module | Repo | Job | Entry point |
|---|---|---|---|
| contracts | pp-platform | Shared, versioned contracts: the tick format (E0.2) and event schemas and read models (E0.3) exist; OpenAPI is pending (E0.5) | `contracts/AGENTS.md` |
| deploy | pp-platform | Compose stack (E0.4), kind manifests (E14a), Terraform (E14b). Skeleton only | `deploy/AGENTS.md` |
| market-data/dataset-prep | pp-market-data | Provider files and generators to tick files (E2a, Python). Skeleton only | `market-data/dataset-prep/AGENTS.md` |
| market-data/ingestion | pp-market-data | Replay tick files into Kafka; admin replay API (E2, E13, Go). Skeleton only | `market-data/ingestion/AGENTS.md` |
| market-data/tick-writer | pp-market-data | Kafka ticks to TimescaleDB and Redis latest prices (E3, Go). Skeleton only | `market-data/tick-writer/AGENTS.md` |
| identity-edge/stream-gateway | pp-identity-edge | SSE fan-out of prices and order events (E5, Go). Skeleton only | `identity-edge/stream-gateway/AGENTS.md` |
| trading/order-engine | pp-trading | Limit-order book and trigger loop (E7, Go). Skeleton only | `trading/order-engine/AGENTS.md` |
| identity-edge/auth | pp-identity-edge | Users, JWT, refresh rotation, stream tickets (E1, .NET). Skeleton only | `identity-edge/auth/AGENTS.md` |
| identity-edge/gateway | pp-identity-edge | YARP routing, token and permission checks, CORS (E12, .NET). Skeleton only | `identity-edge/gateway/AGENTS.md` |
| market-data/market-data-api | pp-market-data | Instruments, latest prices, bars, watchlists (E4, .NET). Skeleton only | `market-data/market-data-api/AGENTS.md` |
| trading/ledger | pp-trading | Accounts, orders, fills, positions, outbox, portfolio (E6, E8, E16, .NET). Skeleton only | `trading/ledger/AGENTS.md` |
| trading/leaderboard | pp-trading | Rankings (E10, .NET, design only, ADR-019). Skeleton only | `trading/leaderboard/AGENTS.md` |
| market-data/ml | pp-market-data | Volatility and anomaly helper (E9, Python, design only, ADR-019). Skeleton only | `market-data/ml/AGENTS.md` |
| web/dashboard | pp-web | Angular UI (E11, E11b). Skeleton only | `web/dashboard/AGENTS.md` |
| tools/e2e-smoke | pp-platform | End-to-end smoke test of the running platform (E0.8, Go). Skeleton only | `tools/e2e-smoke/AGENTS.md` |

## Data model
No tables exist yet. Planned ownership (one database or schema per service): auth (users, refresh tokens), ledger (accounts, orders, fills, ledger entries, positions, outbox, idempotency keys), tick-writer (the ticks hypertable and aggregates in TimescaleDB), market-data-api (instruments, watchlists). The diagram and the table are added by the WPs that create the first migrations (E1.1, E3.1, E4.1, E6.1).

How schema changes ship: migrations live inside the owning service's folder and run at service start in local environments. In kind they run as jobs (E14a.5). Changes are expand-then-contract, so the previous version of a service can still read the new schema.

## Main flows
None run yet. The flows that will matter most, each documented when it ships: replay to chart (Layer 1), login to live watchlist (Layer 2), market order to portfolio (Layer 3), limit order fill by the engine (Layer 4), stream reconnect and resync.

**Planned data flow (Core, not built yet).** How data will travel through the whole app once Layers 1 to 4 exist. Solid arrows carry data, dotted arrows are calls and reads; cylinders are stores and topics. The Extended parts (ML, leaderboard) are left out.

```mermaid
flowchart LR
  SRC[Historical market data<br/>files or synthetic] --> PREP[Dataset prep]
  PREP -->|tick files| OBJ[(Object storage)]
  OBJ --> ING[Ingestion<br/>replay at 1x-100x]

  ING -->|ticks| KT[(Kafka: ticks)]
  ING -.->|bad ticks| DLQ[(Kafka: dead letters)]

  KT --> TW[Tick writer]
  TW --> TS[(TimescaleDB<br/>ticks and bars)]
  TW --> VK[(Valkey<br/>latest prices)]

  KT --> OE[Order engine<br/>limit order book]
  KT --> SG[Stream gateway]

  BR([Browser dashboard]) <-->|REST| GW[API gateway]
  BR <-->|live SSE| SG

  GW --> AUTH[Auth]
  GW --> MD[Market data API]
  GW --> LED[Ledger]
  GW -.->|admin| ING

  AUTH --> PGA[(Postgres<br/>users, tokens)]
  AUTH -.->|stream tickets| VK

  MD -.-> TS
  MD -.-> VK

  LED --> PGL[(Postgres<br/>accounts, orders, fills)]
  LED -.->|price for market orders| VK
  LED -->|outbox| KO[(Kafka: order events)]

  OE -.->|fill a crossed limit order| LED
  KO --> OE
  KO --> SG
  SG -.->|checks ticket| VK
```
1. **Prices:** data is prepared once and replayed into Kafka on the replay clock ([ADR-017](decisions/ADR-017-replay-clock.md)); the tick writer stores every tick and the latest price per symbol; the stream gateway pushes prices live to the browser.
2. **Requests:** the browser goes through the gateway: auth for login, the market data API for charts and search, the ledger for orders.
3. **Orders:** the ledger fills market orders at the latest price; the order engine watches ticks and asks the ledger to fill limit orders the price crosses; every order change goes out on Kafka and reaches the browser live.

The Layer 1 part of this flow, by work package, is in the [Layer 1 plan](../wp/layer-1-plan.md).

## External services
| Service | Used for | When it fails |
|---|---|---|
| None at runtime | Historical data files are downloaded once by a person (E2a.3) and stored on disk or in SeaweedFS ([ADR-011](decisions/ADR-011-dev-stack-services.md)) | Not a runtime dependency |

## Security model
Not built yet. Decided boundaries:
- authorization uses permissions, not roles ([ADR-016](decisions/ADR-016-roles-mapped-to-permissions.md)). Auth maps roles to a `perms` claim in the JWT. The gateway verifies the JWT locally with auth's public keys and enforces each route's permission (for example `replay:control` on admin routes), and the owning service checks it again;
- ownership is always checked by the owning service, and no permission grants access to another user's data;
- SSE uses one-time tickets, never a JWT in a URL;
- every ledger endpoint checks that the order or account belongs to the caller;
- internal endpoints (the fill and snapshot endpoints for the order engine) are not routed by the gateway.

The details are recorded as each security WP lands. See [critical.md](critical.md).

## Gotchas
