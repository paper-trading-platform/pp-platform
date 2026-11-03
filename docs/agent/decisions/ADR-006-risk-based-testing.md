# ADR-006: Risk-based testing, no coverage gate
<!-- agent-kit 1.7: template adr -->

Status: Accepted · Date: 2026-11-03

## Context
ECC mandates TDD everywhere, with an 80% coverage gate. agent-kit sets tests by risk, with a break-it check. Tests written by agents are especially prone to gaming coverage numbers.

## Options considered
| Option | Pros | Cons |
|---|---|---|
| Risk-based: test first on money, auth and concurrency; tests per "done when" elsewhere; coverage reported, not gated | effort goes where mistakes are expensive | needs judgement per WP |
| ECC strict: TDD everywhere, 80% gate | uniform | gamed by generated tests; slows infra and UI WPs |
| Gate only the critical folders | a middle ground | the gate can still be gamed |

## Decision
Risk-based, as written in [testing.md](../testing.md). Money, identity and concurrency WPs are test-first, with property and race tests and a mandatory break-it check. Everything else is tested to its acceptance checks. Coverage is reported where it is cheap to measure, and never gated.

## Consequences
WP specs must name their tests concretely. The comparison protocol's hidden checks catch shallow test suites.

## Revisit if
Hidden checks repeatedly catch bugs in folders without test-first rules.
