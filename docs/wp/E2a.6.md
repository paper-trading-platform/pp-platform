# WP E2a.6: Dataset check CLI
Epic E2a, layer 1, size S, type test
Status: Done (2026-11-16; hidden check pending the owner, optional)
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
Merged 2026-11-16 into pp-market-data `main` as `cd66c31` (squash, pushed; `ci`, `secrets` and `contracts-pin` green). Branch `wp/E2a.6-check` kept. Built on the Windows machine.
- Checks 4 of 4: (1) `make test`: 380 tests pass (and the probe's 52): one test per error kind on a stream with exactly that defect, a clean stream with hand-counted numbers, the valid sample's counts (BTCUSDT and ETHUSDT 40 rows and 2 days each), exact counts for each planted defect in a real file (out of order 1, price 1, qty 1, duplicate 1, gap 1 with 1 missing), `--jobs 2` equal to `--jobs 1` on a clean dataset and on one with a defect, the cases below from the review; (2) `uv run dataset-prep check tests/fixtures/ticks/valid --json`: valid JSON, `ok: true`, exit 0; (3) `make lint` clean (ruff, format, strict mypy, and the probe's); (4) diff outside `dataset-prep/` empty.
- **Break-it check (this is a `test` WP, so it is required):** each of these lines was changed once in `check.py` and a test went red every time; the file was then restored byte for byte. Seq gap detector (`seq > prev_seq + 1`), first seq not 1, out of order (`ts < prev_ts or seq <= prev_seq`), duplicates, non-positive price, non-positive qty, unparsed rows, silence warning, missing days (the arithmetic count), empty symbol, no symbols listed, and the running-maximum baseline: 12 of 12 caught. A first run of the script showed 3 of 12 "not caught"; the cause was the script running only the first test file, not a weak test. It was fixed and rerun.
- **Real data:** `dataset-prep check ../../data/datasets/trial-2026-10 --jobs 2` on the converted trial month (BTCUSDT and ADAUSDT, 27,001,327 rows): `OK, 0 warnings`, 31 days each. With the format validation on, 8 min 43 s; with `--no-format` and 2 jobs, 2 min 50 s. The check alone runs at about 200,000 rows per second per process, so the full dataset (about 1.2 billion rows) is about 30 minutes for BTCUSDT with one process per symbol.
- What was built: `dataset_prep.check` (`check_rows`, `check_dataset`, `raw_rows`, `render`) and `dataset-prep check <dir> [--json] [--max-gap-minutes N] [--no-format] [--jobs N]`. Errors (exit 1): the E0.2 format problems; seq gaps counted across a symbol's files (a first seq other than 1 counts); time or seq going back; duplicate rows; prices or quantities at or below zero; rows that cannot be parsed; an unreadable file; a symbol with no rows; a manifest that lists no symbols. Warnings (exit 0): a silence over `--max-gap-minutes` (default 60) and days with no tick between the first and last day.
- Design: the check reads rows with its own tolerant parser (`raw_rows`), not through `Tick`, because `Tick` refuses a zero or negative price on construction, so a check built on it could never see one. After a defect the baseline is the highest time and seq seen, so one bad row counts once and the rows after it are judged against good ones.
- Review (fresh context, subagent): critical none, high none. Medium, all fixed with tests: (a) one corrupt timestamp (1e17 or 1e19 microseconds) hung the loop that counted missing days or crashed with an `OverflowError` from the date printing: days are now a set, missing days are counted arithmetically and only five are named, and printing falls back to the raw number; (b) one bad future row hid every later day and undercounted `days`; (c) defects were not counted once (an adjacent seq swap gave two gaps and a disorder, a dip in time that returned gave false silences), fixed with the running-maximum baseline; (d) with `--no-format` a manifest with no symbols, a non-list `symbols`, or a symbol with no files passed as "OK, 0 rows": now an error. Also fixed: `_scaled` accepted `--1`; `--max-gap-minutes inf` or `nan`, and a dead worker process, ended in a traceback instead of an `error:` line; missing tests for unreadable files, malformed manifests, reverse-ordered file lists, wrong column counts, CRLF and `--jobs 2` with a defect. Low, not fixed: a repeated row that is not next to its twin counts as out of order, not as a duplicate (documented); the parser is more tolerant than the format (symbol column not checked, extra columns ignored), which `validate` covers unless `--no-format` is used (the help says to run `validate` apart); the "ERRORS" column of the table counts error lines, not rows.
- Deviations: beyond the spec: `--jobs`, `--no-format`, `days` and `missing_days`, `unparsed`, `seq_missing`, `structure_problems`, the rule that a symbol with no rows is an error.
- Assumptions (autonomous-TDD): a seq gap is an error (the format requires seq +1) although the spec lists only silences as warnings; a first seq other than 1 is a gap; the default silence limit is 60 minutes (crypto trades round the clock; stock data would need a larger value); days are UTC days; the format problems are shown up to 50 with the full count in `format_problem_count`.
- New dependencies: none.
- Not verified: a full-size run (1.2 billion rows, 10 symbols, `--jobs 10`): only the trial month; macOS. Hidden check: 0/1 not run (optional): a planted-defect dataset.
