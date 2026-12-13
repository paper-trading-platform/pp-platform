# ADR-019: The load test is Core; the other Extended epics stay on paper
<!-- agent-kit 1.7: template adr -->

Status: Accepted (owner, 2026-12-13) · Date: 2026-12-13

## Context
The build roadmap lists six Extended epics, to start only after Layer 5: E9 (ML helper), E13 (load test and metrics), E16 (hardening), E10 (leaderboard), E11b (dashboard extras) and E14b (GCP deployment). On 2026-12-13 Layer 3 was complete, about 70% of Core was done, and the rest of Core (the admin epic, limit orders, local Kubernetes, the written deliverable) was the hardest part of the plan.

The owner said:
- most of Extended will not be built: the final report gets a separate section on how the system could be extended;
- the load test is a good part of the hand-in.

Every input of E13 is already merged: E2.3 and E2.6 (ingestion), E3.2 (tick-writer), E4.4 (bars), E5.3 to E5.5 (stream hub, slow-consumer rules) and E6.5 (market orders). Ingestion and tick-writer already serve Prometheus `/metrics`, including the tick-writer's consumer lag.

## Options considered
| Option | Pros | Cons |
|---|---|---|
| **E13 into Core, the other five Extended epics design-only with a report chapter (E15.6)** | measured capacity numbers for the report; E13 can start now in parallel with E17; the report still shows the extensions were designed | adds about 7 WPs to Core |
| Keep all of Extended optional after Layer 5 | no change | after Layer 5 there is likely no time left, so nothing of it lands, and nothing says the report covers it |
| Build more of Extended (E16 or E10 as well) | more features | competes with Layer 4 and E14a, which are already the riskiest Core work |

## Decision
1. **E13 is Core.** It runs alongside Layers 3 to 5, like E15, and may start now.
2. **E13.2 is split so each WP has one folder** (the roadmap's "every service exposes metrics" crossed folders):
   - E13.2a: stream-gateway `/metrics` (open connections, events sent, slow-consumer drops);
   - E13.2b: ledger `/metrics` (order latency from request to fill, as a histogram);
   - E13.2: a compose profile with Prometheus and Grafana and one dashboard (ingest rate, consumer lag, stream connections, order latency), in `deploy/compose/`.

   Ingestion and tick-writer already have the metrics the dashboard needs. Auth, the gateway and market-data-api get no metrics in E13.
3. **Folders are fixed to today's layout:**
   - E13.1 in `market-data/ingestion/`;
   - E13.3 in a new tools/sse-swarm/ folder and E13.4 in a new tools/load-rest/ folder, tool folders in the umbrella like `tools/e2e-smoke/`;
   - E13.5 in `docs/`.
4. **Grafana and k6 run as unmodified container images in a dev-only compose profile.** Both are AGPL-3.0. Nothing links them into a service and nothing ships them, so the permissive-only rule for dependencies is not affected. The client libraries the services link (`prometheus/client_golang`, Apache-2.0; a .NET Prometheus client, MIT or Apache-2.0) are permissive. If the owner or the course rejects AGPL tools even as images, E13.4 falls back to vegeta (MIT) and E13.2 to Prometheus's own UI.
5. **E9, E10, E11b, E14b and E16 are design-only.** Their WP tables stay in the build roadmap as the design. A new WP, **E15.6 "Extensions chapter"**, writes them up for the final document from those tables and their ADRs: what each adds, how it fits the architecture, what it would cost. E15.5 (the final document) includes it.
6. **Cut order.** If time runs short:
   1. E7 (fall back to E7.F);
   2. E14a;
   3. E13;
   4. the Layer 4 half of E17 (E17.4, E17.5, E17.7).

   Never cut: E15 (with E15.6), the money path (E6.3 to E6.5, E6.12), the Layer 3 half of E17 (E17.1 to E17.3, E2.7, E17.6), a runnable `main`. The design-only epics are no longer in the cut order, because they are not built.

## Consequences
- **The build roadmap changes:**
  - E13 moves from the Extended section to the Core sections, split as above;
  - E15 gains E15.6;
  - the Extended section becomes "Design only".
- **`CONSTITUTION.md` and `ROADMAP.md` state the new cut order and scope.**
- **`product.md`** says the GCP deployment is described, not built.
- **Core grows** from 104 to 112 WPs in the roadmap count (E13 with the split, plus E15.6).
- **Not changed by this ADR:** the domain repos' folder docs that call E9 and E10 "Extended" (`market-data/ml/AGENTS.md`, `trading/leaderboard/AGENTS.md`). They are still true: those folders stay skeletons.
- **Not verified:** whether the course requirements ask for a load test or for any Extended feature. The requirements document is not in the repo yet.
