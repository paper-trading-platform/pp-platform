# WP E2a.6: Dataset check CLI
Epic E2a, layer 1, size S, type test
Status: Draft, approved by the owner 2026-11-10
Base tag: `wp/E2a.6-base` (set when E2a.1 is merged)
Critical area: none
Build mode: autonomous-TDD (default for `test`)

## Goal
A `dataset-prep check <dir>` command that reports time order, `seq` gaps, prices at or below 0, duplicates and per-symbol counts for a dataset, and exits non-zero on an error, so every dataset is checked before it is replayed.

## Domain
`market-data/dataset-prep/` (excluding `probe/`).

## Inputs
- E2a.1 (`read_dataset`, `validate_dataset`).

## What to build
1. `dataset_prep.check`: a pure function over a stream of ticks per symbol returning a report: per symbol `rows`, `first_ts`, `last_ts`, `seq_gaps` (count and the first 5), `out_of_order`, `non_positive_price`, `non_positive_qty`, `duplicates` (same `(ts_us, seq)`), plus the E2a.1 format problems. Errors vs warnings are fixed: format problems, out-of-order, non-positive values and duplicates are errors; gaps in time (no ticks for > N minutes, configurable) are warnings.
2. CLI: human table by default, `--json` for machine output; exit 0 when no errors, 1 otherwise.

## Out of scope
Fixing data. Pipeline-side quality rules (E2.4, E3.5).

## Acceptance checks
All commands run in `market-data/dataset-prep/`.

| # | Command | Expected |
|---|---|---|
| 1 | `make test` | green; one test per error kind against a small dataset built in the test with exactly that defect (the report names it and the exit code is 1), a clean dataset gives exit 0, and the counts match hand-counted fixtures |
| 2 | `uv run dataset-prep check tests/fixtures/ticks/valid --json` | valid JSON, exit 0 |
| 3 | `make lint` | clean |
| 4 | `git -C .. diff --stat wp/E2a.6-base -- . ':!dataset-prep'` | empty |

## Hidden checks
1 planted-defect dataset.

## Constraints
- Streams; never loads a whole dataset into memory.
- Stay inside the domain folder (diff rule as in the template).

## Pitfalls from the design
- The tests must fail against a planted bug (type `test`): for each detector, break it once and watch its test go red; record it in the Result.
- `seq` gaps are counted across a symbol's files, not per file.

## Result
<!-- Filled in when the WP is merged. -->
