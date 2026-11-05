# Go conventions

Applies to `market-data/ingestion/`, `market-data/tick-writer/`, `identity-edge/stream-gateway/` and `trading/order-engine/`. Target: current stable Go, pinned with the `go` and `toolchain` lines of each service's `go.mod`.

## Layout
```
<domain>/<svc>/                 for example trading/order-engine/
  go.mod                     one module per service (no shared module: ADR-003)
  cmd/<svc>/main.go          wiring only: config, logger, dependencies, signal handling
  internal/
    <feature>/               package by feature: replay, publish, hub, conflate, book, trigger…
    platform/                plumbing for this service only: kafka, redis, postgres, httpserver, clock
  Makefile
```

## Rules
| Rule | Why |
|---|---|
| Package by feature under `internal/`. No `utils`, `common` or `helpers` packages | cohesion; an agent edits one package per concern |
| Interfaces are small and defined by the consumer, next to where they are used | easy fakes; no premature abstraction |
| `context.Context` is the first parameter of anything that blocks or does I/O, and it is honored | clean shutdown and timeouts |
| No package-level mutable state. Dependencies go in through constructors | tests can run in parallel |
| The clock is injected (an interface or `func() time.Time`, plus timers through it) | E2.2, E5.4 and E7 need fake-clock tests |
| Errors are wrapped with `%w` and context (`fmt.Errorf("flush batch: %w", err)`). No panics outside `main` | traceable failures |
| Every goroutine has an owner that can stop it and wait for it (`errgroup` or a done channel) | no leaks on shutdown or rebalance |
| Bounded channels and buffers everywhere data fans out | back-pressure is explicit (E2.3, E5.5) |
| Money and prices are `int64` in the contract's fixed scale. `float64` is never used for them | exact arithmetic |

## Kafka
Each service picks its client in its first Kafka WP (E2.3, E3.2, E5.3, E7.2) and records the choice in the WP Result. All candidates are permissive: franz-go (BSD-3), segmentio/kafka-go (MIT), confluent-kafka-go (Apache-2.0, needs cgo). Commit after processing; consumers are idempotent.

## Logging and metrics
`log/slog` with the JSON handler. Metrics through the Prometheus client (Apache-2.0) on `/metrics`, and `/healthz` for health.

## Testing
- Table-driven tests with `t.Run` subtests. Run with `go test -race ./...`.
- Property tests with `testing/quick`, or a permissive library such as `pgregory.net/rapid` (MPL-2.0), for E7.1 (compared with a naive scan).
- Integration tests against real Kafka, Redis and Timescale through Testcontainers for Go (MIT), behind a build tag or a `-short` skip so unit runs stay fast.
- No `time.Sleep` in tests. Use the fake clock.

## Tooling
`gofmt`/`goimports`, `go vet`, and golangci-lint (GPL-3.0 as a tool binary only, never linked into our code; acceptable as a dev tool, noted here deliberately). `make test` runs `go test -race ./...`. `make lint` runs the linters.

## Gotchas
