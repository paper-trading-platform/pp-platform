# tools/e2e-smoke/: end-to-end smoke test

A Go test that drives the running platform through its critical path: register, log in, replay, price, market buy, idempotent retry, portfolio. Epic E0 (E0.8). It is the acceptance check for Layer 3, E14a.6 and E14b.3. The root [AGENTS.md](../../AGENTS.md), the [constitution](../../docs/CONSTITUTION.md) and the [Go conventions](../../docs/agent/conventions/go.md) apply.

## Goal
One command tells whether the whole app works end to end. Until it does, the test says exactly which step is missing.

## Strategy
- **Contracts are the only source.** Requests and responses follow `contracts/openapi/` (E0.5). It never reads a service's code or database.
- **Standard library only:** `net/http`, `encoding/json`, `math/big` for exact money checks.
- **Steps, not one big assertion.** Each step logs `STEP n <name>: ok`, or fails with the reason.
- **Configuration from the environment** (`.env.example`). No credentials in code.

## Work packages
| WP | Title | Needs |
|---|---|---|
| E0.8 ★ | End-to-end smoke test ([spec](../../docs/wp/E0.8.md)) | E0.4, E0.5 |

## Folder rules
- Money is compared as integers parsed from decimal strings, with ADR-010's rounding. Never floats.
- The test never creates the admin user (auth seeds it, E1.1), and never starts or stops the stack.

## Gate
- `make test`: the unit tests.
- `make e2e`: the full run against a stack started with `make up` (expected to fail until Layer 3).

A stub today.

## Pitfalls
- The fill price includes slippage, so compute the expected cash from the returned fill price.
- Prices move between steps at 100x replay. Never assert that the polled price equals the fill price.
