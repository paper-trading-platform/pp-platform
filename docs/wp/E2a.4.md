# WP E2a.4: Bars-to-ticks bridge (plan C)
Epic E2a, layer 1, size M, type logic
Status: Draft, approved by the owner 2026-11-10. Built only if the E2a.8 report recommends plan C, or plan A's klines route is wanted on top.
Base tag: `wp/E2a.4-base` (set when E2a.1 and E2a.8 are merged and the plan is picked)
Critical area: none
Build mode: autonomous-TDD (default for `logic`)

## Goal
Turn 1-minute candles into seeded synthetic ticks, marked synthetic, such that re-aggregating the ticks reproduces each candle's open, high, low and close exactly.

## Domain
`market-data/dataset-prep/` (excluding `probe/`).

## Inputs
- E2a.1. E2a.8's report (which bar source worked and its columns).
- A small real candle sample committed under `tests/fixtures/bars/` with its source noted.

## What to build
1. `dataset_prep.bars_bridge`: a pure function `(candles, seed, ticks_per_bar) -> ticks`:
   - per candle: first tick at the open price and the bar's start, last tick at the close before the bar's end, one tick at the high and one at the low (order by a seeded coin flip), other ticks in between strictly within `[low, high]`, on the tick size;
   - quantities sum to the candle's volume exactly at scale 8 (the remainder goes to the last tick); a zero-volume candle produces no ticks;
   - timestamps strictly inside the minute, non-decreasing; `seq` continues per symbol.
2. Parsers for the bar sources the report found working (Binance klines and Kraken OHLC as documented; only the ones that worked).
3. CLI `dataset-prep bars --source <id> <input> --seed 7 --out <dir>`: `source: bars-bridge`, `synthetic: true`, seed in the manifest.

## Out of scope
Downloading. Matching real trade counts.

## Acceptance checks
All commands run in `market-data/dataset-prep/`.

| # | Command | Expected |
|---|---|---|
| 1 | `make test` | green; property tests over random valid candles: re-aggregating per minute gives exactly the candle's O, H, L, C and volume; every price within `[low, high]`; same seed → identical output |
| 2 | `uv run dataset-prep bars --source binance_klines tests/fixtures/bars --seed 7 --out /tmp/c && uv run dataset-prep check /tmp/c` | exit 0 |
| 3 | `make lint` | clean |
| 4 | `git -C .. diff --stat wp/E2a.4-base -- . ':!dataset-prep'` | empty |

## Hidden checks
1 property test with degenerate candles (O = H = L = C).

## Constraints
- Money is never a float.
- Stay inside the domain folder (diff rule as in the template).

## Pitfalls from the design
- A candle where open equals high (or low) needs no extra tick for it; do not produce a price outside the range to "make room".
- Volume split in floats breaks exact re-aggregation.

## Result
<!-- Filled in when the WP is merged. -->
