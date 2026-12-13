# Current state
<!-- agent-kit 1.7: template CURRENT_STATE -->

<!-- The handoff note between sessions. Written by /handoff from what actually happened (commands run, outputs seen), read and re-verified by /resume. Keep it to about 10 lines; it is a snapshot, not a log. "Running" and every other claim about a live system must come from a check run in the session that writes it (say which: "checked via <command>, <date>"). If you didn't check, keep the previous line or write "unverified". Never infer a live setting from code or config defaults. -->
Updated: 2026-12-13 (Fedora machine: Layer 3 complete; ADR-018, E2.7 and E5.6 merged; ADR-019 scope change; next E17.1 and E13)

- Running: the compose stack on the Fedora machine (`gateway`, `dashboard`, `market-data-api`, `auth`, `stream-gateway` healthy; `ingestion` and `tick-writer` **unhealthy**, not looked into; checked via `docker ps`, 2026-12-08). Not started this session.
- Last verified: 2026-12-13, each on the merged `main`:
  - stream-gateway `make test` green (`4b9a0c9`, E5.6);
  - market-data ingestion and tick-writer `make test lint` green, E3.6 e2e passed in 141.7 s (`ef1d7f2`);
  - pp-web `ng test` 406 of 406 (`03ce2f1`);
  - `make -C trading/ledger test lint` 362 of 362, `dotnet format` clean (`441aab5`).
  - All five repos clean and level with origin (`make status` after `git fetch`).
- In flight: nothing. Branches `wp/*` and the `wp/*-base` tags are kept.
- Merged 2026-12-13: E8.3, E8.4, E11.7, E11.9 (**Layer 3 complete**), [ADR-018](decisions/ADR-018-admin-in-core.md) (admin is Core as epic E17, new cut order), E2.7 with E2.7a and E2.7b, [E5.6](../wp/E5.6.md) (pp-identity-edge `4b9a0c9`; `/readyz` 503 when the order channel is down, the owner's choice).
- [ADR-019](decisions/ADR-019-load-test-in-core-extended-on-paper.md) (2026-12-13, uncommitted): E13 load test is Core; E9, E10, E11b, E14b and E16 are design only, written up by the new E15.6; cut order E7, E14a, E13, then the Layer 4 half of E17.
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
  - Write and build **E17.1** (the admin contract in `contracts/`: admin user list, ban and unban, instrument disable and enable, the instrument-status event; `users:manage` and `instruments:manage` issued). It is its own WP and blocks the rest.
  - Then in parallel: E17.2 (auth: ban and unban) and E17.3 (gateway routes), both critical, and E17.6 (the replay screen in web).
  - Can run in parallel now: the load test, E13 ([ADR-019](decisions/ADR-019-load-test-in-core-extended-on-paper.md), Core since 2026-12-13; every input merged). Start with E13.3 (SSE swarm, a new tools/sse-swarm/ folder) and E13.1 (load mode in ingestion); no specs yet.
  - Not run on this machine: `make -C deploy test-app` with the new ingestion image (E2.7a's check against a running stack).
  - No WP yet: E6.6's review follow-ups; the ROADMAP "Later" has µs `filled_at` and CORS `Idempotent-Replayed`.
