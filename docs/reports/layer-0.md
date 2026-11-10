# Layer 0 report: Foundations
Written 2026-11-10 for the developer (Marco). Layer 0 ran 2026-11-03 to 2026-11-10. Live state is always in [CURRENT_STATE](../agent/CURRENT_STATE.md); this file is the look back. One report per layer, in this folder.

## 1. The goal, and what we got
Initial goal ([roadmap](../agent/ROADMAP.md), [build roadmap, E0](../roadmap/build-roadmap.md)): **freeze the boundaries early** (contracts first), so services can be built in parallel by different agents; have a repo skeleton, a dev stack that really comes up, and CI.

| Goal | Result |
|---|---|
| One working entry point on every machine | **Met.** `make help/test/lint/up/docs/hooks/status` ([E0.1](../wp/E0.1.md)). |
| Contracts frozen: ticks, events, HTTP APIs | **Met, and more.** Tick file format, 5 Kafka topics with JSON Schemas, 6 OpenAPI files plus a shared `common`, a permissions model. Tagged `contracts/v0.1.0`, `v0.2.0`, `v0.3.0` (all pushed). |
| Dev stack that is really healthy | **Met.** Kafka, 2 Postgres, TimescaleDB, Valkey, SeaweedFS; `make up` in 44 s cold (images cached), 15 checks, data survives restarts. |
| CI | **Met in all 5 repos**: lint and test, contract-pin check and secret scan. |
| Decisions written down | **Met.** 16 ADRs written (ADR-001 to 016), [open questions](../agent/open-questions.md) with defaults. |
| Critical path checkable end to end | **Met as a stub**: [E0.8](../wp/E0.8.md) fails clearly at the first missing step until Layer 3. |

## 2. Work packages
| WP | Wanted | Got (commit or note) |
|---|---|---|
| [E0.1](../wp/E0.1.md) skeleton | root commands, folders, hooks | Done, 7/7 (`cdd7f02`); a Cursor run. |
| [E0.2](../wp/E0.2.md) tick format | one machine-checked tick file spec | Done 4/4 (`c8799fe`); validator rejects 11 broken datasets. Landed on `main` without the flow, closed out later (friction entry). |
| [E0.3](../wp/E0.3.md) event schemas | topics, keys, partitions, schemas, read models | Done 4/4 (`583c209`); a fresh review found a real hole (`OrderOpened` accepted market orders), fixed. |
| [E0.4](../wp/E0.4.md) compose stack | `make up` starts everything, really healthy | Done 6/6 (`d90a4ed`). Acceptance 4 found a real bug: Kafka's volume was mounted where Kafka does not write, so topics were lost on every `down`. |
| [E0.5](../wp/E0.5.md) OpenAPI v0 | every HTTP API in OpenAPI 3.1 | Done 5/5 (`75203be`); the review found 3 high issues (internal ledger API reachable through the gateway, idempotency key not per account, register leaked whether an email exists). |
| [E0.6](../wp/E0.6.md) CI (umbrella) | build, test, lint per folder | Done (5 workflows). Its `docs` job was red on every run until fixed in closeout (private repos). |
| [E0.6-md/tr/ie/web](../wp/E0.6-md.md) | the same for the 4 domain repos | Done 8/8 pilot, 7/7 each for the rest. The pilot found a token problem (403 until the token's permissions were fixed). |
| [E0.7](../wp/E0.7.md) undecided topics | open questions with defaults | Done (`13d6f86`); 20 rows, defaults labelled documented, proposed or none yet. |
| [E0.8](../wp/E0.8.md) smoke test | critical path as a script | Done 5/5 (`7489ad2`); Go, integer money checks (ADR-010). |
| [E0.9](../wp/E0.9.md) repo strategy | decide the contract release model | Done (`e194f8c`); ADR-014, later superseded by ADR-015. |
| [E0.10](../wp/E0.10.md) contract pins | was: release bundles | **Cut down** to a pin checker (`6e88176`): the tag is the release. Bundles and E0.11 deferred. |
| [E0.12](../wp/E0.12.md) permissions | not in the original plan | Done 6/6 (`f909b18`); roles map to permissions in the contracts (ADR-016, `contracts/v0.3.0`). |
| [E0.13](../wp/E0.13.md) secret scan | not in the original plan | Done 9/9 (`0f241b5` and 4 more); a private key had been pushed once. A review found 2 bypasses, fixed. |

## 3. Planned vs actual
- **Added:** E0.12, E0.13, the four domain CI WPs, ADR-011 to 016.
- **Changed:** one repo became five (umbrella plus 4 domain repos, ADR-015). E0.10 shrank from "publish bundles" to "pin and check"; the owner judged bundles too heavy with no service built yet.
- **Deferred:** bundles with checksums, E0.11 (compatibility report). Hidden checks and a project-scoped `GH_TOKEN` for agents are optional, not blockers.
- **Flow:** the `/wp` flow (branch, checks, review, Result, state) is the standard way now; E0.2 skipped it, landed on `main` and was closed out afterwards.

## 4. Important notes
- **Reviews paid off.** Fresh-context reviews found real problems in E0.3, E0.5, E0.8 (none), E0.13 (2 bypasses). Acceptance checks alone missed them.
- **"Green" is not "works".** E0.4's `make test` was green with an empty Kafka volume; only a write-restart-read check showed it.
- **Windows:** Git Bash converts container paths; setting `MSYS_NO_PATHCONV` globally breaks `make test`. See [context](../agent/context.md) gotchas.
- **Private repos:** CI sees only its own repo. Links into domain repos in docs must be written `repo-name:path`. The pin job needs the `CONTRACTS_READ_TOKEN` secret (expires **2027-02-08**).
- **Money rule** (ADR-010) is already enforced in the smoke test; the real enforcement is E6.3.
- **Secret scan** is a safety net, not a wall: `--no-verify` bypasses it; CI gitleaks is the backstop ([hooks README](../../.githooks/README.md)).

## 5. Debt and open items
- `actionlint` was never run (the classifier blocked it). E0.4 is unverified on any machine but the owner's.
- Owner side: hidden checks pending for E0.2, E0.3, E0.5, E0.6, E0.8, E0.12 (optional by decision); requirements document not added; the OleksiiIzv team-core invitation; the token expiry.
- Leftovers: remote branches `wp/E0.6-*-accept-*` (deleting needs the owner's OK), local `wp/*` branches and tags, an untracked `.claude/settings.json` nobody here created.
- [Friction log](../agent/devflow/friction-log.md): triaged on 2026-11-10; the follow-ups (the `wp` skill and template update, the Redis/MinIO wording in the build roadmap) are in the ROADMAP "Next" list.

## 6. What Layer 1 inherits
Frozen contracts v0.3.0 ([contracts README](../../contracts/README.md)), a stack that comes up and persists ([deploy](../../deploy/compose/README.md)), CI and a secret scan in every repo, `check-pins`, a smoke test that waits for Layer 3, and [open questions](../agent/open-questions.md) to settle (dataset months and symbols first, for E2a).
