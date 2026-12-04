# Current state
<!-- agent-kit 1.7: template CURRENT_STATE -->

<!-- The handoff note between sessions. Written by /handoff from what actually happened (commands run, outputs seen), read and re-verified by /resume. Keep it to about 10 lines; it is a snapshot, not a log. "Running" and every other claim about a live system must come from a check run in the session that writes it (say which: "checked via <command>, <date>"). If you didn't check, keep the previous line or write "unverified". Never infer a live setting from code or config defaults. -->
Updated: 2026-12-04

- Running: nothing from this project (checked via `docker ps`, 2026-12-04, no containers).
- Last verified: `make -C trading/ledger test` → 213 of 213 passed, three runs in a row, `dotnet format` clean, on `wp/E6.5-market-order` (2026-12-04). Older per-WP results are in each `docs/wp/<ID>.md` Result.
- Done this session: **E6.4 (idempotency gate) merged** into pp-trading `main` as `dfbfb84` with the owner's OK; umbrella docs `bbe6e7a`. Layers 0 to 2 (market data, replay, auth, gateway, stream, dashboard, watchlists) and E6.1 to E6.4 of the money path are merged; history is in git and the WP Results in `docs/wp/`.
- In flight: **E6.5 (market order flow, critical: money path) is built, reviewed and pushed** on `wp/E6.5-market-order` in pp-trading (not merged: waits for the owner's OK). Result, break-it checks and review findings are in [docs/wp/E6.5.md](../wp/E6.5.md). Umbrella docs (spec Result, `docs/database/` for the new `fills.slippage_bps`) are committed on umbrella `main`.
- Half-done / uncommitted: `.claude/settings.json` in the umbrella is untracked (not created this session; owner to say whether to commit it). WP branches and local `wp/*-base` tags are kept.
- Blocked / needs owner: the E2a.10 real run (`make first-real STEP=check`, then `STEP=instruments`, in `market-data/dataset-prep/`); hidden checks (E0.2, E0.3, E0.5, E0.8, E6.3, E7.1); OleksiiIzv into team core; the requirements document; see also [open-questions.md](open-questions.md) and [manual-tests.md](manual-tests.md).
- Known limits: on one machine every browser shares one auth rate-limit bucket (all clients arrive from the docker bridge address); the ledger has no image or compose service yet, so the gateway's `/health` is 503 by design.
- Gotchas: `make status` reports "behind 0" from stale refs, so `git fetch` (or `make pull`) in a domain repo before merging; on a machine with Go 1.24 use `GOTOOLCHAIN=go1.27.3 GOSUMDB=sum.golang.org make test`; Linux with SELinux needs the `chcon` step in `deploy/compose/README.md`; two machines work in parallel, so one folder on one machine at a time and `make pull` before each WP.
- Next step: the owner decides on merging E6.5 (squash into pp-trading `main`). Then E6.6 (outbox relay; its relay must not use a naive `id > last` cursor, see the E6.5 review), E6.7, E6.8 and E7.2 can start.
