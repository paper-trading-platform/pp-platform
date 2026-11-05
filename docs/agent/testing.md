# Testing
<!-- agent-kit 1.7: template testing -->

Risk decides the test, not a quota ([ADR-006](decisions/ADR-006-risk-based-testing.md)). Stack specifics are in the [conventions](conventions.md) stack files.

## Commands
| Kind | Command | Runs in CI? |
|---|---|---|
| Unit and integration, one folder | `make -C <folder> test` | planned (E0.6, path-filtered per folder) |
| Everything | `make test` | planned |
| Lint and format, one folder | `make -C <folder> lint` (added in each folder's first WP) | planned |
| Contracts | `make -C contracts test` (schema and OpenAPI lint, from E0.3 and E0.5) | planned |
| Service contract conformance | Service-local command against its pinned contract release bundle | planned: after E0.10 |
| End-to-end | the E0.8 smoke script against `make up` | planned |

Required checks before merge: the WP's acceptance checks and its folder's `make test` and `make lint`. **Not enforced yet:** no CI exists until E0.6. Until then, the person merging runs them and pastes the result into the WP's Result section.

## What each kind of change requires
| If the change touches… | It needs |
|---|---|
| Money, prices, P&L, slippage, rounding (E6.3, E6.5, E8.x, E10.3) | **Test first.** Property tests for the arithmetic, plus hand-computed example tables (zero, one unit, max scale, rounding boundaries, partial sells). Break-it check mandatory |
| Concurrency or races (E1.5, E2.2, E5.3 to E5.5, E6.2, E6.9, E6.12, E7.5) | Real parallel execution against real stores (or a fake clock for timing), repeated enough to fail reliably when the guard is removed. Break-it check mandatory |
| A consumer or a retried call | A redelivery test: the same message or call twice changes nothing |
| An HTTP endpoint | An integration test through the real handler against real Postgres and Redis (Testcontainers), not mocks of our own code |
| Identity, tokens, tickets, ownership checks (E1, E5.1, E6.7, E12.2) | Negative tests: the forbidden thing is refused (another user's order, a reused refresh token, an expired ticket, a trader on an admin route) |
| A migration or schema (E1.1, E3.1, E6.1) | Verified on a real database: constraints reject bad rows, and running the migration twice is harmless |
| A contract | Lint passes; a broken example fails the check |
| A Kafka contract producer (after the repository split) | Validate canonical valid and negative fixtures from the service's pinned release; emitted fixtures must match that release |
| A Kafka contract consumer (after the repository split) | Accept canonical valid fixtures for every supported release, tolerate unknown fields it does not need, and test malformed input against the service's failure policy |
| A UI component | Tests of its states and key interactions; a fake `EventSource` for streaming |
| A bug fix | A regression test that fails before the fix; the red run is part of the evidence |
| A pure refactor | Existing tests stay green and unchanged |

## Critical paths
Each gets an end-to-end check. The E0.8 script grows to cover them:
1. Register, log in and get a token (Layer 2).
2. Start a replay and see bars and the latest price for a symbol (Layer 1).
3. Place a market order, then the portfolio shows the position and the cash change (Layer 3).
4. Place a limit order, the tick crosses it, it fills once, and the cash is correct (Layer 4).
5. The stream disconnects, reconnects with a fresh ticket, and order state is resynced (Layer 2 and 4).

## What makes a test count
1. **It fails when the behavior breaks.** For the key tests of a WP, break the code on purpose (flip a condition, remove a lock), watch the test go red, and restore. Record it in the WP Result.
2. **It asserts outcomes:** the stored row, the response, the cash balance. Not "function X was called".
3. **It doesn't mock the thing under test.** Fakes only at boundaries we don't own, plus the clock.
4. **One reason to fail, and a name that says the behavior.**
5. **Deterministic:** no real network outside Testcontainers, no uncontrolled time or randomness, no sleeps.
6. Snapshot-only tests don't count as testing behavior.

## What we don't do
- No global coverage percentage gate. Coverage is reported where the stack makes that cheap, and a reviewer looks at it.
- No tests written to raise a count.
- No deleting, skipping or loosening a failing test to get green. A skipped test needs a reason and a WP or issue reference next to it.

## Test data
Fixtures are generated (E2a.5 synthetic generator) or small real public samples (E2a.2 golden files), committed with their source noted. No personal data. Seeded users for demos come from E15.4.

## Hidden checks
Comparison runs use hidden checks kept by the owner outside the repo ([devflow/agent-comparison.md](devflow/agent-comparison.md)). They never live in the repo, so no agent can read them.

## Planned multi-repository contract conformance

[ADR-014](decisions/ADR-014-separate-service-repositories-and-versioned-contracts.md), as amended by [ADR-015](decisions/ADR-015-domain-repos-with-umbrella.md) (releases are umbrella git tags named contracts/vX.Y.Z), makes a versioned contracts release the shared test input, not shared runtime code. When E0.10 and the service adoption WPs are implemented:

1. each service pins one immutable contract release;
2. producer and consumer tests run against that release’s canonical fixtures;
3. a service CI check fails if its local event model no longer conforms to the pinned release;
4. while a producer migration supports multiple releases, consumers test every still-supported release; and
5. the platform compatibility report records adoption before an old release can be retired.

No multi-repository conformance command or CI workflow exists yet.

## Gotchas
