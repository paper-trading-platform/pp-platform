# tools/sse-swarm

A Go load tool for the stream gateway (E13.3). It opens up to 5,000 SSE connections and reports how long a price takes from the moment it was produced to the moment each client read it, how many connections were refused or dropped, and the memory it used. E13.5 compares these numbers with the design's 5,000-connection target.

Scope, strategy and the gate are in [AGENTS.md](AGENTS.md). Project-wide rules: [constitution](../../docs/CONSTITUTION.md).

> **It writes stream tickets straight into Valkey.** Point it only at a dev or throwaway stack. It refuses a Valkey address that is not a loopback address, `localhost` or a compose service name unless you pass `--i-understand-this-writes-tickets`. A ticket expires after 30 s, so no ticket outlives a run. **The probe ticks do stay downstream:** tick-writer stores them (dataset `sse-swarm.synthetic`), builds bars for the probe symbols and keeps `price:latest:<probe symbol>`. That is harmless on a dev stack, because every probe symbol starts with `SWARMPROBE` (the tool refuses any other, so it can never take over a real instrument's latest price). To clear them: `DELETE FROM ticks WHERE dataset_id = 'sse-swarm.synthetic';` in the tick database and `DEL price:latest:SWARMPROBE` (one per probe symbol) in Valkey.

Latency is recorded only once every connection attempt has been answered (the hold), not during the ramp, so connects in progress do not mix into p99 and max; prices read during the ramp are still counted. A connection that asks late (a slow dial plus a slow answer beyond 30 s) finds its ticket expired and is refused with 401 `ticket-invalid`, which is the gateway's correct answer.

## What it does
1. Raises its open-file soft limit to the hard limit and refuses to start if that is below N + 100 (it says the numbers).
2. Writes one ticket per connection, **just before** that connection opens, with `SET stream-ticket:tk_<32 alphanumerics> <user uuid> EX 30 NX` (the key contract in `contracts/redis/keys.json`). It uses `ceil(N / 3)` random user ids, at most 3 connections each (the gateway's limit). It never calls auth, whose per-machine rate limit would cap the swarm.
3. Produces its own **probe ticks** to the `ticks` topic: valid Tick v1 events for the probe symbols (default `SWARMPROBE`), `tsUs` = the wall clock at send, rising `seq`, `datasetId` `sse-swarm.synthetic`, 20 per second per symbol by default. Replayed ticks carry historical timestamps and cannot time delivery.
4. Opens N connections at the ramp (default 200 per second) with `GET /stream?ticket=…&symbols=<probe symbols>` and the `Origin` header, then reads until the hold ends (default 60 s after every connection has been answered). One goroutine and one 4 KiB line buffer per connection; nothing is printed or allocated per event.
5. Prints the report.

Latency of a `price` event = the tool's wall clock when it read the event − the tick's `tsUs`, in whole microseconds (integer arithmetic; an HDR-style histogram with exact values below 2.048 ms and under 0.1 % error above; the maximum is exact). The tool and the probe producer share one clock, so run it on one host.

## What it measures, and what it does not
- **Includes:** the Kafka produce and fetch, the gateway's decode and hub, **conflation**, the socket write, and the swarm's own read. The gateway sends a symbol's newest price once per 250 ms flush, so a client sees at most 4 prices per second per symbol however fast the probe produces. With the default 20 ticks per second the newest tick at a flush is at most 50 ms old, so the median sits near 25 to 30 ms; at a probe rate of 1 to 4 per second the flush interval (up to 250 ms) dominates instead. A probe rate far above 4 per second measures conflation, not delivery.
- **Not exercised:** order events (they need the ledger), reconnects (`Last-Event-ID`), REST (E13.4), the one-hour session end, and the browser.
- **The machine counts.** The swarm, the gateway, Kafka and Valkey on one host share its CPUs, so the numbers are a floor for the design, not a prediction for a separate load generator. The report says the CPU count; record the memory yourself.
- The 5,000 connections are all `127.0.0.1` to one port; the ephemeral port range (`net.ipv4.ip_local_port_range`) must hold N.

## The report
A table (default) or JSON (`--json`): connections asked, opened, **refused** (counted by HTTP status and problem type, for example `429 urn:pptrade:problem:too-many-connections`; `connect-error` when no response came; `ticket-write-error`), **dropped** (`stream-error:<code>`, `closed` when the server ended the stream without one, `read-error`, `line-too-long`), prices, heartbeats, latency (count, min, p50, p95, p99, max in µs), the tool's own peak RSS (`VmHWM`), and, with `--gateway-metrics`, the gateway's `streamgw_connections`, `streamgw_events_sent_total` (price and order) and `streamgw_slow_consumer_disconnects_total` **before the run and at the end of the hold** (read just before the tool closes its connections, so `streamgw_connections` shows the held count). The end of the run is not a drop: connections still streaming when the hold ends are normal ends. "Unreadable prices" counts price events whose `tsUs` could not be read; "clock-behind" counts prices stamped after the tool's clock (set to 0 µs).

## Flags and environment
Flags win over the environment, the environment over the defaults. The Valkey password is read from `VALKEY_PASSWORD` only (there is no flag, so it never shows in a process list) and is never printed.

| Flag | Environment | Default |
|---|---|---|
| `--stream-url` | `SWARM_STREAM_URL` | `http://127.0.0.1:8090/stream` |
| `--origin` | `SWARM_ORIGIN` | `http://localhost:8088` (the gateway's `STREAM_ALLOWED_ORIGIN`) |
| `--valkey-addr` | `VALKEY_ADDR` | `127.0.0.1:6379` |
| – | `VALKEY_PASSWORD` | none |
| `--kafka-brokers` | `KAFKA_BROKERS` | `127.0.0.1:29092` (the compose dev stack's external listener) |
| `--kafka-topic` | `SWARM_KAFKA_TOPIC` | `ticks` (it must exist) |
| `-n` | `SWARM_CONNECTIONS` | `5000` |
| `--ramp` | `SWARM_RAMP` | `200` connections per second |
| `--duration` | `SWARM_DURATION` | `60s`, the hold after every connection has been answered |
| `--symbols` | `SWARM_SYMBOLS` | `SWARMPROBE` (at most 20, every client subscribes to all) |
| `--probe-rate` | `SWARM_PROBE_RATE` | `20` ticks per second per symbol |
| `--gateway-metrics` | `SWARM_GATEWAY_METRICS` | none; for example `http://127.0.0.1:9103/metrics` |
| `--json` | – | table |
| `--i-understand-this-writes-tickets` | – | off |

A ramp of 5,000 in one burst measures the accept queue, not steady streaming: keep the ramp modest and say it with the numbers (the report does).

## Run it against the compose dev stack
Start the stack (E0.4) and note its Valkey, Kafka (external listener) and stream gateway ports and the gateway's `STREAM_ALLOWED_ORIGIN`. The gateway's metrics listener is internal (`METRICS_LISTEN_ADDR`, default `127.0.0.1:9103`): publish it on the host if you want `--gateway-metrics`. Raise the gateway process's open-file limit too (5,000 sockets plus its own). Then, from this folder:

```bash
export GOTOOLCHAIN=go1.27.3 GOSUMDB=sum.golang.org
export VALKEY_ADDR=127.0.0.1:6379 KAFKA_BROKERS=127.0.0.1:29092 SWARM_STREAM_URL=http://127.0.0.1:8090/stream SWARM_ORIGIN=http://localhost:8088
go run ./cmd/sse-swarm -n 100 --ramp 50 --duration 30s --gateway-metrics http://127.0.0.1:9103/metrics
go run ./cmd/sse-swarm --json > swarm-5000.json     # N=5000, ramp 200/s, 60 s hold
```
The replay can run at the same time; the probe symbol is separate (`SWARMPROBE`) and no order uses it. Start with N=100.

## Commands
`make test` (`go test -race ./...`, off the network), `make lint` (gofmt, `go vet`), `make build` (writes `bin/sse-swarm`, gitignored).
