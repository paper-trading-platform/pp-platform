# contracts/: the shared contracts

The only artifact shared between folders ([ADR-003](../docs/agent/decisions/ADR-003-no-shared-code.md)): the tick file format, the Kafka event schemas and the OpenAPI files. Every service and the dashboard build against these. Epic E0, Layer 0. The root [AGENTS.md](../AGENTS.md) and the [constitution](../docs/CONSTITUTION.md) apply.

## Goal
Freeze the boundaries early, so that services can be built in parallel by different agents without waiting for each other.

## Strategy
- **Contract first.** A contract lands and merges before any consumer builds against it. Changing one is its own WP, and it lists the consumers it affects.
- **One definition per concept.** The error format (ProblemDetails shape), cursor pagination, money scales and time units are defined once and referenced everywhere ($ref).
- **Machine-checkable.** Every file is linted, and every example validates against its schema. A broken schema fails `make test`.
- **Versioning rule (E0.3):** additive changes only within a version; a breaking change means a new version, with both versions served until consumers move.

## Planned layout
```
contracts/
  ticks/        tick-file format spec, sample file, manifest format, validation script   (E0.2)
  events/       JSON Schemas: ticks, order-events, anomalies, DLQ envelope, instrument-status; keys and partitions   (E0.3, E17.1)
  read-models/  latest-price key and bar views published by tick-writer   (E0.3, ADR-008)
  redis/        Valkey keys two services share (the stream ticket): keys.json, schema, examples, validator   (E0.18)
  instruments/  instrument seed file (instruments.json): format, schema, samples, validator   (E0.14)
  openapi/      common, auth, market-data, ledger, ledger-internal, admin-replay, stream   (E0.5)
                admin-users, admin-instruments   (E17.1)
  package.json  pinned Node tooling (ajv, Redocly CLI); validators use Node built-ins where possible
  release/      check-pins.mjs: validates every domain repo's contracts.version   (E0.10)
  Makefile      lint and validate everything
```

## Work packages
| WP | Title | Needs |
|---|---|---|
| E0.2 ★ | Tick file format ([spec](../docs/wp/E0.2.md)) | E0.1 |
| E0.3 ★ | Kafka event schemas and read models ([spec](../docs/wp/E0.3.md)) | E0.1 |
| E0.5 | OpenAPI v0 ([spec](../docs/wp/E0.5.md)) | E0.1 |
| E0.10 | Contract pins ([spec](../docs/wp/E0.10.md)) | E0.9 |
| E0.14 | Instrument seed format and replay-clock wording ([spec](../docs/wp/E0.14.md)) | E0.2, E0.5 |
| E0.18 | Valkey key contract for the stream ticket ([spec](../docs/wp/E0.18.md)) | E1.6 |
| E17.1 | Admin API contract: user ban, instrument disable, `instrument-status` event ([spec](../docs/wp/E17.1.md)) | E0.5, E0.12, E2.5 |

Details and "done when": [build roadmap, E0](../docs/roadmap/build-roadmap.md#e0-foundations).

## Folder rules
- **Releases:** a git tag `contracts/vX.Y.Z` on the umbrella is an immutable contract release. Domain repos pin one in their `contracts.version` ([ADR-015](../docs/agent/decisions/ADR-015-domain-repos-with-umbrella.md)). A pin is one exact line `contracts/vX.Y.Z` (no range or suffix); `make check-pins` checks every repo's pin, and the CI recipe is in [README.md](README.md). A change merged here reaches consumers only through a new tag and a pin bump in each domain repo. `contracts/v0.1.0` = E0.2 and E0.3.
- No code that another folder imports. Generators run in the consuming folder.
- Conventions: [ADR-012](../docs/agent/decisions/ADR-012-contract-conventions.md) (decimal strings, JSON events, CSV.gz ticks, account id = user id).
- Money and quantity are integers with an explicit scale in every schema: price and quantity at scale 8, cash in micro-USD at scale 6 ([ADR-010](../docs/agent/decisions/ADR-010-money-representation.md)). Times are UTC, and ticks use microseconds.
- Every event schema names its Kafka key (symbol or account id) and the partition count.
- Linters are permissive-licensed CLI tools, chosen in E0.3 and E0.5.

## Gate
`make test`: lint every OpenAPI file and schema, and validate every example. A stub today.

## Pitfalls
- A loose schema (`additionalProperties` left open, missing `required`) lets consumers drift silently.
- An error format defined per API instead of once gives the dashboard three error shapes.
- Forgetting `seq` and its per-symbol meaning in the tick and event schemas breaks deduplication downstream (E3.4, E7.2).
- Gaps found by the setup review (2026-11-04), to be settled in the contract WPs:
  - **Read models (E0.3 or E0.5, with E3.1).** The latest-price Redis key format and the bar views' names and columns are contracts, because other services read them ([ADR-008](../docs/agent/decisions/ADR-008-published-read-models.md)).
  - **order-events payload (E0.3).** E7.4 rebuilds the order book from these events, so an "opened" event must carry everything the book needs: order id, symbol, side, limit price, quantity, status and a per-order version. E5.6 routes events to the owner's connections, so every event also carries the user id (or the contract states that account id equals user id).
  - **Internal ledger API (E0.5).** The order engine calls the ledger's fill endpoint (E6.10) and open-orders snapshot (E6.11). These need an internal OpenAPI file, marked as not routed by the gateway, and a stated way to authenticate service-to-service calls.
