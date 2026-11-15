# Layer 1 plan: Market viewer

Written 2026-11-10 with the owner (the `/plan` skill, adapted: specs live in `docs/wp/<ID>.md`, not in date-keyed change folders, [ADR-001](../agent/decisions/ADR-001-monorepo-and-docs-layout.md)). Live status is in the [roadmap hub](../agent/ROADMAP.md); this file is the plan and the approval record.

## Goal
Replayed prices go from tick files through Kafka into TimescaleDB and Valkey, and onto a chart in the browser, with no login. One command (`make -C deploy up-app`) brings it up. No Layer 1 WP touches a critical area.

## How it will fit together
```mermaid
flowchart LR
  P[probe E2a.8<br/>owner runs it] -.decides plan A-D.-> DP
  DP[dataset-prep<br/>E2a.1 to E2a.7] -->|tick files + instruments.json| FS[(datasets dir<br/>or SeaweedFS)]
  FS --> ING[ingestion<br/>E2.1 to E2.6]
  ING -->|Tick v1| K[(Kafka: ticks)]
  ING -->|bad ticks| DLQ[(ticks.dlq)]
  K --> TW[tick-writer<br/>E3.1 to E3.5]
  TW -->|rows, bars_1m/5m/1d| TS[(TimescaleDB: ticks)]
  TW -->|price:latest:SYM| V[(Valkey)]
  TW -->|bad ticks| DLQ
  FS -->|instruments.json| API
  TS -->|views, reader role| API[market-data-api<br/>E4.1 to E4.4]
  V --> API
  API -->|/api/market-data| WEB[dashboard<br/>E11.1 to E11.3]
```
Datasets are prepared once and never depend on a provider at runtime. Ingestion autostarts a replay from configuration; tick-writer stores every tick once and publishes the bar views and latest prices (ADR-008); the read API and the chart treat the latest tick time as "now" (the replay clock, [ADR-017](../agent/decisions/ADR-017-replay-clock.md)). E3.6 proves the pipeline survives a writer crash; E0.15 wires it all into compose.

## Owner's preferences (2026-11-10)
- Explanation level: brief.
- Technical decisions later in the build: the agent decides and records them in the WP Result.
- Review checkpoints: after each WP (the usual `/wp` flow).
- Mockups: only for E11.3, asked when its spec is approved.

## Decisions taken in planning
| Decision | Choice | Where recorded |
|---|---|---|
| How Layer 1 runs as one app | compose `app` profile; each service's runnable WP adds its Dockerfile (part of E14a.1 to E14a.3 moves forward) | E0.15, E2.6, E3.2, E4.1, E11.1 |
| How a replay starts without a gateway | autostart from env config; the control API is only on the compose network; E2.7 (Layer 2) adds the in-service `replay:control` check | E2.5 |
| Instrument seed crossing from Python to .NET | a new contract, `contracts/instruments/`, released as v0.4.0 | E0.14 |
| Time model | the replay clock: historical timestamps kept; no wall-clock retention or compression by default | [ADR-017](../agent/decisions/ADR-017-replay-clock.md) (Accepted) |
| The owner's probe WP | added as E2a.8, first in lane A; folder `market-data/dataset-prep/probe/`, Python 3.13 | E2a.8 |

## Work packages in order
Four lanes run in parallel after the glue WPs. Approval column: filled in on the owner's word only. The owner approved all 28 rows on 2026-11-10. Specs not approved stay Draft and are not built.

