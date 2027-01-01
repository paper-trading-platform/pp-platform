# Current state
<!-- agent-kit 1.7: template CURRENT_STATE -->

<!-- The handoff note between sessions. Written by /handoff from what actually happened (commands run, outputs seen), read and re-verified by /resume. Keep it to about 10 lines; it is a snapshot, not a log. "Running" and every other claim about a live system must come from a check run in the session that writes it (say which: "checked via <command>, <date>"). If you didn't check, keep the previous line or write "unverified". Never infer a live setting from code or config defaults. -->
Updated: 2027-01-01 (Fedora machine: sixth round: E17.1a and E17.4 merged; E14a.2 waits for the owner's OK)

- Running: the compose stack on the Fedora machine (`gateway`, `dashboard`, `market-data-api`, `auth`, `stream-gateway` healthy; `ingestion` and `tick-writer` **unhealthy**, not looked into; checked via `docker ps`, 2026-12-08). Not started this session.
- Last verified: 2027-01-01: pp-market-data `20c79ae` market-data-api `make test` 260 passed, lint exit 0 (E17.4); `docs/database/schema.sql` applied to a throwaway TimescaleDB 2.17.2-pg17, exit 0; umbrella `a9fd186` `make -C deploy test-unit` 16 of 16 (host and `apache/kafka:3.9.0`), real-broker create and verify on a throwaway project `ppe17a` (E17.1a); `wp/E14a.2-ledger-image` `03fed2f` ledger `make test` 426 passed, lint exit 0. Earlier, 2026-12-31: pp-trading `3116239` ledger `make test` 402 passed and lint clean with the audit on (E13.2b, after `5a93acd`, the YamlDotNet fix); umbrella `tools/load-rest` `make lint test` ok (E13.4); `wp/E17.3-admin-routes` gateway 315 passed, lint exit 0 (squash-merged unchanged as pp-identity-edge `b2eb9ed`, 2027-01-01). Earlier, 2026-12-30: pp-identity-edge `839c8c4` (E17.2 after `3806ba8`, the advisory fix) auth `make test` 273 passed and gateway 235 passed with the NuGet audit on, both lint clean; pp-web `ea173b5` `ng test` 471 passed, lint and build clean (E17.6); umbrella `tools/sse-swarm` `make test lint` green (E13.3); pp-market-data `4f7290f` market-data-api 195 passed (YamlDotNet fix); `wp/E17.2-ban` auth 273 passed with `NuGetAudit=false`; `chore/nuget-advisories` auth 237 and gateway 235 passed. Earlier, 2026-12-13, each on the merged `main`:
  - contracts `make test` green, 8 APIs (`16e28a5`, E17.1); ingestion `make test lint` green (`114a36b`, E13.1); stream-gateway `make test lint` green (`69510ac`, E13.2a);
  - stream-gateway `make test` green (`4b9a0c9`, E5.6);
  - market-data ingestion and tick-writer `make test lint` green, E3.6 e2e passed in 141.7 s (`ef1d7f2`);
  - pp-web `ng test` 406 of 406 (`03ce2f1`);
  - `make -C trading/ledger test lint` 362 of 362, `dotnet format` clean (`441aab5`).
  - All five repos clean and level with origin (`make status` after `git fetch`).
- In flight:
  - **[E14a.2](../wp/E14a.2.md)** (ledger image; pp-trading `wp/E14a.2-ledger-image`, head `03fed2f`, reviewed and fixed; 426 tests green) waits for your OK (money path by folder; no order, money or outbox code changed).
- Merged 2027-01-01: [E17.1a](../wp/E17.1a.md) (umbrella `a9fd186`: compacted `instrument-status`, set in place on an existing topic, verify checks the exact policy); [E17.4](../wp/E17.4.md) (pp-market-data `20c79ae`: admin disable and enable, the status relay to `instrument-status`; the pin is now contracts v0.6.0).
- Merged 2027-01-01: [E17.3](../wp/E17.3.md) (pp-identity-edge `b2eb9ed`, owner's OK): the Layer 3 half of administration is complete.
- Merged 2026-12-31: [E13.4](../wp/E13.4.md) (umbrella `08064dd`, registered `0e1273c`), the ledger's YamlDotNet fix (pp-trading `5a93acd`), [E13.2b](../wp/E13.2b.md) (pp-trading `3116239`).
- Merged 2026-12-30: [E17.6](../wp/E17.6.md) (pp-web `ea173b5`), [E13.3](../wp/E13.3.md) (umbrella `82f2331`), the NuGet advisory fix (pp-identity-edge `3806ba8`, pp-market-data `4f7290f`), [E17.2](../wp/E17.2.md) (pp-identity-edge `839c8c4`, owner's OK).
- Merged 2026-12-13: E8.3, E8.4, E11.7, E11.9 (**Layer 3 complete**), [ADR-018](decisions/ADR-018-admin-in-core.md) (admin is Core as epic E17, new cut order), E2.7 with E2.7a and E2.7b, [E5.6](../wp/E5.6.md) (pp-identity-edge `4b9a0c9`; `/readyz` 503 when the order channel is down, the owner's choice)., and in the third round [E17.1](../wp/E17.1.md) (umbrella `16e28a5`, tag contracts v0.6.0), [E13.1](../wp/E13.1.md) (pp-market-data `114a36b`), [E13.2a](../wp/E13.2a.md) (pp-identity-edge `69510ac`); ADR-016 amended for `users:manage`.
- [ADR-019](decisions/ADR-019-load-test-in-core-extended-on-paper.md) (2026-12-13): E13 load test is Core; E9, E10, E11b, E14b and E16 are design only, written up by the new E15.6; cut order E7, E14a, E13, then the Layer 4 half of E17.
- Owner decisions D1 to D3 (2026-12-08) are recorded in ADR-018 and in `docs/roadmap/urgent-fixes.md`; D4 (double entry) is still open.
- Half-done / uncommitted:
  - `docs/report/` (the Polish report-fix prompt and PlantUML diagrams) stays uncommitted: the owner's working material.
  - `docs/roadmap/urgent-fixes.md` stays untracked too (the owner's list; UF IDs map to E17 WPs in it).
- Blocked / needs owner:
  - the E2a.10 real run (`make first-real STEP=check`, then `STEP=instruments`, in `market-data/dataset-prep/`);
  - hidden checks (E0.2, E0.3, E0.5, E0.8, E6.3, E6.6, E6.7, E7.1);
  - OleksiiIzv into team core;
  - the requirements document;
  - see also [open-questions.md](open-questions.md) and [manual-tests.md](manual-tests.md).
- Known limits:
  - On one machine, every browser shares one auth rate-limit bucket.
  - The ledger has no image or compose service yet, so the gateway's `/health` is 503 by design.
- Gotchas:
  - `make status` reports "behind 0" from stale refs: run `git fetch` (or `make pull`) first.
  - On a machine with Go 1.24, use `GOTOOLCHAIN=go1.27.3 GOSUMDB=sum.golang.org make test`.
  - Linux with SELinux needs the `chcon` step in `deploy/compose/README.md`.
  - **On the Fedora machine the ledger needs .NET SDK 10.0.403 from `~/.dotnet`.** dnf's SDK is 10.0.108, which is too old. Run `export DOTNET_ROOT=$HOME/.dotnet PATH=$HOME/.dotnet:$PATH` before `make -C trading/ledger test`.
  - Build output in `trading/ledger/{src,tests}/*/{bin,obj}` was once owned by root; `chown` it back if `dotnet` says "access denied".
  - On the Fedora machine the dashboard's tests were run in Docker (`node:26` image; the machine's own Node is 22): `docker run --rm -u $(id -u):$(id -g) -v "$PWD":/w:z -w /w node:26 npx ng test --watch=false` from `web/dashboard/`.
  - Two machines work in parallel: one folder on one machine at a time, and `make pull` before each WP.
- Next step:
  - After E14a.2 and E17.4: [E0.24](../roadmap/build-roadmap.md) (the ledger in compose, Kafka for market-data-api): without it the orders load script (E13.4) and the ledger metrics (E13.2b) cannot be measured on the dev stack.
  - Then E13.2 (Prometheus and Grafana; scrape ingestion 9101, tick-writer 9102, stream gateway 9103, ledger 9104) and E13.5 (the capacity report: rerun the swarm with the ramp/hold split, run both k6 scripts).
  - Admin with Layer 4: E17.5 (the ledger refuses disabled instruments; needs E17.4), E17.7 (the screens; needs E17.4).
  - Running on this machine (checked via `docker ps`, 2026-12-31): the compose stack from 2026-11-29, back up after a reboot; ingestion and tick-writer unhealthy (old images, before E2.7). Nothing here started or touched it.
  - Gotchas seen: .NET build output owned by root again (fix: `docker run --rm -v "$PWD":/w:z alpine chown -R $(id -u):$(id -g) /w/...`); with two .NET suites at once the inotify limit (128) is reached; set `DOTNET_USE_POLLING_FILE_WATCHER=1`.
  - No WP yet: E6.6's review follow-ups; the ROADMAP "Later" has µs `filled_at` and CORS `Idempotent-Replayed`.
