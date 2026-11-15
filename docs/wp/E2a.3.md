# WP E2a.3: Download script
Epic E2a, layer 1, size S, type infra
Status: Draft, approved by the owner 2026-11-10. Built only if the E2a.8 report recommends plan A (or plan C with a bulk file source).
Base tag: `wp/E2a.3-base` (set when E2a.1 and E2a.8 are merged and the plan is picked)
Critical area: none
Build mode: clarify-first (default for `infra`)

## Goal
A resumable downloader for the chosen plan's monthly (or daily) files that verifies checksums and prints a clear message when the host is unreachable. A person runs it; the agent only builds and tests it offline.

## Domain
`market-data/dataset-prep/` (excluding `probe/`).

## Inputs
- E2a.1. E2a.8's real report (URLs that worked, observed speed, the download estimate).
- Open question "which months and symbols does the demo replay?" ([open-questions.md](../agent/open-questions.md)): answered by the owner before this WP starts, using the probe's estimate. Decided 2026-11-15: the 10 symbols and the 12 months 2025-11 to 2026-10 in [E2a.10](E2a.10.md); the script itself takes any list.
- Open question "may Binance data be used in a course project?": answered by the owner before the real run (not before the build).

## What to build
1. `dataset-prep download --plan A --symbols ... --from 2025-01 --to 2025-12 --dest <dir> [--max-gb N]`:
   - fetches each archive and its `.CHECKSUM`, verifies SHA-256, keeps a `.part` file and resumes with HTTP `Range`;
   - skips files already present and verified; re-downloads a file whose checksum fails, at most 3 times;
   - at least 1 second between requests to a host, a 20-second connect timeout, backoff on 429 and 5xx, a generic `User-Agent`;
   - `--dry-run`: for every file it would fetch, one `HEAD` request for the size, then prints files, requests and total bytes and downloads nothing; prefers the monthly archives (`.../monthly/aggTrades/<SYMBOL>/<SYMBOL>-aggTrades-YYYY-MM.zip`) when `--from` and `--to` are months, and says so if a month has no archive;
   - unreachable host: one clear line (host, error, "run this on your own machine") and exit 2.
2. A summary at the end: files fetched, skipped, failed, bytes, time.

## Out of scope
Converting (E2a.2). Running the real download (the owner does).

## Acceptance checks
All commands run in `market-data/dataset-prep/`.

| # | Command | Expected |
|---|---|---|
| 1 | `make test` | green; tests against a local fake HTTP server (stdlib `http.server` in a thread): `--dry-run` sums `Content-Length` without downloading, resume after a cut connection gives a correct file, a wrong checksum is retried then reported, an existing verified file is skipped, an unreachable host exits 2 with the message, `--max-gb` stops the run |
| 2 | `make lint` | clean |
| 3 | `git -C .. diff --stat wp/E2a.3-base -- . ':!dataset-prep'` | empty |

## Hidden checks
The real download of one month for 2 symbols on the owner's machine.

## Constraints
- No secrets needed (plan A is public). If plan C needs a key, environment only.
- Downloads go to a gitignored folder; nothing large is committed.
- Stay inside the domain folder (diff rule as in the template).

## Pitfalls from the design
- An agent never runs the real download (dataset-prep AGENTS.md). The Result says "real download: not run" until the owner does it.
- A host that returns an HTML error page with 200 is not a file: verify the checksum before calling it done.

## Result
<!-- Filled in when the WP is merged. -->
