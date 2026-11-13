# Current state
<!-- agent-kit 1.7: template CURRENT_STATE -->
Updated: 2026-11-13 (handoff; no WP work since 2026-11-10)

- Running: the E0.4 compose stack, all 6 services healthy (checked via `docker compose ps` on 2026-11-10); `make -C deploy down` stops it.
- Last verified: 2026-11-10: E0.13 acceptance 9 of 9 (36 tests in each of five repos; live commits refused or allowed as specified in fresh clones); E0.6-tr, E0.6-ie and E0.6-web acceptance 7 of 7 each, and CI green on each repo's main after the merge; E0.10 acceptance 5 of 5 (`make -C contracts test` with 23 new tests, `check-pins` OK for four repos); CI on PR #3 (`docs`, `secrets`) green and merged as `2c534b6`; E0.8 acceptance 5/5 (`make test` under `-race`, `make lint`, the two `make e2e` failure paths, empty diff outside the folder) and a fresh-context review with no findings. Same day: E0.4 acceptance 1 to 6 and `make test` 15 of 15 OK, with break-it cases for the `verify` modes. Earlier, 2026-11-06:
  - E0.5: `make test` in `contracts/` passed (tick, event and OpenAPI checks, about 45 seconds), and all 5 acceptance checks passed.
  - Toolchain: Node 26.13 is now the nvm default (it was 18), plus .NET 10.0.403, Go 1.27.3, make 4.4.1, Python 3.13 and uv 0.9.
  - `make status` showed all five repos clean and in sync with the organization paper-trading-platform.
- In flight: none. E0.13 (pre-commit secret scan, all five repos) is Done and merged (`0f241b5` in pp-platform).
  - Done: E0.1, E0.2, E0.3, E0.4, E0.5, E0.6 (umbrella CI; actionlint not run), E0.6-md, E0.6-tr, E0.6-ie and E0.6-web (domain-repo CI), E0.7 (open questions), E0.8, E0.9, E0.10 (contract pins; bundles and E0.11 deferred), E0.13 (pre-commit secret scan), E0.12 (permissions, ADR-016; hidden check pending). E0.2, E0.3 and E0.5 have hidden checks pending the owner; E0.8's hidden check is pending; E0.9 has an owner review pending.
  - **Ready:** E6.3 (critical area: money), E7.1.
- Repos ([ADR-015](decisions/ADR-015-domain-repos-with-umbrella.md)): the umbrella plus four domain repos, all private in the GitHub organization paper-trading-platform, with team core (write access).
  - Contract releases: contracts/v0.1.0 (ticks and events) and contracts/v0.2.0 (plus OpenAPI) and contracts/v0.3.0 (plus permissions, E0.12), all pushed to origin on 2026-11-10. The domain repos still pin v0.1.0.
  - Release bundles and E0.11 are deferred (E0.10 decision, 2026-11-10). Each domain repo now has CI (lint and test, contract pin, secret scan).
- Half-done / uncommitted: none; local `main` = `origin/main` at the commit that contains this note. Local WP branches (`wp/E0.4-compose`, `wp/E0.8-smoke`, `wp/E0.12-permissions` and older) and the `wp/*-base` tags are kept, not pushed, until the owner says to delete them.
- Blocked / needs owner:
  - add OleksiiIzv to team core once they accept the invitation (still pending on 2026-11-06);
  - run E0.5's two hidden checks;
  - write E6.3's three and E7.1's two hidden checks outside the repo;
  - add the requirements document; every other undecided topic (teammates, data, deployment, deliverable) is in [open-questions.md](open-questions.md).
  - Later, not needed in layer 0 (owner decision 2026-11-10): a project-scoped fine-grained `GH_TOKEN` for agent sessions (how: [context.md](context.md), "Project-scoped token"). Agents use the owner's `gh` login until then.
  - Untried: whether Codex and Cursor load the skill copies.
- Layer 1 planned (2026-11-10, later the same day): [layer-1-plan.md](../wp/layer-1-plan.md) with 30 specs in `docs/wp/` (E0.14 to E0.16 glue, E2a.1 to E2a.8 including the owner's probe E2a.8, E2.1 to E2.6, E3.1 to E3.6, E4.1 to E4.4, E11.1 to E11.3) and [ADR-017](decisions/ADR-017-replay-clock.md) (replay clock, Accepted). Owner decisions: compose app profile, autostart replay, instruments as a contract (v0.4.0), brief specs, the agent decides and records, review per WP. Committed to pp-platform `main` with this note.
- Two machines (owner, 2026-11-13): the laptop (portable) and a home desktop, working Layer 1 in parallel. Do E0.14 → E0.16 first (either machine), then split:
  - **home desktop** (Docker-heavy, long runs): lane C tick-writer E3.1 to E3.6, lane D market-data-api E4.1 → E4.3, E4.4 → E4.2, and finally E0.15. Its first `make up` also verifies E0.4 on a second machine.
  - **laptop** (light): lane A dataset-prep E2a.8 (and the real probe run), E2a.1 → E2a.5, E2a.6, E2a.7; lane B ingestion E2.1, E2.2 (no Docker), then E2.3 to E2.6 here with the stack up or moved to the desktop; dashboard E11.1 → E11.3.
  - Rules: one folder on one machine at a time; `make pull` before each WP and again right before updating this file and ROADMAP.md, then commit and push at once; base tags are local, so set them on the machine that runs the WP; a refused push to pp-market-data `main` is fixed by `git pull --rebase` in that repo. New machine setup is in [context.md](context.md) and the [user guide](../USER-GUIDE.md) (`make clone`, `make hooks`, `make check-tools`, `deploy/compose/.env`).
- The whole-app data flow (planned) is now drawn in [architecture.md](architecture.md#main-flows).
- Next step: all Layer 1 specs approved by the owner (2026-11-10). Ready now: E0.14, E2a.8, E2a.1 (`/wp <ID>`). Then E0.14 → E0.16, and in parallel E2a.8, E2a.1, E2.1, E3.1, E11.1. The real probe run (owner) picks the data plan and settles the dataset months and symbols. Remaining friction follow-ups: the Redis/MinIO wording in the build roadmap, and the agent-kit candidates (low urgency). The `wp` skill and template update is done (2026-11-10). E6.3 (critical, money) and E7.1 are Ready and independent. Hidden checks and `GH_TOKEN` for agents are optional and deferred. Unverified: E0.4 on a machine other than the owner's Windows 11; actionlint was never run. Rule from E0.6: docs links into the private domain repos must be written `repo-name:path`.
