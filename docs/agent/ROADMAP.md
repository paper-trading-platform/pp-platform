# Roadmap
<!-- agent-kit 1.7: template ROADMAP -->

The short version, for the owner and for agents. Each line links to where the detail lives. The full epic and WP tables are in the [build roadmap](../roadmap/build-roadmap.md); the principles are in the [constitution](../CONSTITUTION.md).

## In short
- **Goal:** Layer 3 (market orders end to end) is the must-ship line, in under two months, with the graded docs (E15) alongside. Layers 4 and 5 are the target if time allows, with the load test (E13) alongside. The other Extended epics are design only and become the final document's extensions chapter ([ADR-019](decisions/ADR-019-load-test-in-core-extended-on-paper.md)).
- **Unit of work:** a WP = one folder, one PR, checks as commands. Spec file: `docs/wp/<ID>.md` ([template](../wp/_template.md)).
- **Second goal:** compare agents (Claude Code, Cursor, Codex CLI) on the ★ WPs ([protocol](devflow/agent-comparison.md)), and turn what we learn into agent-kit improvements ([friction log](devflow/friction-log.md), [ECC backlog](devflow/ecc-backlog.md)).
- **Cut order** ([ADR-018](decisions/ADR-018-admin-in-core.md), [ADR-019](decisions/ADR-019-load-test-in-core-extended-on-paper.md)): E7 (fall back to E7.F), then E14a, then E13, then the Layer 4 half of administration (E17.4, E17.5, E17.7). Never cut E15 (with E15.6), the money path (E6.3 to E6.5, E6.12), the Layer 3 half of administration (E17.1 to E17.3, E2.7, E17.6) or a runnable `main`.

