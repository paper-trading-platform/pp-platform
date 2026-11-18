# WP E2a.10: First real dataset (10 symbols, 12 months)
Epic E2a, layer 1, size M, type infra
Status: Reopened (2026-11-18: a failed or interrupted convert threw away every finished symbol; adding a per-symbol resume)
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
Merged in pp-market-data as `371c907` (squash of `wp/E2a.10-first-real`; branch kept). Build mode clarify-first: the owner confirmed the approach and chose 4 parallel processes by default and no licence guard in the Makefile (a note in the runbook instead).

**What was built**
- `dataset-prep binance ... --jobs N`: one worker process per symbol; the parent writes the single `manifest.json` and merges the id-gap warnings. `tickfile.write_dataset_with` (new) takes a callback that writes the symbol folders; `write_dataset` is now a thin caller of it, so synth and the sequential path are unchanged.
- `dataset-prep first-real STEP` (`dataset_prep/firstreal.py`): the steps `dry-run`, `download`, `convert`, `check`, `instruments`, and `all` (the last four, stopping at the first failure). Scope in `datasets/first-real.txt`. Each step builds the arguments of the ordinary command and runs it.
- `make first-real STEP=...` is a thin wrapper (`JOBS`, `LIST`, `RAW`, `DATASETS` variables); the README runbook gives the PowerShell form of each step.

**Checks**
| # | Result |
|---|---|
| 1 | `make -C market-data/dataset-prep test lint`: 422 + 52 (probe) tests pass, ruff, format and mypy clean. A test runs every step against a local fake archive host (2 symbols, one month, two days) and ends in a dataset that `validate` and `check` accept; byte-identical output of `--jobs 3` and one process; id-gap warnings survive the workers; a bad file in a worker fails the run and leaves no output |
| 2 | test `the real list dry run`: the real 10-symbol, 12-month list against the fake host prints "120 files" and the exact byte total, and the host logs no GET of a zip |
| 3 | `git -C market-data diff --name-only wp/E2a.10-base -- ':!dataset-prep'` is empty |
| 4 to 7 | **not run: the owner's real run** |

**Deviations**
- The spec allowed "a Makefile target (or an equivalent script)". The logic is a Python command, so the offline test can run it and PowerShell users need no `make`; the Makefile only wraps it.
- No fresh-context review (not a critical area, diff is moderate). No break-it check was asked for.

**Assumptions**
- The converted dataset folder is named by the list file (`dataset =`), and is also the manifest `datasetId`.
- `convert` on a non-empty folder stops with the remove command for both shells; it never deletes by itself.
- `check` uses the same `--jobs`.

**New dependencies:** none.

**Not verified**
- The real run (dry-run size, download, convert time and rows per symbol, the `check` report, `instruments.json`). The speed-up of `--jobs 4` on 1.2 billion rows is a prediction from the trial (99,000 rows per second per process), not a measurement. The owner's own download was already verified (120 files, 17.26 GB) before this WP.
- The Makefile target was run only for its usage message and an invalid step; the PowerShell commands in the README were not run in PowerShell (they are the same command line as Git Bash).
- Whether Binance data may be used in a course project is still open.

**How the owner runs it** (from `market-data/dataset-prep/`; the archives are already in `data/raw/binance`):
```
make first-real STEP=convert JOBS=4      # PowerShell: uv run dataset-prep first-real convert --jobs 4
make first-real STEP=check
make first-real STEP=instruments
```
Paste the printed summaries here when done.

### Reopened (2026-11-17): the first real convert gave no feedback and left no trace
The owner ran `make first-real STEP=convert` on the 120 downloaded files. It did not complete, printed no progress, and left no dataset folder, so nobody could tell what had happened. The cause of that run's failure is **unknown**: the terminal history was gone and the tool removes partial output when a conversion fails. What was found by reading the code is that the parallel conversion hid every failure and every sign of life:
- the parent collected results in symbol order (`f.result()` for ADAUSDT first), so a failure in a later symbol was not seen until the earlier ones had finished (up to an hour), and leaving the process pool waited for all running workers, so even then nothing was printed for a long time;
- nothing at all was printed while a symbol converted, so a healthy hour and a hung one looked the same;
- a failure said what was wrong but not in which symbol, and not that the partial output was removed.

