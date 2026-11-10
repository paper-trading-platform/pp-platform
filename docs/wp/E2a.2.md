# WP E2a.2: Binance trade adapter
Epic E2a, layer 1, size M, type logic ★
Status: Draft, approved by the owner 2026-11-10. Built only if the E2a.8 report recommends plan A (owner decides after the real probe run).
Base tag: `wp/E2a.2-base` (set when E2a.1 and E2a.8 are merged and the owner has picked plan A)
Critical area: none
Build mode: autonomous-TDD (default for `logic`)

## Goal
Convert Binance spot aggregate-trade files into our tick format exactly: 8-decimal integer scaling, per-symbol `seq`, UTC microseconds, with a golden-file test from a small real sample.

## Domain
`market-data/dataset-prep/` (excluding `probe/`).

## Inputs
- E2a.1 (tick file library), E0.2 (format).
- E2a.8's real `report.md`: the observed columns, header presence and timestamp unit. **The adapter must match what the report observed, not what this spec assumes.**
- A small real sample (a few hundred rows of one daily file) committed under `tests/fixtures/binance/` with its URL, date fetched and the Binance data terms noted. The owner supplies it (an agent sandbox may not reach the host).

## What to build
1. `dataset_prep.adapters.binance`: a pure function from rows of an aggTrades CSV to `Tick`s:
   - columns (as documented by Binance): aggregate trade id, price, quantity, first trade id, last trade id, timestamp, is-buyer-maker, is-best-match; header row optional;
   - price and quantity parsed as decimal strings into scale-8 integers; more than 8 decimals that are not zeros → error, never rounding;
   - timestamp unit detected per file by magnitude (ms vs µs), converted to µs;
   - side: is-buyer-maker true → aggressor `sell`, false → `buy`;
   - `seq` assigned 1.. per symbol across files in date order (the aggregate trade id is not `seq`).
2. CLI `dataset-prep binance <input-dir> --symbols BTCUSDT,... --out <dir>`: reads downloaded `.zip` or `.csv` files, writes a dataset with `source: binance-aggtrades`, `synthetic: false`.

## Out of scope
Downloading (E2a.3), klines (E2a.4), instruments (E2a.7).

## Acceptance checks
All commands run in `market-data/dataset-prep/`.

| # | Command | Expected |
|---|---|---|
| 1 | `make test` | green; the golden test converts the committed real sample and compares to a committed expected dataset byte for byte; unit tests for ms and µs files, header and no header, the side mapping, a 9-decimal price (rejected), and `seq` continuity across two days |
| 2 | `uv run dataset-prep binance tests/fixtures/binance --symbols BTCUSDT --out /tmp/b && uv run dataset-prep check /tmp/b` | exit 0 |
| 3 | `grep -rn "float(" src/dataset_prep/adapters` | no output |
| 4 | `make lint` | clean |
| 5 | `git -C .. diff --stat wp/E2a.2-base -- . ':!dataset-prep'` | empty |

## Hidden checks
1 golden file from a different day and unit.

## Constraints
- Money is never a float. An 8-decimal price scaled through a float loses the last digit.
- No network in tests.
- Stay inside the domain folder (diff rule as in the template).

## Pitfalls from the design
- Binance spot files are reported to have switched from ms to µs in 2025: detect, never hard-code.
- Equal timestamps within a symbol are normal; ordering is by file order, then `seq`.

## Result
<!-- Filled in when the WP is merged. -->
