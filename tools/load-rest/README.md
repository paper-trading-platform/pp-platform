# tools/load-rest

Two k6 scripts that load the REST API through the gateway (E13.4): `bars.js` reads market bars, `orders.js` places market orders. Each prints p50, p95 and p99 latency, the request rate and the error rate, and writes them as JSON under `results/`.

Scope, strategy and the gate are in [AGENTS.md](AGENTS.md). Project-wide rules: [constitution](../../docs/CONSTITUTION.md).

## Status
The scripts and the offline test are built and green (`make test`, `make lint`). **The real run against the dev stack is not part of this WP and has not been done** (D5): `bars.js` needs the running stack, `orders.js` also needs a ledger behind the gateway, which the compose stack does not have yet. The thresholds are placeholders (D4) until E13.5 sets them from the design.

## What each script measures

| Script | Requests | What it does not measure |
|---|---|---|
| `bars.js` | `GET /api/market/instruments/{symbol}/bars` at a constant rate (default 50/s for 60 s), cycling the symbols (`SYMBOLS`) and the intervals `1m`, `5m`, `1d`, each the newest page of `LIMIT` bars (default 200; no `from`/`to`: bars keep their replayed times, ADR-017, so a wall-clock window would time empty pages). An empty page is counted apart (`bars_latency_empty`) and fails the checks | the cursors (`prevCursor`, `nextCursor`), the stream, correctness of the bar values (only the status and the `items` array are checked) |
| `orders.js` | `POST /api/ledger/orders` market orders at a constant rate (default 5/s for 60 s), buys first and sells after, a fresh `Idempotency-Key` each | the fill's price, slippage or cash (the ledger is not inspected), limit orders, cancels, reads of orders, idempotent replay (no key is sent twice) |

Both report, from `handleSummary`: the request count and rate, the dropped iterations (the open-model signal, D2), the error rate, p50, p95, p99, avg and max of `http_req_duration`, the latency of each outcome, the check results, and the thresholds. Thresholds: bars `http_req_duration` p95 below 200 ms, orders p95 below 300 ms (D4); both `http_req_failed` below 1 %.

`orders.js` counts two known refusals under their own counters and trends, not as a failure: `insufficient-position` (422) and `no-price` (422, no latest price yet). A `401` stops the run with a message.

## Variables
Set them in the environment before `make bars` or `make orders`. Defaults are in brackets.

| Variable | Default | Applies to |
|---|---|---|
| `BASE_URL` | `http://localhost:8088` (the dashboard, which forwards `/api` to the gateway) | both |
| `RATE` | `50` (bars), `5` (orders) | both: requests per second |
| `DURATION` | `60s` | both: `60s` or `5m`; orders at most `14m` |
| `PREALLOCATED_VUS` / `MAX_VUS` | `50` / `200` (bars), `10` / `50` (orders) | both |
| `SYMBOLS` | `BTCUSDT,ETHUSDT` | bars |
| `SYMBOL` | `BTCUSDT` | orders |
| `QTY` | `0.00100000` | orders: an 8-decimal string, sent as given |
| `USERS` | `5` (1 to 8) | orders: users registered at setup |
| `RESULTS_DIR` | `results` | both: where the summary JSON goes (gitignored) |
| `I_UNDERSTAND_THIS_LOADS_A_STACK` | unset | both: set to `1` only for a stack you own and understand, to allow a host that is not local |

`GATEWAY_PORT` in `deploy/compose/.env` (8089) reaches the gateway directly: set `BASE_URL=http://localhost:8089` for that. The dashboard's address (8088) is the default because it is the front door a browser uses.

## The safety switch
Both scripts refuse to start unless `BASE_URL` is `localhost`, a loopback address (`127.x.x.x`, `::1`) or a single-label name that starts with a letter (a compose service name such as `gateway`; all-digit or hex hosts such as `134744072` or `0x7f000001` are addresses and are refused). Anything else, such as `example.com`, stops at start with an error. Only `I_UNDERSTAND_THIS_LOADS_A_STACK=1` allows it. The orders script also registers users: they are on `@load.test` with generated passwords that are never printed.

## Running against compose
The stack is started by the owner, never by these scripts:

```bash
make -C deploy up-app                 # the dev stack (ports on 127.0.0.1)
make -C tools/load-rest bars          # market bars through the dashboard, defaults
RATE=20 DURATION=30s make -C tools/load-rest bars
BASE_URL=http://localhost:8089 make -C tools/load-rest orders   # orders: needs the ledger, see below
```

- **Orders need the ledger behind the gateway.** The compose stack does not run the ledger yet (a separate WP), so `POST /api/ledger/orders` fails there and the run reports it as failed checks and a crossed threshold. That is a finding about the stack, not a bug in the script.
- **Auth's limit:** all requests from the host come from the docker bridge address, so they share one bucket of 10 registrations and 10 logins a minute. `USERS=5` uses 5 of each. A second `orders` run within a minute gets a 429 at setup: wait a minute.
- **Tokens last 15 minutes:** the order scenario is capped at 14 minutes.

## Results
Each run writes `results/<script>-<timestamp>.json` (the folder is gitignored and never committed, D6). The file has the config, `requests`, `droppedIterations`, `errorRate`, `latencyMs` (the scenario's own requests: `http_req_duration{name:bars}` or `{name:orders}`; setup's register and login are not in it), `latencyAllRequestsMs`, `outcomes`, `counters`, `checks`, `thresholds` and `notMeasured`. Latency is in milliseconds.

## Offline test and lint
```bash
make -C tools/load-rest test    # the stub (node:26), the stub contract check, both scripts for a few seconds, the refusal check, the summary checker
make -C tools/load-rest lint    # k6 inspect on both scripts, node --check on the stub and the checker
```
Nothing here touches a running stack. Every container the target starts is removed when it ends.

## Images (ADR-019 point 4)
k6 runs only as the unmodified image, never installed or linked:

| Image | Pinned as | Digest (sha256) | Version check |
|---|---|---|---|
| `grafana/k6` | `v2.4.0` | `3d8e5c7f1d53ec59408c2ffbd9943602a0985ffcbd4a2430ec00f3ffca89796e` | `k6 v2.4.0 (commit/dd9395906d, go1.27.3, linux/amd64)` |
| `node` | `26` | `f8e5d4bb28fa55c74f1345166a082a10b7c68f22304350c1ce0d18358ae94996` | `v26.13.1` |

The k6 digest was read from the local image pulled with `docker pull grafana/k6:latest` on 2026-12-31, which was v2.4.0. The Makefile pins both by version and digest. k6 is AGPL-3.0, so it is an image run in a dev test, never shipped.
