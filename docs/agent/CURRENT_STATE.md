# Current state
<!-- agent-kit 1.7: template CURRENT_STATE -->

<!-- The handoff note between sessions. Written by /handoff from what actually happened (commands run, outputs seen), read and re-verified by /resume. Keep it to about 10 lines; it is a snapshot, not a log. "Running" and every other claim about a live system must come from a check run in the session that writes it (say which: "checked via <command>, <date>"). If you didn't check, keep the previous line or write "unverified". Never infer a live setting from code or config defaults. -->
Updated: 2027-01-02 (Windows machine: E12.6 merged, E0.24 built and waiting for the merge; lines dated 2027-01-01 are from the Fedora machine)

- Running on the Windows machine: the whole compose stack with the ledger, from the branch `wp/E0.24-compose-ledger` (`test-app` green, 2027-01-02). Stop it with `make -C deploy down` **from that branch**: `main`'s compose files do not know the ledger yet.
- Running on the Fedora machine: the owner's compose stack from 2026-11-29 (`gateway`, `dashboard`, `market-data-api`, `auth`, `stream-gateway` healthy; `ingestion` and `tick-writer` **unhealthy**, old images from before E2.7, not looked into); checked via `docker ps`, 2027-01-01. Not started, stopped or changed this session; every throwaway stack and container used for checks is removed.
- Last verified, 2027-01-01, each on the merged `main`:
  - pp-market-data `20c79ae`: market-data-api `make test` 260 passed, lint exit 0 (E17.4).
  - pp-trading `8168c2b`: ledger `make test` 426 passed, lint exit 0 (run on the branch head `03fed2f`, merged unchanged); `docker build` from `main` exit 0, `migrate` and `healthcheck` modes smoke-checked (E14a.2).
  - umbrella `a9fd186`: `make -C deploy test-unit` 16 of 16 (host and `apache/kafka:3.9.0`); create and verify against a real broker on the throwaway project `ppe17a` (E17.1a).
  - `docs/database/schema.sql` (regenerated) applied to a throwaway `timescale/timescaledb:2.17.2-pg17`, exit 0.
  - pp-identity-edge `b2eb9ed`: gateway 315 passed on the branch head, merged unchanged (E17.3). Older runs are in each WP's Result.
  - `make status`: all five repos on `main`, level with origin; the umbrella is dirty only by the owner's files below.
- In flight: [E0.24](../wp/E0.24.md), built on `wp/E0.24-compose-ledger` (head `f22caff`, 10 of 10 checks, review findings fixed, E0.8 smoke test 7 of 7, buy and sell checked in the browser); waiting for the owner's review and merge. Merged 2027-01-02 with the owner's OK: [E12.6](../wp/E12.6.md) (pp-identity-edge `362d8e8`; gateway `make test` on the merged `main`: 322 passed). `/health` is 200 on a real stack (checked with E0.24).
- Merged this session: [E17.3](../wp/E17.3.md) (pp-identity-edge `b2eb9ed`, owner's OK; the Layer 3 half of admin is complete), [E17.1a](../wp/E17.1a.md) (umbrella `a9fd186`), [E17.4](../wp/E17.4.md) (pp-market-data `20c79ae`; pin now contracts v0.6.0), [E14a.2](../wp/E14a.2.md) (pp-trading `8168c2b`, owner's OK). Each was reviewed from a fresh context, and the findings were fixed and recorded in its Result.
- Half-done / uncommitted: `docs/report/` and `docs/roadmap/urgent-fixes.md` are the owner's working files and stay uncommitted on purpose.
- Blocked / needs owner: the E2a.10 real run (`make first-real STEP=check`, then `STEP=instruments`, in `market-data/dataset-prep/`); hidden checks (E0.2, E0.3, E0.5, E0.8, E6.3, E6.6, E6.7, E7.1); OleksiiIzv into team core; the requirements document; decision D4 (double entry, ADR-018). See [open-questions.md](open-questions.md) and [manual-tests.md](manual-tests.md).
- Known limits:
  - On one machine, every browser shares one auth rate-limit bucket.
  - The ledger has an image (E14a.2) but no compose service yet, so the gateway's `/health` is 503, and market-data-api in compose has no Kafka address, so its status relay is off (changes wait in the table).
  - An instrument disabled only by the seed file has no `instrument-status` event (market-data-api README; E17.5 must allow for it).
- Gotchas:
  - `make status` reports "behind 0" from stale refs: run `git fetch` (or `make pull`) first.
  - `make lock` records each repo's *checked-out* HEAD: with a WP branch checked out, set that line back to `main` before committing.
  - .NET on this machine: `export DOTNET_ROOT=$HOME/.dotnet PATH=$HOME/.dotnet:$PATH` (dnf's SDK 10.0.108 is too old); add `DOTNET_USE_POLLING_FILE_WATCHER=1` when two suites run at once (inotify limit 128); root-owned `bin`/`obj`: `docker run --rm -v "$PWD":/w:z alpine sh -c "find /w -maxdepth 4 \( -name obj -o -name bin \) -type d -exec chown -R $(id -u):$(id -g) {} +"`.
  - Dashboard tests run in Docker (`node:26`; the machine's Node is 22): `docker run --rm -u $(id -u):$(id -g) -v "$PWD":/w:z -w /w node:26 npx ng test --watch=false` from `web/dashboard/`.
  - Go 1.24 machines: `GOTOOLCHAIN=go1.27.3 GOSUMDB=sum.golang.org make test`.
  - SELinux: repo files mounted into a throwaway compose project need the `chcon` step in `deploy/compose/README.md`, or labelled copies in a temp folder.
  - EF's retry strategy wraps a transient Npgsql error in `InvalidOperationException` ("likely due to a transient failure"): catch that too when mapping database failures to a 500 problem.
  - Throwaway compose checks: always `docker compose -p <own name>` with no host ports; the owner's stack is project `compose`.
  - Two machines work in parallel: one folder on one machine at a time, and `make pull` before each WP.
- Next step: the owner reviews and merges **E0.24** ([spec](../wp/E0.24.md); ledger in compose: `ledger-migrate` and `ledger` from the E14a.2 image, pg-ledger, Valkey, Kafka, market-data-api wired, the gateway's `ledger` cluster answering, Kafka for market-data-api's relay, `checks/app.sh` placing one market order through the gateway). E17.5 (the ledger refuses disabled instruments) and E17.7 (the admin screens) can be built alongside it; after E0.24 come E13.2 (Prometheus and Grafana: scrape 9101, 9102, 9103, 9104) and E13.5 (the capacity report). No WP yet: E6.6's review follow-ups; ROADMAP "Later" has µs `filled_at` and CORS `Idempotent-Replayed`.
