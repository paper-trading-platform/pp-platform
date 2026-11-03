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
  events/       JSON Schemas: ticks, order-events, anomalies, DLQ envelope; keys and partitions   (E0.3)
  openapi/      auth, market-data, ledger, admin-replay, stream-ticket, and a common.yaml for errors and pagination   (E0.5)
  Makefile      lint and validate everything
```

## Work packages
| WP | Title | Needs |
|---|---|---|
| E0.2 ★ | Tick file format | E0.1 |
| E0.3 ★ | Kafka event schemas | E0.1 |
| E0.5 | OpenAPI v0 | E0.1 |

Details and "done when": [build roadmap, E0](../docs/roadmap/build-roadmap.md#e0-foundations).

## Folder rules
- No code that another folder imports. Generators run in the consuming folder.
- Money and quantity are integers with an explicit scale in every schema. Times are UTC, and ticks use microseconds.
- Every event schema names its Kafka key (symbol or account id) and the partition count.
- Linters are permissive-licensed CLI tools, chosen in E0.3 and E0.5.

## Gate
`make test`: lint every OpenAPI file and schema, and validate every example. A stub today.

## Pitfalls
- A loose schema (`additionalProperties` left open, missing `required`) lets consumers drift silently.
- An error format defined per API instead of once gives the dashboard three error shapes.
- Forgetting `seq` and its per-symbol meaning in the tick and event schemas breaks deduplication downstream (E3.4, E7.2).
