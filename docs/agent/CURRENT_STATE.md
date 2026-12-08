# Current state
<!-- agent-kit 1.7: template CURRENT_STATE -->

<!-- The handoff note between sessions. Written by /handoff from what actually happened (commands run, outputs seen), read and re-verified by /resume. Keep it to about 10 lines; it is a snapshot, not a log. "Running" and every other claim about a live system must come from a check run in the session that writes it (say which: "checked via <command>, <date>"). If you didn't check, keep the previous line or write "unverified". Never infer a live setting from code or config defaults. -->
Updated: 2026-12-08

- Running: nothing from this project; Docker Desktop is not running (checked via `docker ps`, 2026-12-08: engine pipe not found).
- Last verified: `make -C trading/ledger test` → 242 of 242 on the E6.6 branch after the review fixes (2026-12-04), `dotnet format` clean; then one settings case was added and only the 27 relay tests re-run (green). **Unverified on merged `main` (`fe78a3a`):** the 2026-12-08 run gave 98 passed, 145 failed because Docker was down (Testcontainers cannot start); re-run with Docker up. Older results are in each `docs/wp/<ID>.md` Result.
- Done this session: **E6.5 (market order flow)** merged as `d617215` and **E6.6 (outbox relay)** merged as `fe78a3a` into pp-trading `main`, both with the owner's OK; umbrella docs up to `7853a48`, all pushed. Layers 0 to 2 and E6.1 to E6.6 of the money path are merged.
- In flight: none. E6.6 Result and review findings: [docs/wp/E6.6.md](../wp/E6.6.md).
- Half-done / uncommitted: `.claude/settings.json` in the umbrella is untracked (not created this session; owner to say whether to commit it). WP branches and local `wp/*-base` tags are kept.
- Blocked / needs owner: the E2a.10 real run (`make first-real STEP=check`, then `STEP=instruments`, in `market-data/dataset-prep/`); hidden checks (E0.2, E0.3, E0.5, E0.8, E6.3, E6.6, E7.1); OleksiiIzv into team core; the requirements document; see also [open-questions.md](open-questions.md) and [manual-tests.md](manual-tests.md).
- Known limits: on one machine every browser shares one auth rate-limit bucket (all clients arrive from the docker bridge address); the ledger has no image or compose service yet, so the gateway's `/health` is 503 by design.
- Gotchas: `make status` reports "behind 0" from stale refs, so `git fetch` (or `make pull`) in a domain repo before merging; on a machine with Go 1.24 use `GOTOOLCHAIN=go1.27.3 GOSUMDB=sum.golang.org make test`; Linux with SELinux needs the `chcon` step in `deploy/compose/README.md`; two machines work in parallel, so one folder on one machine at a time and `make pull` before each WP.
- Next step: start Docker Desktop and re-run `make -C trading/ledger test` on `main`; then pick E6.7 (order queries), E6.8 (limit order) or write the E7.2 spec. E6.6 review follow-ups (lock lost mid-round, fatal producer recovery, batch send throughput) are listed in its Result and have no WP yet.
