# ADR-008: tick-writer publishes read-only read models; other services may read only those
<!-- agent-kit 1.7: template adr -->

Status: Accepted · Date: 2026-11-04

## Context
The roadmap has market-data-api read bars from tick-writer's TimescaleDB aggregates (E4.4 needs E3.1). It also has the ledger and market-data-api read latest prices from tick-writer's Redis (E6.5, E8.2, E4.3 need E3.4). At the same time, the docs said "no service reads another service's database". The setup review found this contradiction. Moving every read behind an HTTP API would add a service hop to every chart and every order.

## Options considered
| Option | Pros | Cons |
|---|---|---|
| Named read models published by tick-writer, defined in `contracts/`, read-only for consumers | matches the roadmap; fast; the coupling is explicit and versioned | consumers depend on a storage shape |
| An HTTP price API in front of tick-writer | strict isolation | an extra hop on the order path; more to build |
| Copy the data into each consumer | full isolation | duplicate pipelines |

## Decision
tick-writer owns two **published read models**: the bar aggregate views (1-minute, 5-minute, 1-day) and the latest-price Redis keys. Their names, columns and key format are defined in `contracts/` and versioned like any contract. market-data-api may read the bar views and the latest-price keys. The ledger may read the latest-price keys. All other tables, and every other service's storage, stay private. Reads use a read-only database role.

## Consequences
- The root rules, the constitution and conventions say "no reading another service's storage, except the read models published in `contracts/`".
- E0.3 or E0.5 must define the latest-price key format, and E3.1 the bar views' columns, as contracts.
- Changing a read model is a contract WP.

## Revisit if
A third consumer appears, or a read model's shape has to change twice. Then put an API in front of it.