| # | WP | Lane | Folder | Needs | Mode | Critical | Approved |
|---|---|---|---|---|---|---|---|
| 1 | [E0.14](E0.14.md) Instrument seed format and replay-clock wording | glue | `contracts/` | E0.5 | clarify-first | none | approved 2026-11-10 |
| 2 | [E0.16](E0.16.md) Pin market-data and web to v0.4.0 | glue | repo roots | E0.14 | clarify-first | none | approved 2026-11-10 |
| 3 | [E2a.8](E2a.8.md) Data source probe (owner's WP) | A | `dataset-prep/probe/` | none | clarify-first | none | approved 2026-11-10 |
| 4 | [E2a.1](E2a.1.md) Tick file library | A | `dataset-prep/` | E0.2 | auto-TDD | none | approved 2026-11-10 |
| 5 | [E2a.5](E2a.5.md) Synthetic generator ★ | A | `dataset-prep/` | E2a.1 | auto-TDD | none | approved 2026-11-10 |
| 6 | [E2a.6](E2a.6.md) Dataset check CLI | A | `dataset-prep/` | E2a.1 | auto-TDD | none | approved 2026-11-10 |
| 7 | [E2a.7](E2a.7.md) Instrument seed | A | `dataset-prep/` | E2a.1, E0.16 | auto-TDD | none | approved 2026-11-10 |
| 8 | [E2a.2](E2a.2.md) + [E2a.3](E2a.3.md) (plan A) **or** E2a.9 Alpaca adapter (plan B, not specced) **or** [E2a.4](E2a.4.md) (plan C) | A | `dataset-prep/` | E2a.1, the probe report | per spec | none | approved 2026-11-10 |
| 8b | [E2a.10](E2a.10.md) First real dataset: 10 symbols, 12 months (proposed 2026-11-15, **not yet approved**) | A | `dataset-prep/` | E2a.2, E2a.3, E2a.6, E2a.7 | clarify-first | none | waits for the owner |
| 9 | [E2.1](E2.1.md) Tick file reader ★ | B | `ingestion/` | E0.2, E0.16 | auto-TDD | none | approved 2026-11-10 |
| 10 | [E2.2](E2.2.md) Replay scheduler ★ | B | `ingestion/` | E2.1 | auto-TDD | none | approved 2026-11-10 |
| 11 | [E2.3](E2.3.md) Kafka producer wrapper | B | `ingestion/` | E2.1, E0.3, E0.4 | auto-TDD | none | approved 2026-11-10 |
| 12 | [E2.4](E2.4.md) Validation and DLQ | B | `ingestion/` | E2.3 | auto-TDD | none | approved 2026-11-10 |
| 13 | [E2.5](E2.5.md) Replay control API + autostart | B | `ingestion/` | E2.2, E2.3, E2.4 | auto-TDD | none | approved 2026-11-10 |
| 14 | [E2.6](E2.6.md) Health, metrics, image | B | `ingestion/` | E2.5 | clarify-first | none | approved 2026-11-10 |
| 15 | [E3.1](E3.1.md) Timescale schema ★ | C | `tick-writer/` | E0.4, E0.16 | auto-TDD | none | approved 2026-11-10 |
| 16 | [E3.2](E3.2.md) Consumer harness + image | C | `tick-writer/` | E3.1 | auto-TDD | none | approved 2026-11-10 |
| 17 | [E3.3](E3.3.md) Batched inserter ★ | C | `tick-writer/` | E3.1, E3.2 | auto-TDD | none | approved 2026-11-10 |
| 18 | [E3.4](E3.4.md) Latest-price updater | C | `tick-writer/` | E3.2 | auto-TDD | none | approved 2026-11-10 |
| 19 | [E3.5](E3.5.md) Data-quality rules | C | `tick-writer/` | E3.2 | auto-TDD | none | approved 2026-11-10 |
| 20 | [E3.6](E3.6.md) Replay integration test ★ (lanes B and C meet) | C | `tick-writer/` | E2.3, E2.5, E3.3, E3.4 | auto-TDD | none | approved 2026-11-10 |
| 21 | [E4.1](E4.1.md) Instrument search + image | D | `market-data-api/` | E0.14, E0.16, E3.1, E2a.7 | auto-TDD | none | approved 2026-11-10 |
| 22 | [E4.3](E4.3.md) Latest prices | D | `market-data-api/` | E4.1, E3.4 | auto-TDD | none | approved 2026-11-10 |
| 23 | [E4.4](E4.4.md) Bars endpoint ★ | D | `market-data-api/` | E4.1, E3.1, E3.4 | auto-TDD | none | approved 2026-11-10 |
| 24 | [E4.2](E4.2.md) Instrument detail | D | `market-data-api/` | E4.1, E4.3, E4.4 | auto-TDD | none | approved 2026-11-10 |
| 25 | [E11.1](E11.1.md) Dashboard skeleton + image | D | `web/dashboard/` | E0.16 | clarify-first | none | approved 2026-11-10 |
| 26 | [E11.2](E11.2.md) Instrument search UI | D | `web/dashboard/` | E11.1 | clarify-first | none | approved 2026-11-10 |
| 27 | [E11.3](E11.3.md) Price chart ★ | D | `web/dashboard/` | E11.2 (E4.3, E4.4 for the manual check) | clarify-first | none | approved 2026-11-10 |
| 28 | [E0.15](E0.15.md) Layer 1 app profile in compose | glue | `deploy/` | lanes B to D, E2a.5, E2a.7 | clarify-first | none | approved 2026-11-10 |

**Start at once (no unmerged inputs):** E0.14, E2a.8, E2a.1, E2.1, E3.1, E11.1 (E2.1, E3.1 and E11.1 only need E0.16 for their pin, which is a few minutes after E0.14).
**Same folder, one at a time:** each lane is one folder, so WPs inside a lane run in sequence; across lanes they run in parallel.
**Longest chain:** E0.14 → E0.16 → E3.1 → E3.2 → E3.3 → E3.6, then E0.15.

## Assumptions (not decisions; change them by saying so)
- The roadmap's Redis and MinIO mean Valkey and SeaweedFS ([ADR-011](../agent/decisions/ADR-011-dev-stack-services.md)).
- Dataset months and symbols are decided after the real probe run, using its estimate; 30 symbols × 12 months is the placeholder.
- Binance data use in a course project is still the owner's open question; it blocks only the real download (E2a.3), not any build.
- E3.6 drives ingestion as a separate process or image, never by importing its code (ADR-003).
- The root `make up` stays the bare E0.4 stack; `make -C deploy up-app` is the whole Layer 1 app.

## Follow-ups this plan creates (outside Layer 1)
- **E2.7 (Layer 2):** ingestion verifies the JWT and the `replay:control` permission itself (ADR-016 defense in depth). Needs E1.4.
- **E2a.9:** an Alpaca adapter, specced only if the probe report recommends plan B.
- **E14a.1 to E14a.3** shrink: the Dockerfiles exist after Layer 1; E14a only adds Kubernetes manifests.
- The E0.8 smoke test's Layer 1 path (critical path 2 in [testing.md](../agent/testing.md)) can start using `up-app`.

## Autopilot permissions
Without asking, the builder may: create WP branches from base tags, run tests and Docker builds locally, start and stop the local compose stack, commit on WP branches, squash-merge a non-critical WP into its repo's `main` and push once its checks pass and its Result is filled in ([ADR-013](../agent/decisions/ADR-013-agents-commit-merge-push.md)), and push the contract tag `contracts/v0.4.0` after E0.14 merges.
Always the owner: anything a WP marks "owner runs" (the real probe run, real downloads), deleting volumes (`nuke`), deleting remote branches or tags, force-pushes, approving a spec, changing an accepted ADR.

## Review
Approve, edit or drop each WP in the table. On approval the WP's Approved cell gets the date; its Status stays Draft until its inputs are merged, then it becomes Ready with its base tag.

How to build afterwards: `/wp <ID>` one at a time (one session per lane works well), or `/autopilot` for the approved rows in order, with the owner's go.