Changed, in `market-data/dataset-prep` (squash `1526275`, tests first, branch `wp/E2a.10-first-real-2`):
- `convert` prints a line when each symbol starts, about every 10 seconds (`[BTCUSDT] 2026-03 (5/12) 41,200,000 rows, 98,000 rows/s, 7m02s`), when it is done, and `k/n symbols finished` (`dataset_prep/progress.py`; `--progress-seconds N`, 0 keeps start and done only). `first-real` prints a banner (symbols, processes, "an hour or more", Ctrl-C) and `step convert finished` or `failed (exit code N)`.
- Workers are watched with `as_completed`: the first failure is raised at once, the other workers are **terminated** (not waited for), and the message names the symbol and file, then says the partial output was removed. A dead worker (killed from outside or out of memory) says so and points to `--jobs 1`. Ctrl-C stops cleanly (exit 130).
- Checks: 436 tests green (13 new: the progress wrapper with a fake clock, the command with one and two processes, failure naming symbol and file for both, a dead worker, an interrupt, and that one failing worker stops a sleeping one within the test's limit instead of after it), lint and mypy clean, diff outside the folder empty. Break-it: with the workers waited for instead of terminated, the "stops the others at once" test goes red (it takes the sleeper's full 120 s); restored.
- Not changed, and a known cost: a failed or interrupted conversion still keeps nothing (an hour or more of work is lost). A per-symbol resume would fix that and is a separate change.
- Not verified: the real conversion with the new output (the owner reruns it); no fresh-context review (small, non-critical diff).

### Reopened (2026-11-18): a failed or interrupted convert threw away every finished symbol
Asked by the owner after the progress change: "what if some symbols finished and some not, if I interrupt, are the finished ones gone too?" They were: the conversion wrote the manifest last, and on any failure removed everything it had written, finished symbols included (an hour or more of work).

Changed, in `market-data/dataset-prep` (squash `83649d8`, tests first, branch `wp/E2a.10-first-real-3`):
- `convert` (`dataset-prep binance`) writes into `<dataset>.partial`. A worker flushes a finished symbol's files to disk and then writes an atomic marker `.state/<SYMBOL>.json` (a fingerprint of the input, the manifest entries, the file sizes, the id-gap counts). **Rerunning the same command keeps every symbol whose marker is good** (`resuming: 7 of 10 symbols already converted in ...`), converts the others, and when all are there writes the manifest, renames the folder to the dataset and removes the state. The final dataset is byte for byte what an uninterrupted run writes (a test compares the whole tree), and the manifest keeps the first run's creation time.
- A kept symbol is converted again, with a warning, when its input fingerprint changed (the converter's source hash, and for each input file its name, size and `.CHECKSUM` text or modification time), its marker is damaged or has the wrong shape, its folder does not hold exactly the recorded files, or a file is not the recorded size (a truncated file after a power cut). A partial of another dataset is refused; `--fresh` throws it away. Interrupt and failure messages say how many symbols were kept and to run the same command again. A symbol name must look like a symbol (`[A-Z0-9]{2,20}`) before anything is written.
- Order at the end (found by the review): the manifest, the rename, and only then the state is removed, so a failure at any point leaves either the whole partial or the whole dataset; a partial that holds work is never cleared (only one with no readable run record, which means a run killed before it started, and it says so).
- Checks: 457 dataset-prep tests and 52 probe tests green, lint and mypy clean, diff outside the folder empty. 21 resume tests, among them: failure and interrupt keep the finished symbols (one and two processes), the rerun converts only the rest and the tree equals a never-failed run, a changed input, another dataset's partial, creation time kept, a killed run's leftover folder, a damaged or wrong-shape marker, a missing, truncated, extra or path-escaping file, a crash in the last step (the partial stays whole, the rerun finishes it), the fingerprint following a `.CHECKSUM`. Break-it: throwing the partial away on failure turns the keep test red; restored.
- Review (fresh context, read-only): no critical; 2 high (the last-step order above, and no flush before the marker), 6 medium. Fixed: the two high ones, a stricter marker (types, entry shape, sizes, exact file set, no `..`), a stronger fingerprint, the symbol check, and the message that said "nothing was kept" after a damaged state. **Not changed:** there is no lock on the partial (two conversions into the same folder at once would delete each other's work: documented, do not do it); the checksums of the kept files are not re-verified on a resume (their sizes are; `check` verifies the finished dataset); anything in `<dataset>.partial` that is not a finished wanted symbol is removed (the folder belongs to the tool).
- Not verified: a resume on the real 17 GB input (not run; the owner's own run is the real test); behaviour when the machine really loses power (the flush-before-marker order is by design and was not tested by a real cut); `os.replace` of a directory over an empty directory on other file systems. **A conversion started with the version before this one wrote straight into the dataset folder: if it stops, delete that folder before the first run of this version.**
