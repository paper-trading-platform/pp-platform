# WP E2a.10: First real dataset (10 symbols, 12 months)
Epic E2a, layer 1, size M, type infra
Status: Draft, approved by the owner 2026-11-15 (proposed after the real E2a.8 run); built after E2a.3, E2a.6 and E2a.7
Base tag: `wp/E2a.10-base` (set when E2a.2, E2a.3, E2a.6 and E2a.7 are merged)
Critical area: none
Build mode: clarify-first (default for `infra`; the real run is the owner's)

## Goal
One documented, repeatable path from nothing to a complete real dataset on the owner's disk: Binance spot aggregate trades, every trade, for the 10 symbols and 12 months the owner chose, converted to tick files, checked, with its instrument list, ready for the replay.

## Why this exists
The Layer 1 plan builds the pieces (E2a.3 download, E2a.2 convert, E2a.6 check, E2a.7 instruments) and the demo stack (E0.15) runs on a small synthetic dataset. Nothing yet produces, runs and records the real starter dataset, so nothing tells the owner the order of the commands, how big it is, how long it takes, or whether the result is complete. Decided 2026-11-15 ([E2a.8 Result](E2a.8.md#real-run-owner-2026-11-15-windows-machine---max-mb-200-alpaca-paper-keys-set), [open-questions](../agent/open-questions.md)): plan A, 10 symbols (BTCUSDT, ETHUSDT, BNBUSDT, SOLUSDT, XRPUSDT, DOGEUSDT, ADAUSDT, AVAXUSDT, LINKUSDT, TRXUSDT), 2025-11 to 2026-10, every trade. More symbols come later by the same path.

## Domain
`market-data/dataset-prep/`, excluding `probe/`: a `Makefile` target, a symbol list file and a runbook in its README. No new Python logic unless the conversion needs a speed-up (see Pitfalls).

## Inputs
- E2a.2 (`dataset-prep binance`), E2a.3 (`dataset-prep download`, including its `--dry-run`), E2a.6 (`dataset-prep check`), E2a.7 (`dataset-prep instruments from-dataset`), all merged.
- The decision above. The open question "may Binance data be used in a course project?" ([open-questions](../agent/open-questions.md), asked in E2a.3) answered by the owner before the real run.

## What to build
1. `market-data/dataset-prep/datasets/first-real.txt`: the 10 symbols, the months `2025-11` to `2026-10`, and the source URL pattern, as the one place the scope lives.
2. `make -C market-data/dataset-prep first-real STEP=<dry-run|download|convert|check|instruments|all>` (or an equivalent script): each step calls the dataset-prep commands with that list and the folders below. Paths come from variables with defaults: raw files in `data/raw/binance/` (gitignored, expected to be tens of GB), the dataset in `data/datasets/binance-2025-11_2026-10/`. Re-running a step is safe (the download skips verified files; `convert` refuses a non-empty output folder, so the runbook says how to remove it).
3. A runbook section in `market-data/dataset-prep/README.md`: prerequisites (disk, `uv`), the order of the steps, what each prints, how long it should take (filled in from the real run), how to resume after a cut, how to add more symbols later (append to the list, download only the new files, convert into a new dataset), and where the dataset is read by the stack (`DATASETS_DIR`, E0.15).
4. A recorded real run in this spec's Result, done by the owner: the dry-run total size and request count, the download time, the conversion time and row count per symbol, the `check` report, and the final manifest summary.

## Out of scope
New data sources (Alpaca, E2a.9), the bars bridge (E2a.4), loading the dataset into the database (E3.x, E4.x), choosing a replay window (E15.4).

## Acceptance checks
Run in `market-data/dataset-prep/` unless stated. The agent can run 1 to 3 offline; 4 to 7 are the owner's real run.

| # | Command | Expected |
|---|---|---|
| 1 | `make test lint` | green; a test runs every step of `first-real` against a tiny local fake archive host and a 2-symbol, 2-day list (the same code path as the real run) and ends with a dataset that `dataset-prep check` accepts |
| 2 | `make first-real STEP=dry-run` with the real list, offline (fake host) | prints the symbols, months, number of files and the total bytes it would fetch, downloads nothing |
| 3 | `git -C .. diff --stat wp/E2a.10-base -- . ':!dataset-prep'` | empty |
| 4 | owner: `make first-real STEP=dry-run` | total size and file count printed; the owner confirms there is enough disk |
| 5 | owner: `make first-real STEP=download` | every file present, every checksum verified, summary shows 0 failed |
| 6 | owner: `make first-real STEP=convert` then `STEP=check` | the dataset converts with no error and `check` reports no problem; row counts per symbol and day are printed and have no day with zero rows, apart from days the exchange itself lists as missing |
| 7 | owner: `make first-real STEP=instruments` | `instruments.json` next to the manifest, one entry per symbol, validates against the E0.14 schema |

## Hidden checks
The owner's real run (checks 4 to 7) and a comparison of one symbol-day against the published archive's row count.

## Constraints
- Money is never a float.
- No secrets: plan A needs none. Nothing from `data/` is committed.
- An agent never runs the real download or the real conversion (the folder rule in [dataset-prep/AGENTS.md](../../market-data/dataset-prep/AGENTS.md) is unchanged). The owner does, or says so explicitly for one run.
- Stay inside the domain folder. The diff outside it may contain only this spec, `docs/agent/CURRENT_STATE.md`, `docs/agent/ROADMAP.md` and `docs/agent/devflow/friction-log.md`.

## Pitfalls from the design
- **Every type:** list the operations by name. The steps are `dry-run`, `download`, `convert`, `check`, `instruments`; any step not run is marked "not run" in the Result.
- **Measured on the trial month (2026-10, BTCUSDT and ADAUSDT, 2026-11-15):** conversion runs at about 99,000 rows per second and validation at about 230,000 rows per second, and the tick files are 0.64 of the zip size. The download for the 10 symbols is 17.26 GB (120 files, measured with `--dry-run`), which by the trial's ratio (67 million rows per GB zipped) is about 1.2 billion rows, about 11 GB of tick files, about 3.3 hours to convert in one process (BTCUSDT alone is a third of it) and about 1.5 hours to validate with each validator. Two processes or more (one per symbol) bring conversion near the BTCUSDT share, about an hour, so parallel conversion is worth building here.
- **(Earlier, before the trial) size and time were unmeasured.** BTCUSDT was 13.9 MB zipped and about 937,000 rows for one day (2026-11-10); the other nine symbols are unknown. The adapter converts about 100,000 rows per second per process (measured on a synthetic day: 9.5 s for 937,360 rows), so a symbol with 350 million rows for the year takes about an hour. If the dry-run total is large, add per-symbol parallel conversion here (one process per symbol, then one merged manifest) instead of waiting hours.
- **Disk:** raw zips plus the converted dataset together. The converted tick files are gzip CSV and are about the size of the zips, so budget twice the dry-run total, plus the instruments file.
- **Monthly versus daily archives:** `data.binance.vision` is believed to publish monthly archives for spot `aggTrades`, which is about 120 requests per symbol-set instead of thousands; the dry-run confirms it. A month that is missing for a symbol (a pair listed late) must show up as a warning, not a silent gap.
- **Data windows:** a symbol listed after 2025-11 (for example a new pair) has fewer months; the dataset check must report it per symbol.
- **Windows:** the Makefile target needs Git Bash; give a PowerShell form of each step in the runbook.

## Result
<!-- Filled in when the WP is merged, and the real run (checks 4 to 7) is recorded by the owner. -->
