# Conventions
<!-- agent-kit 1.7: template conventions -->

Rules that hold in every folder. Stack-specific rules: [.NET](conventions/dotnet.md), [Go](conventions/go.md), [Angular](conventions/angular.md), [Python](conventions/python.md). A folder's `AGENTS.md` adds only what is specific to it.

## Architecture rules
| Rule | Why | Enforced by |
|---|---|---|
| A WP edits only its domain folder | parallel agents never collide; comparison runs stay clean | WP checklist: diff outside the folder must be empty |
| Services share only a pinned contracts release, never code ([ADR-003](decisions/ADR-003-no-shared-code.md), [ADR-014](decisions/ADR-014-separate-service-repositories-and-versioned-contracts.md)) | services evolve and get tested independently; agent context stays small | review; planned conformance CI |
| A contract change is its own WP, merged before its consumers change | consumers build against a frozen contract | review; contract lint in CI (E0.6) |
| No service reads another service's storage, except the read models published in `contracts/` ([ADR-008](decisions/ADR-008-published-read-models.md)) | database per service; schemas can change safely | review; read-only DB role for read-model consumers |
| Every consumer is idempotent, and a redelivery test proves it | delivery is at-least-once everywhere | WP acceptance checks |
| Internal endpoints are never routed through the gateway | the order engine's fill endpoint must not be reachable by users | gateway route table review (E12.1) |

## Code rules
| Rule | Why | Enforced by |
|---|---|---|
| No floating point for money or quantity, in any language | rounding errors become cash errors | review; E6.3 property tests; a grep check in CI once E0.6 exists |
| All times are UTC; ticks use microseconds since the epoch | replay, ordering and aggregates depend on one clock | contracts (E0.2); tests |
| Time and randomness are injected (a clock interface, seeds) | concurrency and replay tests must be deterministic | review; fake-clock tests |
| Config is read and validated once at startup, and startup fails fast with a clear message | a misconfigured service must not half-run | a startup test per service |
| Errors leaving an HTTP API use the shared error format in `contracts/` (ProblemDetails shape) | one error shape for the dashboard | contract tests |

## Naming and files
- Folders and files use kebab-case, except where a stack's idiom says otherwise (C# PascalCase files, Go lowercase packages).
- Tests live next to the code in Go, in a sibling test project in .NET, under the source tree in Angular, and in a tests folder in Python.
- Kafka topics, event names and keys are named only in the canonical contracts release. Code refers to locally generated or copied constants from its pinned release.

## Errors and logging
- Structured JSON logs to stdout, one line per event, with `service`, `level`, `msg` and the request id (from the gateway, E12.3) when there is one.
- Never log passwords, tokens, refresh tokens, stream tickets, idempotency-key bodies or `.env` values.
- An error that changes money or identity state is logged with the account or user id, never the email.

## Dependencies and licenses
- Permissive licenses only by default: MIT, Apache-2.0, BSD-2/3-Clause, ISC, MPL-2.0, 0BSD, Unlicense, CC0.
- GPL / LGPL / AGPL / SSPL / BSL / source-available or commercial: only with the owner's approval and an ADR. **Known traps:** MediatR, AutoMapper and FluentAssertions moved to commercial licenses in 2025. Do not add them without an ADR.
- License check per stack: chosen in the stack's first WP and run in CI (E0.6).
- Prefer the standard library and existing dependencies over adding a new one for a small job.

## Tooling
| Tool | Purpose | Config | Command | Runs in |
|---|---|---|---|---|
| make | one entry point per folder | `Makefile` (root and per folder) | `make test`, `make -C <folder> test` | local, CI |
| .editorconfig | whitespace, line endings | `.editorconfig` | — | editor |
| Per-stack linters and formatters | see the stack files | per folder | per folder `make lint` (added in each folder's first WP) | local, CI |
| gitleaks or similar | secret scan | to decide in E0.6 | — | CI |

## Scripts (shell and beyond)
- **Shell is glue**: a linear list of commands, roughly 30 lines for a host-side script. POSIX `sh`, `set -eu`, LF endings. Scripts that run inside a container image (init scripts and their `verify` modes) may hold more, because the image has no Python or Go; if one passes about 150 lines or needs real data handling, replace it with a small program in a stack language.
- **Logic goes in a real language**: once a script parses data, loops with conditions or asserts results, write it in the folder's stack language (Python or Go; .NET `dotnet` tool for .NET folders) so that checks are named, testable and print a reason when they fail.
- **A check script is a checklist.** The top-level file only calls named helpers (`assert_healthy kafka`) and each helper prints `OK <what>` or `FAIL <what>` and exits non-zero. No bare `test`/`grep` that fails silently.
- **Put verification next to the thing it verifies.** Prefer the platform's own mechanism (Compose `healthcheck` and `--wait`, a `verify` mode on the init script that creates the thing, a `.sql` file for database checks) over re-implementing it from the host.
- Example: [deploy/compose/check.sh](../../deploy/compose/check.sh).

## Git
- Five repos ([ADR-015](decisions/ADR-015-domain-repos-with-umbrella.md)); git commands run in the repo that owns the folder. Trunk-based in each: `main` plus short branches `wp/<ID>-<slug>`. Comparison runs use `wp/<ID>-run-<agent>-<n>` ([ADR-005](decisions/ADR-005-trunk-branching.md)).
- Conventional commits, scoped by folder: `feat(ledger): market order flow (E6.5)`. The WP id goes in the subject or the body.
- One WP per PR. A commit never mixes two folders, except a contract WP that also updates `docs/`.

## Deliberate choices
- No shared libraries between services ([ADR-003](decisions/ADR-003-no-shared-code.md)). Some duplication of plumbing is expected and accepted.
- No MediatR, no repository layer and no AutoMapper in .NET ([ADR-002](decisions/ADR-002-dotnet-vertical-slices.md)).
- No coverage percentage gate ([ADR-006](decisions/ADR-006-risk-based-testing.md)).

## Gotchas
