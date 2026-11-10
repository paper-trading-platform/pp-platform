# WP E2a.5: Synthetic generator (plan D)
Epic E2a, layer 1, size M, type logic ★
Status: Draft, approved by the owner 2026-11-10
Base tag: `wp/E2a.5-base` (set when E2a.1 is merged)
Critical area: none
Build mode: autonomous-TDD (default for `logic`)

## Goal
A seeded, deterministic generator of tick datasets for N symbols with volatility clustering, so the whole pipeline can run with no provider at all (plan D, the guaranteed fallback).

## Domain
`market-data/dataset-prep/` (excluding `probe/`).

## Inputs
- E2a.1 (tick file library: `Tick`, `write_dataset`, `validate_dataset`).
- E0.2 format (`source: synthetic`, `synthetic: true`, `seed`).

## What to build
1. `dataset_prep.synth`: a pure function `generate(seed, symbols, start_us, end_us, params) -> dict[symbol, Iterator[Tick]]`:
   - prices follow a log-random walk with GARCH(1,1)-style volatility clustering, computed in integer or `Fraction`/`Decimal` arithmetic and rounded to the symbol's tick size at scale 8; never a binary float stored in a tick;
   - trade arrival times: random gaps with a configurable mean rate per symbol; timestamps non-decreasing, `seq` from 1 per symbol;
   - quantities > 0, side random from `buy`/`sell`;
   - one `random.Random(seed)` instance per symbol, derived from the seed and the symbol, so adding a symbol does not change the others.
2. CLI `dataset-prep synth --seed 42 --symbols SYN001,SYN002 --start 2025-01-02 --days 1 --rate 5 --out <dir>` writing a valid dataset via E2a.1 with `synthetic: true` and the seed in the manifest. Defaults give a small demo dataset (E0.15 uses it).

## Out of scope
Instrument entries for synthetic symbols (E2a.7 `from-dataset`), quality reporting (E2a.6), symbol multiplication for load tests (E13.1).

## Acceptance checks
All commands run in `market-data/dataset-prep/`.

| # | Command | Expected |
|---|---|---|
| 1 | `make test` | green; includes property tests (Hypothesis over seeds and params): every price > 0, `ts_us` non-decreasing per symbol, `seq` strictly +1; a determinism test (same seed → byte-identical files and manifest, generated twice in different temp dirs); a test that a different seed changes the output; a volatility-clustering test (autocorrelation of absolute returns at lag 1 above a stated threshold over a long run) |
| 2 | `uv run dataset-prep synth --seed 42 --symbols SYN001,SYN002 --days 1 --out /tmp/s1 && uv run dataset-prep synth --seed 42 --symbols SYN001,SYN002 --days 1 --out /tmp/s2 && diff -r /tmp/s1 /tmp/s2` | no differences (the manifest's `createdAt` comes from a `--created-at` default fixed for synthetic output, so it is identical too) |
| 3 | `uv run dataset-prep validate /tmp/s1` and `node ../../contracts/ticks/validate.mjs /tmp/s1` (from the umbrella's contracts checkout) | both OK |
| 4 | `make lint` | clean |
| 5 | `git -C .. diff --stat wp/E2a.5-base -- . ':!dataset-prep'` | empty |

## Hidden checks
2 property tests (positivity at extreme volatility parameters, symbol independence).

## Constraints
- Money is never a float in any tick, file or manifest. Intermediate float use in the random walk is allowed only if the result is rounded to an integer tick at scale 8 in one documented place; prefer integer arithmetic.
- No wall-clock time or global randomness.
- Stay inside the domain folder (diff rule as in the template).

## Pitfalls from the design
- Synthetic prices must stay above 0 under volatility clustering: clamp by construction (log space), not by retrying.
- A shared RNG across symbols breaks independence and determinism when the symbol list changes.
- `createdAt` breaks byte-identical output unless it is fixed for synthetic datasets.

## Result
<!-- Filled in when the WP is merged. -->
