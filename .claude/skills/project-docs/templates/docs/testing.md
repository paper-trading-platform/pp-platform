# Testing
<!-- agent-kit 1.7: template testing -->

<!-- The test policy. /feature-spec builds its test plan from the table below; /feature-report and /bugfix must show evidence against it; /pr refuses to call a change tested without it. Adapt the rows to the stack, but keep the principles. -->

## Commands
| Kind | Command | Runs in CI? |
|---|---|---|
| Unit | `<cmd>` | <yes/no> |
| Integration | `<cmd>` | |
| End-to-end | `<cmd>` | |
| Types + lint | `<cmd>` | |

Required checks before merge: <list>, enforced by branch protection on <branches>.
<!-- If nothing enforces them yet, say so plainly: "Not enforced: no CI runs tests on PRs." That gap is the first thing to fix. -->

## What each kind of change requires
<!-- The core of the policy: risk decides the test, not a quota. A change may hit several rows. -->
| If the change touches… | It needs |
|---|---|
| Business, money or calculation logic | Unit tests with realistic data and the edge cases that matter here (zero, negative, duplicates, rounding, currency, time zones, empty input) |
| A bug fix | A regression test that **fails before the fix** and passes after; the red run is part of the evidence |
| An API endpoint, job or cron | An integration test through the real handler against a real store (test DB, in-memory DB, test container), not mocks of our own code |
| An external service | A test of the failure path (timeout, error, quota exceeded) proving the safe fallback |
| A data migration | A dry run on a copy of real data; running it twice is harmless; old code can still read the new data (safe rollback) |
| A UI component | Tests of its states (loading, empty, error, success) and key interactions |
| A critical user path (listed below) | An end-to-end smoke test |
| A security boundary (auth, permissions, paths, input from users) | Negative tests: the forbidden thing is refused |
| Configuration | Startup fails fast with a clear message on a missing or invalid value |
| Pure refactor | Existing tests stay green and unchanged; if a test had to change, it wasn't a pure refactor |

## Critical paths
<!-- The 3–5 user journeys that must never break. Each gets an end-to-end smoke test. More than ~5 means e2e becomes slow and flaky; push the rest down to integration tests. -->
1. <…>

## What makes a test count
1. **It fails when the behavior breaks.** For the key tests of a change, prove it: break the code on purpose (flip a condition, remove a line), watch the test go red, restore. A test that stays green is decoration.
2. **It asserts outcomes**: the returned value, the stored record, the response, the rendered state. Not "function X was called".
3. **It doesn't mock the thing under test.** Mock only at boundaries we don't own (third-party APIs, the clock), and prefer fakes over mocks.
4. **It has one reason to fail, and its name says the behavior**: `rejects_path_traversal`, not `test_files_3`.
5. **It is deterministic**: no real network, no uncontrolled time or randomness, no sleeps.
6. **Snapshot-only tests don't count** as testing behavior.

## What we don't do
- No global coverage percentage target. It gets gamed, especially by generated tests. Coverage of changed lines is a signal a reviewer looks at, not a gate.
- No tests written to raise a count.
- No deleting, skipping or loosening a failing test to get green. A skipped test needs a reason and an issue link next to it.

## Test data
<!-- Where fixtures live, how to seed a local/test DB. Never real personal data in fixtures; generate or anonymize it. -->

## Gotchas
