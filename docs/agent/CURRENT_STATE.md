# Current state
<!-- agent-kit 1.7: template CURRENT_STATE -->

<!-- The handoff note between sessions. Written by /handoff from what actually happened (commands run, outputs seen), read and re-verified by /resume. Keep it to about 10 lines; it is a snapshot, not a log. "Running" and every other claim about a live system must come from a check run in the session that writes it (say which: "checked via <command>, <date>"). If you didn't check, keep the previous line or write "unverified". Never infer a live setting from code or config defaults. -->
Updated: 2026-12-13 (Fedora machine: E8.3, E8.4, E11.7 merged; E11.9, E2.7 and E5.6 being built in parallel by children; UF-1 by the parent)

- Running: the compose stack on the Fedora machine (`gateway`, `dashboard`, `market-data-api`, `auth`, `stream-gateway` healthy; `ingestion` and `tick-writer` **unhealthy**, not looked into; checked via `docker ps`, 2026-12-08). Not started this session.
- Last verified: 2026-12-13: `make -C trading/ledger test lint` 362 of 362 and `dotnet format` clean on merged pp-trading `main` (`441aab5`, E8.3 and E8.4); `ng test` 332 of 332, lint and build clean on E11.7's branch (tree equal to pp-web `main` `46998ea`); before that, `make -C trading/ledger test lint` gave 243 of 243 on merged `main` (`fe78a3a`, 2026-12-08), then 284 of 284 on merged `main` after the E6.7 squash merge (`fb26597`, 2026-12-10), then 299 of 299 and `dotnet format` clean on merged `main` after the E8.1 squash merge (`afb1cd9`, 2026-12-10), then 314 of 314 and `dotnet format` clean on merged `main` after the E8.2 squash merge (`2e8dbe6`, 2026-12-10).
- In flight (2026-12-13, second parallel round; base tags set, lock `chore(lock): base for E11.9, E2.7, E5.6`):
  - [E11.9](../wp/E11.9.md) portfolio screen: a Sonnet child in `web/` (branch `wp/E11.9-portfolio`);
  - [E2.7](../wp/E2.7.md) ingestion checks the JWT and `replay:control` (UF-5): a Sonnet child in `market-data/` (branch `wp/E2.7-replay-auth`);
  - [E5.6](../wp/E5.6.md) order event channel: a Sonnet child in `identity-edge/` (branch `wp/E5.6-order-events`), treated as critical (identity and tokens);
  - UF-1 (ADR-018, admin into Core): the parent, in the umbrella;
  - children do not merge and do not commit umbrella docs; the parent reviews from a fresh context and merges (E5.6 only with the owner's OK).
- Merged earlier on 2026-12-13: E8.3 (`5f6a334`), E8.4 (`441aab5`), E11.7 (pp-web `46998ea`).
- Owner decisions 2026-12-08 for `docs/roadmap/urgent-fixes.md` (admin moves into Core; the file is still untracked):
  - D1 is (a): market-data-api publishes instrument status on Kafka and the ledger keeps a local copy.
  - D2 is as proposed: a ban does nothing in the ledger at first; `UserBanned` and an account freeze come after Layer 4.
  - D3 is as proposed: UF-1 to UF-5 and the replay part of UF-8 come right after Layer 3; UF-6, UF-7 and the rest of UF-8 come with Layer 4.
  - Write these into the file when UF-1 (ADR-018) starts.
- Half-done / uncommitted:
  - `docs/report/` (the Polish report-fix prompt and PlantUML diagrams) stays uncommitted: the owner's working material.
  - `docs/roadmap/urgent-fixes.md` is not committed yet (see above).
  - WP branches and the `wp/*-base` tags are kept.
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
  - Two machines work in parallel: one folder on one machine at a time, and `make pull` before each WP.
- Next step:
  - E11.9 (portfolio screen: summary, positions, realized P&L, history), the last WP of Layer 3; write its spec first. Its inputs E8.1 to E8.4 are merged.
  - After Layer 3: UF-1 to UF-5 (D3), then Layer 4 (E6.8).
  - E6.6's review follow-ups still have no WP. Two follow-ups from today's reviews are on the ROADMAP "Later": µs `filled_at`, and CORS `Idempotent-Replayed`.
