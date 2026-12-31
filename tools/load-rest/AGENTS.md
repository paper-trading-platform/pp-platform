# tools/load-rest/: REST load scripts

Two k6 scripts load the REST API through the gateway: `bars.js` (market bars, public) and `orders.js` (market orders, with users it registers itself). Each reports p50, p95 and p99 latency, the request rate and the error rate, so E13.5 can compare them with the design's numbers. Epic E13 (E13.4), Core since [ADR-019](../../docs/agent/decisions/ADR-019-load-test-in-core-extended-on-paper.md). The root [AGENTS.md](../../AGENTS.md), the [constitution](../../docs/CONSTITUTION.md) and the [testing policy](../../docs/agent/testing.md) apply. How to run it: [README.md](README.md).

## Goal
A reproducible answer to "how long does a bar read or a market order take at N requests a second", run against a dev or throwaway stack, with the numbers written as JSON and never committed.

## Strategy
- **Contracts are the only source.** Paths, bodies and status codes follow `contracts/openapi/` (`market-data.yaml` getBars, `ledger.yaml` placeOrder and MarketOrderRequest, `auth.yaml` register and login). The scripts never read a service's code or storage.
- **k6 runs only as the unmodified `grafana/k6` image**, pinned by version and digest in the Makefile ([ADR-019](../../docs/agent/decisions/ADR-019-load-test-in-core-extended-on-paper.md) point 4). Nothing is installed on the host and no npm package is used. k6 is AGPL-3.0: it is run, never linked or shipped.
- **Open model:** a constant arrival rate (D2). A slow server shows as latency and dropped iterations, not as a lower request rate.
- **Money is a string.** Quantities are 8-decimal strings from the environment and go out as given. Never a JS number, never formatted at run time.
- **Offline gate:** `make test` runs both scripts for a few seconds against the stub in `stub/` (Node `node:http`, in a `node:26` container). The stub enforces the contract's refusals (the `Idempotency-Key`, the 8-decimal quantity, the bearer token, the 422 answers), so a broken script goes red.
- Layout: `bars.js` and `orders.js` are the scripts; `lib/common.js` holds the guard, the env parsing and the summary; `stub/server.js` is the offline stand-in; `test/` has the harness (`run.sh`), the stub contract check and the summary checker.

## Work packages
| WP | Title | Needs |
|---|---|---|
| E13.4 | REST load scripts ([spec](../../docs/wp/E13.4.md)) | E4.4, E6.5, E1.2, E1.3 |

## Folder rules
- **Safety:** a script refuses to start unless `BASE_URL` is `localhost`, a loopback address or a single-label name that starts with a letter (a compose service name), or `I_UNDERSTAND_THIS_LOADS_A_STACK=1` is set. Never point it at anything but a dev or throwaway stack.
- **Users:** `orders.js` registers at most 8 users on `@load.test`, with random emails and passwords generated at run time. Passwords and tokens are never printed, logged or written to a result.
- **Results** go under `results/` (gitignored). They are never committed (D6).
- **Thresholds are placeholders** (D4): bars p95 200 ms, orders p95 300 ms, until E13.5 sets them from the design. A threshold miss is a finding, not a broken script.
- A change to the gateway, the contracts or a service is not made here.

## Gate
- `make test`: the stub contract check, both scripts for a few seconds against the stub (every check must pass, the summary must have p50, p95 and p99), and a refusal check (a non-local host without the switch must not start).
- `make lint`: `k6 inspect` on both scripts and `node --check` on the stub and the checker.
- The real run is recorded in the WP Result, not part of the gate. It needs the dev stack, which the owner starts (D5).

## Pitfalls
- A closed model (fixed virtual users) hides a slow server: requests per second drop instead of latency rising. Keep the arrival-rate executors.
- Auth allows 10 registrations and 10 logins a minute per client address, and everything from the host looks like one address. A run makes `2 x USERS` auth calls; a second run within a minute gets 429 at setup.
- Tokens last 15 minutes, so `DURATION` is capped at 14 minutes.
- A sell before a buy of the same user is `insufficient-position` (422). The script buys first and sells after, and counts any refusal of that kind under its own counter, not as a failure.
- `http_req_failed` counts a 422 as a failure unless it is expected, so the script declares the two known refusals as expected and checks the rest itself.
- The headline latency (`latencyMs`) is the scenario's own requests; setup's register and login are only in `latencyAllRequestsMs`. A run fails on `checks` below 99 % and the test requires real fills and non-empty bar pages.
