# tools/sse-swarm/: SSE client swarm

A Go tool that opens up to 5,000 SSE connections to the stream gateway and reports delivery latency, refused and dropped connections and memory use. Epic E13 (E13.3), Core since ADR-019. It feeds the capacity report (E13.5). The root [AGENTS.md](../../AGENTS.md), the [constitution](../../docs/CONSTITUTION.md) and the [Go conventions](../../docs/agent/conventions/go.md) apply. How to run it and what it measures: [README.md](README.md).

## Goal
A measured answer to "does the stream gateway hold 5,000 connections, and how late is a price?", reproducible with one command on a dev or throwaway stack.

## Strategy
- **Contracts are the only source.** The ticket key and value follow `contracts/redis/keys.json`, the request follows `contracts/openapi/stream.yaml`, the probe ticks are Tick v1 (`contracts/events/`). The tests read the contract files; patterns are never copied into the code. It never imports or reads a service's code or storage.
- **Time is integer microseconds.** Latency = the injected clock − the probe tick's `tsUs`; histogram and percentiles use integers only. A float never touches the latency path.
- **The per-event path stays cheap:** a parse, one clock read, one histogram update. No logging, no allocation per event (tests assert zero allocations for the parser and the histogram).
- **Own module** (`pptrade/tools/sse-swarm`), dependencies only `github.com/twmb/franz-go` (BSD-3) and `github.com/redis/go-redis/v9` (BSD-2), the clients the gateway uses.
- Layout: `cmd/sse-swarm` is wiring only; `internal/<feature>` has `config`, `ticket`, `probe`, `swarm`, `sseparse`, `latency`, `report`, `gwmetrics`, `sysinfo`, `valkey`. Every goroutine has an owner that stops and waits for it.

## Work packages
| WP | Title | Needs |
|---|---|---|
| E13.3 | SSE client swarm ([spec](../../docs/wp/E13.3.md)) | E5.1 to E5.4, E5.6, E13.2a |

## Folder rules
- **Safety:** it writes tickets into Valkey. It refuses a Valkey address that is not loopback, `localhost` or a compose service name unless `--i-understand-this-writes-tickets` is given. Never point it at anything but a dev or throwaway stack.
- The Valkey password comes from `VALKEY_PASSWORD` only. It is never a flag, never printed, never in a report or an error.
- The report always says what it does not measure (order events, conflation).
- A change to the gateway or the contracts is not made here.

## Gate
- `make test`: `go test -race ./...`, off the network (an `httptest` server stands in for the gateway; a fake store and a fake producer stand in for Valkey and Kafka).
- `make lint`: gofmt and `go vet`.
- The real run (a throwaway Kafka and Valkey, the gateway started by hand) is recorded in the WP Result, not part of the gate.

## Pitfalls
- A probe rate far above 4 per second per symbol measures the gateway's conflation (250 ms flush), not delivery.
- 5,000 connections need an open-file limit above N + 100 in this process and in the gateway's.
- Tickets live 30 s: they are written just before each connection, never all at the start (a 25 s ramp would outlive them).
- A test that waits on a condition needs a deadline (`bounded` in `internal/swarm`), or a miss hangs the suite instead of failing.
