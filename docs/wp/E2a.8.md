# WP E2a.8: Data source probe
Epic E2a, layer 1, size M, type infra + test
Status: Ready (approved by the owner 2026-11-10; inputs merged)
Base tag: `wp/E2a.8-base` (it needs no other WP; set it on pp-market-data `main` before the run)
Critical area: none
Build mode: clarify-first (default for `infra`). The fixture tests are written first.

<!-- Written by the owner on 2026-11-10 and added to Layer 1 during planning. Planning changed three things, listed under "Changes from the owner's draft". -->

## Goal
Build a small command-line tool that tests every planned market-data source from the user's own machine and writes one report saying which sources work, how fast, with what limits, and which data plan (A to D) to use.

## Why this exists
Real-time stock data is expensive, so the project downloads lots of historical data once, stores it in its own format, and replays it. The system must never depend on a provider at runtime, so the only question is where the one-time download comes from. The coding agent's sandbox usually cannot reach these hosts, so the tool is developed and tested offline against fixtures, then the user runs it for real and brings back `report.json`. The report decides which real-data adapter Layer 1 builds (E2a.2 with E2a.3, a new Alpaca adapter, or E2a.4) and gives the download estimate the open question "which months and symbols" needs.

## Domain
Only `market-data/dataset-prep/probe/` (repo pp-market-data). Python 3.13 with uv, its own `pyproject.toml` and `uv.lock`; `requests` allowed, no other heavy dependencies (pytest and dev tools are fine). Everything else is read-only.

## Changes from the owner's draft
- Folder: `tools/dataset-prep/probe/` became `market-data/dataset-prep/probe/` (repo layout, [ADR-015](../agent/decisions/ADR-015-domain-repos-with-umbrella.md)). The probe is its own uv project so it never conflicts with E2a.1, which creates `dataset-prep`'s main package in parallel.
- Python 3.11 became 3.13 ([ADR-004](../agent/decisions/ADR-004-toolchain-versions.md)).
- Commands run through uv: `uv run python -m probe ...`.

## Inputs
- Nothing from other WPs. This tool does not convert data; it only checks sources.
- Optional environment variables for keyed sources: `APCA_API_KEY_ID`, `APCA_API_SECRET_KEY`, `STOOQ_APIKEY` (and, with `--extras`, `TIINGO_API_KEY`, `POLYGON_API_KEY`, `ALPHAVANTAGE_API_KEY`). Sources whose keys are missing report `skipped: no key`, never an error. Add the names (no values) to `market-data/dataset-prep/probe/.env.example`.

## Sources to probe, in priority order
Treat every URL and limit below as a claim to verify, not a fact. The report records what was actually observed.

**Plan A: Binance public data (default).**
1. Fetch the `.CHECKSUM` file and one small **daily** archive from `https://data.binance.vision/data/spot/daily/aggTrades/BTCUSDT/` (a daily file keeps the download small). Verify the SHA-256 against the checksum.
2. Parse the first rows. Record the columns, whether a header row exists, and the timestamp unit. Detect the unit by magnitude (milliseconds vs microseconds), because spot files are reported to have switched to microseconds in 2025. Do not hard-code either.
3. Also fetch one daily `klines/BTCUSDT/1m/` file for the bars route.
4. Probe the REST endpoints `https://data-api.binance.vision/api/v3/aggTrades?symbol=BTCUSDT&limit=5` and `https://api.binance.com/api/v3/aggTrades?symbol=BTCUSDT&limit=5`. Report HTTP 451 or similar as `geoblocked`.
5. Optional (`--live`): open `wss://stream.binance.com:9443/ws/btcusdt@aggTrade`, collect 5 messages or time out after 15 seconds.
6. Measure download speed and print an estimate: time to download M months for K symbols at that speed.

**Plan B: Alpaca, free plan (needs free keys).**
1. `GET https://data.alpaca.markets/v2/stocks/trades?symbols=AAPL&feed=iex&start=<a recent trading day>&limit=1000` with the two key headers. Follow `next_page_token` for up to 5 pages.
2. Record: trades per page, trades for the whole day (IEX is one exchange, so counts will be low), rate-limit headers, and any 403 or 429.
3. The free plan is documented as IEX-only equities, history since 2016, 200 historical calls per minute, and the latest 15 minutes unavailable. Check that observations match and flag any difference.
4. Optional (`--live`): connect to `wss://stream.data.alpaca.markets/v2/iex`, authenticate, subscribe to 3 symbols, collect 5 messages.

**Plan C: bar sources (used to synthesise ticks).**
1. Kraken REST: `https://api.kraken.com/0/public/OHLC?pair=XBTUSD&interval=1` (note how many candles come back) and `.../Trades?pair=XBTUSD` (note page size). Also send a `HEAD` request to the bulk OHLCVT download link from Kraken's support article "Downloadable historical OHLCVT data" and report whether it is directly downloadable or sits behind a browser-only page. The link is a configurable constant; if it is not known when the tool is built, that check reports `skipped: no url` and the owner fills it in.
2. Stooq: `https://stooq.com/q/d/l/?s=aapl.us&i=d`. A report from March 2026 says downloads now require an API key and return an HTML page instead of CSV. Detect HTML versus CSV by content, not by status code. If `STOOQ_APIKEY` is set, retry with it. Find the real name of the key parameter from the HTML response and record it. Do not guess.
3. Optional extras, off by default (`--extras`): Tiingo, Polygon free tier, Alpha Vantage (each only if a key variable is present). Record daily call limits and history depth.

**Plan D: fully synthetic.** No probe. The report always lists it as the guaranteed fallback (E2a.5).