## Layers
| Layer | You can run | Epics, with folder links | Status |
|---|---|---|---|
| 0 Foundations | repo, contracts, dev stack, CI | E0: [contracts](../../contracts/AGENTS.md), [deploy](../../deploy/AGENTS.md), root | E0.1 to E0.5, E0.8 and E0.9 done; E0.6 and E0.7 still open |
| 1 Market viewer | replayed prices on a chart, no login | E2a dataset-prep (`market-data:dataset-prep/AGENTS.md`), E2 ingestion (`market-data:ingestion/AGENTS.md`), E3 tick-writer (`market-data:tick-writer/AGENTS.md`), E4 market-data-api (`market-data:market-data-api/AGENTS.md`), E11.1 to E11.3 dashboard (`web:dashboard/AGENTS.md`), plus E0.14 to E0.16 (glue) and E2a.8 (probe) | planned 2026-11-10: [Layer 1 plan](../wp/layer-1-plan.md), 30 specs approved by the owner 2026-11-10; E0.14 and E0.16 done 2026-11-13, E0.17 tick validator fix (contracts/v0.4.1, 2026-11-13) (contracts/v0.4.0, market-data and web pinned); E2a.8 and E2a.1 done 2026-11-13 (E2a.8's real run pending the owner), E2a.5 done 2026-11-13, E2a.2, E2a.3 done 2026-11-15, E2a.6 and E2a.7 done 2026-11-16, E2.1 to E2.6 done 2026-11-17 and 2026-11-18, E2a.10 built 2026-11-17 (parallel conversion and the `first-real` runbook command; the owner's real run is next) |
| 2 Live and personal | register, log in, live watchlist | E1 auth (`identity-edge:auth/AGENTS.md`), E12 gateway (`identity-edge:gateway/AGENTS.md`), E5 stream-gateway (`identity-edge:stream-gateway/AGENTS.md`), E4.5, E11.4 to E11.6 | not started |
| **3 Paper trading** | **first complete app: market orders** | E6.1 to E6.7, E8 ledger (`trading:ledger/AGENTS.md`), E11.7, E11.9 | **done 2026-12-13**: E6.1 to E6.7, E8.1 to E8.4, E11.7 and E11.9 merged (E6.6's review follow-ups still have no WP) |
| 3+ Administration (Core, [ADR-018](decisions/ADR-018-admin-in-core.md)) | replay screen, ban and unban, instrument disable | E17.1 to E17.3, E2.7, E17.6 right after Layer 3; E17.4, E17.5, E17.7 with Layer 4 | ADR-018 accepted; E2.7 (with E2.7a, E2.7b) merged 2026-12-13; E17.1 (admin contract) next |
| 4 Limit orders | limit orders filled by the engine | E6.8 to E6.12, E7 order-engine (`trading:order-engine/AGENTS.md`), E11.8 | not started |
| 5 Local Kubernetes | whole app on kind | E14a [deploy](../../deploy/AGENTS.md) | not started |
| Alongside from 3 | the graded deliverables | E15 (`docs/`) | not started |
| Alongside from 3: load test (Core, [ADR-019](decisions/ADR-019-load-test-in-core-extended-on-paper.md)) | measured capacity against the design's numbers | E13.1 (`market-data:ingestion`), E13.2a (`identity-edge:stream-gateway`), E13.2b (`trading:ledger`), E13.2 (`deploy/compose`), E13.3 and E13.4 (`tools/`), E13.5 (`docs/`) | not started; every input merged, can start now |
| Design only ([ADR-019](decisions/ADR-019-load-test-in-core-extended-on-paper.md)) | not built; written up by E15.6 | E9 ml (`market-data:ml/AGENTS.md`), E16, E10 leaderboard (`trading:leaderboard/AGENTS.md`), E11b, E14b | design only |

**Parallel lanes.** Start at once: E0.1, E0.7, E6.3, E7.1. After E0.1: E0.2, E0.3 and E0.5 run in parallel. E0.4 follows E0.3, and E0.8 follows E0.4 and E0.5. Layer 1 has four lanes (E2a, E2, E3, E4 with E11) that meet at E3.6. **Longest chain:** E0.3 → E0.4 → E3.2 → E3.4 → E6.5 → E6.8 → E6.10 → E7.3 → E7.5.

## Now
- [ ] Toolchain on teammates' machines: the owner's machine has .NET 10, Go 1.27, Node 26 (via nvm), make and uv (checked 2026-11-06; [context.md](context.md)).
- [x] Layer 0 is complete (2026-11-10): E0.1 to E0.10, E0.12 and the four domain-repo CI WPs (E0.6-md, E0.6-tr, E0.6-ie, E0.6-web) are Done; E0.11 and release bundles are deferred. Next is the first friction-log triage, then Layer 1.
- [ ] Starter WP specs: E6.3 (done 2026-11-21, with E6.1 ledger schema and E1.1 auth database) and [E7.1](../wp/E7.1.md) are Ready; next E5.4, E3.1, E1.5, E11.5, E3.6 (plus E0.1's remainder).
- [ ] Baseline runs of E6.3 and E7.1 (tag `wp/<ID>-base` first; hidden checks prepared outside the repo). They touch different folders, so they can run in parallel.

## Next
- [ ] Layer 2 auth (critical, unmerged until the owner says): E1.1 merged; E1.1 to E1.5, E12.1, E12.3 and E11.4 merged (2026-11-23); E1.6, E1.7, E12.2, E12.4, E0.18 to E0.20 merged too; auth and the gateway run in compose and are checked end to end ([E0.19](../wp/E0.19.md)); E5.1 to E5.3 (stream gateway: [E5.1](../wp/E5.1.md), [E5.2](../wp/E5.2.md), [E5.3](../wp/E5.3.md)) merged (2026-11-24); the stream gateway runs in compose and is checked end to end ([E0.21](../wp/E0.21.md), 2026-11-29); E5.4 (conflation and slow-consumer rules, E5.5 folded in, [spec](../wp/E5.4.md)) merged 2026-11-29; E11.10 (dashboard through the gateway) and E11.5 (stream client, [spec](../wp/E11.5.md)) merged 2026-11-29; E4.5 (watchlists, [spec](../wp/E4.5.md)) merged 2026-11-29; E11.6 (watchlist screen) and E0.22 merged the same day; E12.5 (real client address, [spec](../wp/E12.5.md)) merged 2026-11-29; E0.23 merged the same day; the money path has started: E6.2 (lazy account, [spec](../wp/E6.2.md)) merged 2026-11-29; E6.4 (idempotency gate, [spec](../wp/E6.4.md)) merged 2026-12-04; E6.5 (market order flow, [spec](../wp/E6.5.md)) merged 2026-12-04 (`d617215`); E6.6 (outbox relay, [spec](../wp/E6.6.md)) merged 2026-12-04 (`fe78a3a`); E6.7 (order queries, [spec](../wp/E6.7.md)) merged 2026-12-10 (`fb26597`); E8.1 (account summary, [spec](../wp/E8.1.md)) merged 2026-12-10 (`afb1cd9`); E8.2 (positions, [spec](../wp/E8.2.md)) merged 2026-12-10 (`2e8dbe6`); E11.7 (order ticket, [spec](../wp/E11.7.md)) merged 2026-12-13 (`46998ea`); E8.3 (realized P&L, [spec](../wp/E8.3.md)) merged 2026-12-13 (`5f6a334`); E8.4 (fill history, [spec](../wp/E8.4.md)) merged 2026-12-13 (`441aab5`); E11.9 (portfolio screen, [spec](../wp/E11.9.md)) merged 2026-12-13 (pp-web `03ce2f1`): **Layer 3 is complete**; next the admin half of Layer 3 ([ADR-018](decisions/ADR-018-admin-in-core.md)): E2.7 merged 2026-12-13 (pp-market-data `3e73a1f`, with E2.7a and E2.7b); E5.6 (order event channel, [spec](../wp/E5.6.md)) merged 2026-12-13 (pp-identity-edge `4b9a0c9`); next E17.1.
- [ ] Layer 1 ([plan](../wp/layer-1-plan.md), [ADR-017](decisions/ADR-017-replay-clock.md) replay clock), all specs approved 2026-11-10: E0.14, E0.16, E2a.8 and E2a.1 done (2026-11-13), E2a.5 done too, next E2a.6, E2a.7 (the owner runs the E2a.8 probe for real and picks plan A to D, which decides E2a.2 to E2a.4), and in parallel E2.1, E3.1 (done 2026-11-19), E3.2 (done 2026-11-20), E3.3 and E4.1 (merged 2026-11-22), E3.4, E3.5, E4.2, E4.3 and E4.4 (merged 2026-11-22), E3.6, E11.1, E11.2, E11.3, E0.15 and E7.1 (merged 2026-11-22); E1.2 and E1.3 built and reviewed on branches, E1.4 in progress. Ends with E3.6 and E0.15 (`make -C deploy up-app`).
- [ ] Friction follow-ups from the first triage (2026-11-10, [friction log](devflow/friction-log.md)):
  - docs: fix the Redis/MinIO rows in the build roadmap and add a grep check to `make docs`;
  - experiments: a standard fresh-context review for every contract WP (try on the next one), and the first E6.3 and E7.1 comparison with this project's own protocol;
  - agent-kit candidates (low urgency, to batch later): check-docs and tags, duplicate ADR numbers, project skills copied for Codex, date-keyed changes, a consistency pass in `/new-project`, no heredocs on Windows.
- [ ] First dev-flow experiments: ECC continuous-learning-v2 on one person's Layer 1 sessions; ponytail off vs full on one non-critical WP ([working modes](devflow/working-modes.md)).
- [ ] Baseline runs: each starter WP once with the baseline agent; fix the spec ambiguities it exposes, then compare.
- [ ] Independent from day one: E6.3 money primitives, E7.1 order book.
- [ ] Deferred from Layer 0 (owner, 2026-11-10): contract release bundles with checksums and the E0.11 compatibility report; revisit when services pin different releases. Service-local conformance WPs come with the adoption of each service.
- [ ] Requirements document into `docs/requirements/` (owner).

## Later
- Ledger follow-up from E8.4's review: E6.5 stamps `filled_at` in whole seconds, so same-second fills list by id, not placement order; stamp in µs or add an ordering column in the next schema WP, together with the covering index `(account_id, filled_at DESC, id DESC)` (E8.4 D4).
- Gateway follow-up from E11.7's review: `DashboardCors` exposes only `X-Request-Id` and `Retry-After`; add `Idempotent-Replayed` before any cross-origin deployment of the dashboard (same-origin today, so it is readable).
- Layers 1 to 5 in order, as above.
- First agent-kit experiment from the [ECC backlog](devflow/ecc-backlog.md) (the first friction-log triage was done on 2026-11-10).

## Done
- [x] `wp` skill and WP template update from the friction triage: Done-WP preflight, `wp <ID> reopen`, "not run" rule, Windows shell notes, infra and contract pitfalls, hidden checks optional: 2026-11-10
- [x] E0.13 pre-commit secret scan in all five repos ([E0.13](../wp/E0.13.md)): acceptance 9/9, 36 tests per repo, 2 high review findings fixed: 2026-11-10
- [x] Layer 0 closed: E0.10 contract pins (`make -C contracts check-pins`), E0.7 open questions, E0.6 umbrella CI and E0.6-md/tr/ie/web domain-repo CI (lint and test, contract pin, secret scan): 2026-11-10
- [x] E0.12: permissions in tokens and operations ([ADR-016](decisions/ADR-016-roles-mapped-to-permissions.md)); contracts/v0.3.0 (git tag): 2026-11-10
- [x] E0.8 end-to-end smoke test: Go module in `tools/e2e-smoke`, ADR-010 notional checks, HTTP client, smoke run that fails at the first missing step; acceptance 5/5, hidden 0/1 pending the owner: 2026-11-10
- [x] E0.5 OpenAPI v0: seven OpenAPI 3.1 files, strict Redocly lint plus structural checks, fresh-context review fixed (3 high); acceptance 5/5, hidden 0/2 pending the owner; released as contracts/v0.2.0 (local tag): 2026-11-06
- [x] GitHub: five private repos moved into the organization paper-trading-platform; team core (write); remotes and repos.json updated: 2026-11-05
- [x] Repo split ([ADR-015](decisions/ADR-015-domain-repos-with-umbrella.md)): pp-platform umbrella plus pp-market-data, pp-trading, pp-identity-edge and pp-web as local repos inside it; `repos.json`, `scripts/repos.mjs`, `make clone, pull, status, lock, checkout-lock, hooks`; per-repo hooks; `/wp` is multi-repo; contracts tagged contracts/v0.1.0 (git tag): 2026-11-05
- [x] E0.1 repo skeleton: root Make targets, tool check and README; acceptance and hidden checks passed: 2026-11-04
- [x] E0.2 tick file format: format and manifest schema, streaming validator, deterministic valid and invalid fixtures; acceptance 4/4 passed, hidden 0/2 pending owner run: 2026-11-05
- [x] E0.3 Kafka event schemas and read-model contracts: closed JSON Schemas, topics and fixtures, published price/bar read models; acceptance 4/4 passed, hidden 0/2 pending owner run: 2026-11-05
- [x] E0.9 separate contracts and service repositories: ADR-014, target release-bundle topology and future conformance policy; acceptance 4/4 passed, hidden 0/1 pending owner review: 2026-11-05
- [x] Layer 0 specs, [ADR-011](decisions/ADR-011-dev-stack-services.md) (Valkey, SeaweedFS, TimescaleDB TSL accepted), [ADR-012](decisions/ADR-012-contract-conventions.md) (decimal strings, JSON events, CSV.gz, account id = user id), the [user guide](../USER-GUIDE.md): 2026-11-04
- [x] Setup review: ECC loop and build modes ([ADR-009](decisions/ADR-009-build-modes.md)), continuous-learning-v2 and ponytail documented, kit copies for Codex (`.agents/skills/`), read-model contradiction resolved ([ADR-008](decisions/ADR-008-published-read-models.md), accepted): 2026-11-04
- [x] Initial setup: constitution, agent docs, ADR-001 to ADR-007, per-folder AGENTS.md and stub Makefiles, agent-kit installed from `marco/main`: 2026-11-03
