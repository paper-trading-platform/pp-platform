# WP E2a.3: Download script
Epic E2a, layer 1, size S, type infra
Status: Done (2026-11-15; the real download and the hidden check are the owner's)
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
Merged 2026-11-15 into pp-market-data `main` as `d86407e` (squash, pushed; `ci`, `secrets` and `contracts-pin` green). Branch `wp/E2a.3-download` kept. Built on the Windows machine. **The real download has not been run** (the owner runs it).
- Checks 3 of 3: (1) `make test`: 307 tests pass (and the probe's 52), 54 of them for the downloader, against a local fake HTTP server (stdlib `http.server` in a thread, loopback only): a download with layout and checksum sidecars; skip of a verified file and re-fetch of a damaged one; resume after a cut connection (a `Range` request from the cut offset); a server that ignores `Range` (the file restarts, never appends); a partial file from an earlier run is resumed; a complete `.part` is verified and renamed without a download (416); a wrong body retried then accepted, and one that never matches is reported failed after 3 downloads with nothing left behind; an unusable checksum file; a month that is not published (404) reported as missing; an unreachable host exits 2 with one line; 429 and 5xx retried with a backoff and `Retry-After` honoured; one second between requests (fake clock) and a generic User-Agent; `--dry-run` sums `Content-Length` with HEAD only; `--max-gb`; refusing to start without enough disk; bad arguments; (2) `make lint` clean (ruff, format, strict mypy, and the probe's); (3) diff outside `dataset-prep/` empty.
- **Real-host dry run (agent, HEAD requests only, nothing downloaded, nothing created):** `dataset-prep download --symbols <the 10> --from 2025-11 --to 2026-10 --dry-run` reported 120 files, none missing, **17,262,674,968 bytes (17.26 GB)**, 120 HEAD requests, free disk 106.89 GB; per symbol: BTCUSDT 5.57 GB, ETHUSDT 5.15, BNBUSDT 1.77, SOLUSDT 1.35, XRPUSDT 1.23, DOGEUSDT 0.84, TRXUSDT 0.37, LINKUSDT 0.34, ADAUSDT 0.32, AVAXUSDT 0.31. This confirms that Binance publishes monthly `aggTrades` archives for all of them, and replaces the probe report's 150 GB figure.
- Review (fresh context, subagent): critical none, high none. Medium, all fixed with tests: (a) a stalled read of the checksum body crashed the whole run with a traceback; (b) a body that trickles one byte at a time never timed out (the 20 s timeout is per socket operation): a body below 16 KB/s over 60 s is now treated as a cut and resumed (reads use `read1` in 64 KB chunks so the rate is seen); (c) a full disk or a locked file was treated as a cut connection and retried against the host: a local write error now stops the run with `cannot write to disk` and keeps the partial file; (d) no circuit breaker: three failed files in a row, or any 403 or 418, now stop the run with a message (finished files are kept, rerun later), and `Retry-After` (up to 2 minutes) is honoured; (e) a `HEAD` without a size counted as 0 bytes: it is now `size unknown` (the dry run exits 1) and `--max-gb` is also checked after each file. Low, fixed: the real host's one-second floor holds for any case, port or userinfo of the host name; the base URL must be http or https; redirects to another host or scheme are not followed; Ctrl+C ends with a summary and keeps the `.part`; more than 5000 files in one command is refused; the plan says when it is hashing files already here. Low, not fixed: the one-second gap is measured from the start of the previous request (fine for a serial client); a short body with no `Content-Length` is caught only by the checksum and then the part is deleted; the `.CHECKSUM` file is trusted as published over the same host as the zip (no signature exists).
- Safety fix outside the spec's folder (umbrella): the umbrella `.gitignore` did not ignore `data/`, so a download into `data/raw/` could have been committed by accident; `/data/` is now ignored.
- Break-it check: not required (no critical area).
- Deviations: (a) `--plan` accepts only `A`, because only plan A has a download; (b) hidden options `--base-url` and `--min-gap` exist for the tests (the gap cannot go below one second for `data.binance.vision`); (c) beyond the spec: the disk-space check, `--dry-run` per-symbol sizes, `Retry-After`, the circuit breaker and the slow-body guard (from the review).
- Assumptions (clarify-first, confirmed by the owner 2026-11-15): monthly archives are the default and `--daily` is the alternative; one file at a time; a verified file is detected by re-hashing it against its saved `.CHECKSUM`, so a re-run of 17 GB reads the disk for about a minute before it says "already here"; a missing month makes the exit code 1 (0 only when every requested file is here and verified); layout `<dest>/<SYMBOL>/<SYMBOL>-aggTrades-<period>.zip`, which `dataset-prep binance` (E2a.2) reads as it is.
- New dependencies: none (standard library only).
- Not verified: **a real download** (not even one file: the whole path against the real server, including resume on a real `Range` response from the server's CDN, is untested); behaviour over an hour-long run on the owner's network; macOS. Hidden check (owner): the real download of one month for 2 symbols, 0/1 not run.
- **How the owner runs it** (Windows, from `market-data/dataset-prep/`; add `--dry-run` first to see sizes and free disk):
  `uv run dataset-prep download --symbols BTCUSDT,ETHUSDT,BNBUSDT,SOLUSDT,XRPUSDT,DOGEUSDT,ADAUSDT,AVAXUSDT,LINKUSDT,TRXUSDT --from 2025-11 --to 2026-10 --dest ..\..\data\raw\binance`. A first trial of one month for two symbols: `--symbols BTCUSDT,ADAUSDT --from 2026-10 --to 2026-10` (about 0.5 GB; the dry run shows the exact size). If it is cut or stopped, run the same command again: finished files are skipped and partial files resume. Before the real run, answer the open question about using Binance data in a course project ([open-questions](../agent/open-questions.md)).