**Not planned:** paid vendors (for example Databento). Do not probe them.

## Output
1. `report.json`: one object per source with `status` (`ok`, `partial`, `geoblocked`, `needs_key`, `skipped`, `failed`), `latency_ms`, `bytes`, `mb_per_s`, `rate_limit_notes`, `sample_rows` (up to 3), `observed_columns`, `timestamp_unit`, `warnings`, and the exact URL used (with no key in it).
2. `report.md`: a human-readable table of the same, plus a **recommendation** line: Plan A if the Binance daily file downloaded and its checksum matched, otherwise Plan B if Alpaca returned trades, otherwise Plan C if any bar source worked, otherwise Plan D.
3. A last section "Download estimate": time and disk for the chosen plan, for K symbols (default 30, `--symbols`) and M months (default 12, `--months`).

## Out of scope
Converting data to the tick file format (E2a.2), the full downloader with resume (E2a.3), the bars bridge (E2a.4), and live ingestion (a Backlog item).

## Acceptance checks
All commands run in `market-data/dataset-prep/probe/` (Git Bash).

| # | Command | Expected |
|---|---|---|
| 1 | `make test` | all tests pass with no network access (the test run blocks sockets, so an accidental real call fails the test) |
| 2 | `make lint` | ruff and the strict type checker clean |
| 3 | `uv run python -m probe --list` | prints every source id and whether its key is present (yes or no, never the value) |
| 4 | `uv run python -m probe --offline-fixtures tests/fixtures --out out/` | writes `report.json` and `report.md` with the verdicts listed below |
| 5 | `uv run python -m probe --sources binance_daily --offline-fixtures tests/fixtures --out out/` | runs only that source |
| 6 | `APCA_API_KEY_ID=fake-id-123 APCA_API_SECRET_KEY=fake-secret-456 uv run python -m probe --offline-fixtures tests/fixtures --out out/ && grep -rn "fake-id-123\|fake-secret-456" out/ ; echo $?` | grep finds nothing (exit 1) |
| 7 | `git -C .. diff --stat wp/E2a.8-base -- . ':!probe'` (from `probe/`) | empty: nothing outside the folder |

Fixture scenarios the offline run must reproduce:
- Binance daily file with a matching checksum, then with a wrong checksum (`failed`, reason mentions checksum).
- A microsecond-timestamp file and a millisecond-timestamp file are both detected correctly.
- Binance REST answering 451 gives `geoblocked`.
- Alpaca answering 401 gives `failed` with a clear message, and no keys gives `skipped`.
- Stooq answering HTML with HTTP 200 gives `needs_key`, not `ok`.
- A zero-row or header-only file gives `partial`.
- A request that times out gives `failed` and does not stop the other sources.
- Hitting `--max-mb` stops the run and says so in both reports.
- The recommendation line follows the Plan A to D rule for each combination above.

## Hidden checks
Kept by the owner and run after the agent finishes: the real run on the owner's machine (`uv run python -m probe --out out/`), compared against the fixture-based verdicts, and a search of the repo and of `report.json` for any key value. The owner then attaches the real `report.md` to this spec's Result and decides the plan.

## Constraints
- No paid data, no scraping behind a login, no cookies from the user's browser.
- Send a generic `User-Agent` (`paper-trading-uni-project-probe/0.1`). Never put the user's email or name in any request.
- Respect limits: at least 1 second between requests to the same host, a 20-second timeout per request, and at most 3 retries with backoff on 429 or 5xx. The clock and sleep are injected, so tests run without waiting.
- Total download budget defaults to 50 MB. A flag `--max-mb` changes it. Stop and say so when it is hit.
- Keys come only from environment variables. Never log or write them, not even masked, and never include them in `report.json`, `report.md`, URLs in the report, or exception text.
- Money and prices in sample rows stay as the strings the source returned. Do not convert to float.
- The HTTP layer is one small injectable client, so fixtures replace it; the source probes are pure functions over responses.
- `out/` is gitignored. Fixtures are tiny and synthetic or real samples with their source noted.
- Stay inside the domain folder. The diff outside it may contain only this spec, `docs/agent/CURRENT_STATE.md`, `docs/agent/ROADMAP.md` and `docs/agent/devflow/friction-log.md`.

## Pitfalls from the design
- **Every type:** the source ids are fixed: `binance_daily`, `binance_klines`, `binance_rest_vision`, `binance_rest_api`, `binance_ws`, `alpaca_rest`, `alpaca_ws`, `kraken_ohlc`, `kraken_trades`, `kraken_bulk`, `stooq`, `tiingo`, `polygon`, `alphavantage`, `synthetic`. `--live` adds the two `_ws` ids; `--extras` adds the last three keyed ones.
- A source that returns HTML with a 200 status is not a success. Check content type and the first bytes.
- A zero-row file or one with only a header row is `partial`, not `ok`.
- Real stock ticks from the free Alpaca plan cover only one exchange, so tick counts look unrealistically low. Say so in the report, because it affects whether Plan B alone gives a convincing replay.
- The sandbox likely cannot reach these hosts. Do not mark the real sources as tested. The only claim the agent can make is that the fixtures pass; the Result says "real run: not run" until the owner runs it.
- If plan B wins, the roadmap has no Alpaca adapter WP yet: the Result must say so, and the plan gets a new WP (E2a.9).
- WebSocket support must not pull in a heavy dependency; if `requests` cannot do it, a small permissive-license websocket client is acceptable and goes in the Result (licence check per AGENTS.md).
- **Windows:** acceptance commands run in Git Bash; check 6 has a PowerShell form with `$env:` variables.

## Result
<!-- Filled in when the WP is merged. -->
