# Glossary
<!-- agent-kit 1.7: template glossary -->

| Term | Meaning | Where it lives |
|---|---|---|
| Base tag | A git tag `wp/<ID>-base` on `main` of the WP's repo (and on the umbrella, with `repos.lock.json`), set once a WP's inputs are merged; every agent run of that WP starts from it | [devflow/agent-comparison.md](devflow/agent-comparison.md) |
| Build mode | How open questions are resolved during a WP build: **clarify-first** (ask the owner before coding) or **autonomous-TDD** (failing tests first, assumptions recorded) | [devflow/working-modes.md](devflow/working-modes.md) |
| Conflation | Sending a client only the newest price per symbol every 250 ms instead of every tick, so slow clients and fast markets don't flood the connection | E5.4, `identity-edge/stream-gateway/` |
| Contract conformance test | A producer or consumer test that runs against the canonical fixtures in the service’s pinned contract release, proving its local event model matches that release | planned: E0.10 and service adoption WPs |
| Contract release | An immutable, versioned bundle of schemas, API definitions, tick contracts, fixtures and release metadata published by `pp-trade-contracts`; it contains no shared runtime code | [ADR-014](decisions/ADR-014-separate-service-repositories-and-versioned-contracts.md) |
| Continuous aggregate | A TimescaleDB view that keeps bars (1-minute and up) computed incrementally from raw ticks | E3.1, `market-data/tick-writer/` |
| Critical area | A part of the system where a mistake is expensive (money, identity, fills); changes there follow extra rules | [critical.md](critical.md) |
| DLQ | Dead-letter queue: a topic (`ticks.dlq`) where invalid messages go with a reason, so valid ones keep flowing | `contracts/` |
| Domain (of a WP) | The one folder a WP may edit | [CONSTITUTION](../CONSTITUTION.md) |
| Epic | A group of WPs for one service or concern (E0 to E16) | [build roadmap](../roadmap/build-roadmap.md) |
| Domain repo | One of the four repos holding components (pp-market-data, pp-trading, pp-identity-edge, pp-web), cloned inside the umbrella | [ADR-015](decisions/ADR-015-domain-repos-with-umbrella.md) |
| Equity | Cash plus reserved cash plus the market value of positions | E8.1 |
| Fill | The execution of an order at a price and quantity; at most one per order in this system | E6.5, E6.10 |
| Friction log | The running list of what slowed us or hurt quality, feeding dev-flow improvements | [devflow/friction-log.md](devflow/friction-log.md) |
| Hidden check | A check the owner keeps outside the repo and runs after an agent finishes, so agents cannot tune to it | [devflow/agent-comparison.md](devflow/agent-comparison.md) |
| Hypertable | A TimescaleDB table partitioned by time; the ticks table is one | E3.1 |
| Idempotency key | A client-chosen key on `POST /orders`; a retry with the same key replays the stored result instead of placing a second order | E6.4 |
| Instinct | In ECC continuous-learning-v2: one learned behaviour (trigger, action, confidence 0.3 to 0.9, evidence), recorded from observed sessions and later promoted into a skill or rule | [devflow/ecc-backlog.md](devflow/ecc-backlog.md) |
| Layer | One of six build stages (0 to 5), each ending in something runnable | [ROADMAP.md](ROADMAP.md) |
| Micro-USD | The ledger's cash unit: 0.000001 USD, stored as a `long`; prices and quantities use 8 decimals | [ADR-010](decisions/ADR-010-money-representation.md) |
| Outbox | A table written in the same transaction as an order change; a relay publishes its rows to Kafka afterwards, so a crash never loses an event | E6.6 |
| Permission | A named right in the access token's `perms` claim, such as `orders:write` or `replay:control`; auth maps roles to permissions, and every check uses permissions, never roles | [ADR-016](decisions/ADR-016-roles-mapped-to-permissions.md), `contracts/openapi/common.yaml` |
| Paper trading | Trading with virtual money against real prices; nothing reaches a real market | [product.md](product.md) |
| Pinned contract version | The exact immutable contracts release a service repository declares and tests against; upgrading it is a deliberate service change | planned: E0.10 and service adoption WPs |
| ponytail | An optional, per-person agent plugin that makes the agent write the smallest complete change; levels lite, full and ultra, or off | [devflow/working-modes.md](devflow/working-modes.md) |
| Read model | Storage one service publishes for others to read, read-only, with its shape defined in `contracts/` (tick-writer's bar views and latest-price keys) | [ADR-008](decisions/ADR-008-published-read-models.md) |
| Realized / unrealized P&L | Profit or loss locked in by sells (average-cost method) / on positions still held, at the latest price | E8.2, E8.3 |
| Replay | Playing historical tick files into Kafka at 1x to 100x speed, as if live | E2, `market-data/ingestion/` |
| Reservation | Cash set aside for an open buy limit order, released on cancel | E6.8, E6.9 |
| `seq` | A per-symbol sequence number carried from the tick file through Kafka; used to drop stale or duplicate ticks | E0.2 |
| Slippage (bps) | A price adjustment in basis points (1 bp = 0.01%) applied to market orders to mimic real execution | E6.3, E6.5 |
| Slice (vertical slice) | In .NET services: one feature's endpoint, request, validator and handler in one folder, depending only on the service's own domain and infrastructure | [conventions/dotnet.md](conventions/dotnet.md) |
| SSE | Server-Sent Events: a one-way HTTP stream from server to browser, used for prices and order events | E5 |
| Stream ticket | A one-time token (30 s in Redis) a logged-in user exchanges for an SSE connection, so the JWT never goes in a URL | E1.6, E5.1 |
| Tick | One trade or price update: symbol, time, integer price and quantity, `seq` | E0.2 |
| Umbrella | The pp-platform repo: rules, docs, contracts, deploy and e2e. People and agents always open it, and it clones the domain repos inside itself | [ADR-015](decisions/ADR-015-domain-repos-with-umbrella.md) |
| Valkey | The Redis-compatible server we run (BSD-3); the docs say "Redis" for the protocol and client libraries | [ADR-011](decisions/ADR-011-dev-stack-services.md) |
| WP (work package) | One task one agent can finish alone, in one folder, with checks that say when it is done | [docs/wp/](../wp/README.md) |
