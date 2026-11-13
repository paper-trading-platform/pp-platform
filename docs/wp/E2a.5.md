# WP E2a.5: Synthetic generator (plan D)
Epic E2a, layer 1, size M, type logic ★
Status: Done (2026-11-13; hidden checks pending the owner run, optional)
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
Merged 2026-11-13 into pp-market-data `main` as `20255ab` (squash, pushed; `ci`, `secrets` and `contracts-pin` green, so the golden vector also holds on the Linux runner). Branch `wp/E2a.5-synth` kept. Built on the Windows machine.
- Checks 5 of 5: (1) `make test`: 178 tests pass (and the probe's 52): Hypothesis properties over seeds and parameters (price at least one tick and a multiple of the tick size, `ts_us` non-decreasing and inside the range, `seq` +1 from 1, quantity above 0), file-level determinism (two runs in different folders, every `.gz` and the manifest byte-identical), a different seed changes the output, volatility clustering (lag-1 autocorrelation of absolute returns above 0.05 over 150k trades with a shuffled control near 0), exponential gaps and mean rate, symbol independence, no global random state, and a golden vector (a fixed hash of the first 2000 ticks for seed 42); (2) `make lint` clean (ruff, format, strict mypy, and the probe's); (3) `synth ... --out /tmp/s1` twice then `diff -r`: no differences; (4) `dataset-prep validate /tmp/s1` and `node contracts/ticks/validate.mjs /tmp/s1` both print `OK 172818 rows`; (5) diff outside `dataset-prep/` empty.
- What was built: `dataset_prep.synth` (`generate`, `SynthParams`) and `dataset-prep synth --seed --symbols --start --days --rate --tick-size --created-at --out`. Defaults: seed 42, `SYN001,SYN002,SYN003`, 2025-01-02, 1 day, 1 trade per second per symbol (about 86k ticks per symbol), tick size 0.01, `createdAt` fixed at `2025-01-01T00:00:00Z`, output folder `synth-demo`.
- Method (integer fixed-point at scale 10^15, no float anywhere in `src`): one `random.Random` per symbol seeded from sha256 of "seed:symbol"; exponential gaps from a negative-log series with the sub-microsecond remainder carried; normal draws from 12 uniforms (Irwin-Hall, tails cut at 6 sigma); GARCH(1,1) per-trade variance, capped so sigma never exceeds `max_move`; log-return clamped to `max_move`; `exp` as an even-degree series (positive for every argument); the price is rounded to the tick grid in one function and floored at one tick. Defaults: per-trade return about 0.05 percent, alpha 0.10, beta 0.85.
- Review (fresh context, subagent): critical none, high none. Medium, all fixed with tests: (a) gaps were floored to whole microseconds one by one, so the effective rate ran fast at high rates (nominal 10^6 per second gave 1.7x); (b) `max_move` was unbounded and `exp` is only accurate to about 7e-10 up to |r| of 1, so it is now capped at 1; (c) a rate string like `1e100000000` hung the CLI building a huge Fraction, so numbers now must be an int, a Fraction or a plain decimal string, and floats, Decimals and exponent notation are refused; (d) an unwritable `--out` escaped as a traceback instead of `error: ...` (exit 1). Low, fixed: the `--out` help text; the docstring precision claim. Low, not fixed: no cap on total work (a long `--days` with a high `--rate` writes a very large dataset and takes a long time; 10^6 per second for a day would be 8.6e10 ticks); the log walk has no -sigma^2/2 drift term, so the median price drifts to 0 (fine for synthetic data); the CLI exposes only rate and tick size, not the quantity lot or GARCH parameters (they are in `SynthParams`).
- Break-it check: not required (no critical area).
- Deviations: none from the spec. Plan D prices are not realistic market data (no daily pattern, no mean reversion, one volatility regime): they are good enough to drive the pipeline and the charts.
- Assumptions: the default rate is 1 trade per second per symbol rather than the spec example's 5, so the demo dataset is small; a range is half open `[start, end)`; timestamps are whole microseconds and equal timestamps are possible at high rates (allowed by the format); the start price per symbol is drawn from 10 to 500 USD from its own stream unless given; quantities are a heavy-tailed number of 0.01 lots; `--days` starts at 00:00 UTC of `--start`.
- New dependencies: none.
- Not verified: macOS; very long ranges (a month at 1 per second: not run, and the Result's low finding above explains why a cap is missing); realism of the price paths against real markets (not a goal). Hidden checks: 0/2 not run (optional): positivity at extreme volatility parameters (also covered by the property tests and the reviewer's own extreme runs) and symbol independence (covered by a test).
