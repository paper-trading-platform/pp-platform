# ADR-001: One monorepo at the workspace root, agent-kit docs with WP specs in docs/wp
<!-- agent-kit 1.7: template adr -->

Status: Accepted, repository part superseded by [ADR-014](ADR-014-separate-service-repositories-and-versioned-contracts.md), then [ADR-015](ADR-015-domain-repos-with-umbrella.md) (the docs layout still holds) · Date: 2026-11-03

## Context
The roadmap left the repo structure open (E0.7). The workspace folder already holds two separate tool checkouts (agent-kit, ECC). Agents need one place to find rules. WPs need stable spec files, keyed by ID, that can be handed to several agents in turn.

## Options considered
| Option | Pros | Cons |
|---|---|---|
| Monorepo at the workspace root, tool checkouts gitignored | nothing moves; one clone holds every service and the contracts | tool repos sit inside the tree (ignored) |
| Monorepo in a subfolder | clean separation | an extra level; paths differ from the roadmap |
| Repo per service | strong isolation | contracts and cross-service changes get hard; agents lose the whole picture |
| WP specs in `docs/agent/changes/<date>-<slug>/` (agent-kit native) | every kit skill works unchanged | keyed by date, not ID; harder to hand over by ID |
| WP specs in `docs/wp/<ID>.md` (hybrid) | keyed by ID; matches the roadmap and the comparison protocol | kit skills that write into `changes/` must be pointed at `docs/wp/` |

## Decision
One monorepo at the workspace root, with the folder layout from the roadmap's domain table. `agent-kit/` and `ECC/` are gitignored. Living docs follow agent-kit 1.7 (`AGENTS.md`, `docs/agent/`). WP specs live in `docs/wp/<ID>.md`, made from `docs/wp/_template.md`. Work that is not a WP (bugs, incidents, spikes) may still use the kit's date-keyed changes folder under docs/agent/changes, created when first needed. The constitution is `docs/CONSTITUTION.md`, and the full roadmap is `docs/roadmap/build-roadmap.md`.

## Consequences
- `CLAUDE.md` tells Claude Code to write WP specs to `docs/wp/`. Other tools follow the map in `AGENTS.md`.
- `check-docs` does not scan `docs/wp/`, `docs/roadmap/` or `docs/CONSTITUTION.md`, so links there are checked by hand or with `/docs-check`.
- A friction candidate: agent-kit could support a WP layout keyed by ID natively.

## Revisit if
Kit skills keep writing to the wrong place, or a teammate's tool cannot follow the map.
