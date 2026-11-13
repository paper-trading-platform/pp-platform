# WP E2a.1: Tick file library
Epic E2a, layer 1, size S, type logic
Status: Done (2026-11-13; hidden checks pending the owner run, optional)
Base tag: `wp/E2a.1-base` (E0.2 is merged; set it on pp-market-data `main`)
Critical area: none
Build mode: autonomous-TDD (default for `logic`)

## Goal
One Python reader and writer of the E0.2 tick file format (CSV.gz files plus `manifest.json`) that every adapter and generator uses, with exact round-trips.

## Domain
`market-data/dataset-prep/` (repo pp-market-data), excluding `probe/` (E2a.8). This is the folder's first WP, so it creates the package skeleton.

## Inputs
- E0.2: `contracts/ticks/FORMAT.md`, `manifest.schema.json`, `samples/valid` and the invalid samples (read from the pinned contracts release, copied into `tests/fixtures/` with their source noted).
- [conventions/python.md](../agent/conventions/python.md), `market-data/dataset-prep/AGENTS.md`.

## What to build
1. Skeleton: `pyproject.toml` (package `dataset_prep`, Python 3.13), `uv.lock`, `.python-version`, `src/dataset_prep/`, `tests/`, Makefile (`test` → `uv run pytest`, `lint` → ruff and strict mypy or pyright).
2. `dataset_prep.tickfile`:
   - `Tick`: frozen dataclass with `symbol: str`, `ts_us: int`, `seq: int`, `price: int` (scale 8), `qty: int` (scale 8), `side: Literal['buy','sell','unknown']`.
   - `parse_decimal8(s) -> int` and `format_decimal8(n) -> str`: exact, `Decimal`-free if possible, reject anything not exactly 8 fractional digits or ≤ 0.
   - `write_dataset(path, dataset_id, source, synthetic, seed, ticks_by_symbol, created_at)`: splits by UTC day, writes the gzip CSVs (deterministic gzip header: `mtime=0`, no filename), computes row counts, first/last seq and ts, SHA-256, and writes `manifest.json` with sorted keys.
   - `read_dataset(path) -> iterator` per symbol, streaming, and `validate_dataset(path) -> list[Problem]` with `<file>:<line>: <reason>` messages in the same spirit as `contracts/ticks/validate.mjs`.
3. A CLI entry `dataset-prep validate <dir>` (exit 0 / 1).

## Out of scope
Adapters (E2a.2, E2a.4), the generator (E2a.5), the quality report (E2a.6: counts and gap statistics), instruments (E2a.7).

## Acceptance checks
All commands run in `market-data/dataset-prep/`.

| # | Command | Expected |
|---|---|---|
| 1 | `make test` | green; includes `test_roundtrip_valid_sample_is_byte_identical` (read the E0.2 valid sample, write it again, every `.gz` and the manifest are byte-identical), one test per E0.2 invalid sample (rejected with its reason), and property tests (Hypothesis) that `format_decimal8(parse_decimal8(s)) == s` and write→read returns the same ticks |
| 2 | `make lint` | clean |
| 3 | `uv run dataset-prep validate tests/fixtures/ticks/valid` | `OK <n rows>`, exit 0 |
| 4 | `grep -rn "float" src/dataset_prep/tickfile*` | no output |
| 5 | `git -C .. diff --stat wp/E2a.1-base -- . ':!dataset-prep'` | empty |

## Hidden checks
1 property test, 1 invalid dataset not among the E0.2 samples.

## Constraints
- Money is never a float. Prices and quantities are `int` at scale 8.
- No network access in tests.
- Stay inside the domain folder. The diff outside it may contain only this spec, `docs/agent/CURRENT_STATE.md`, `docs/agent/ROADMAP.md` and `docs/agent/devflow/friction-log.md`.

## Pitfalls from the design
- **Every type:** byte-identical means the gzip header too; Python's `gzip` writes the mtime and filename unless told not to. If the E0.2 samples were written by Node's zlib with different compression settings, round-trip equality is on the decompressed CSV plus a recomputed manifest: decide by reading the samples, and record which in the Result.
- `seq` continues across a symbol's files in date order; the writer must not restart it per day.
- A day split uses UTC, never local time.

## Result
Merged 2026-11-13 into pp-market-data `main` as `45ef652` (squash), plus a CI-only commit `b97fe10`; `ci`, `secrets` and `contracts-pin` green on `b97fe10`. Branch `wp/E2a.1-ticks` kept. Built on the Windows machine.
- Checks 5 of 5: (1) `make test`: 107 tests pass (and the probe's 52, which `make test` in `dataset-prep/` now also runs); (2) `make lint`: ruff, ruff format and strict mypy clean, for this project and the probe; (3) `uv run dataset-prep validate tests/fixtures/ticks/valid` prints `OK 80 rows`, exit 0; (4) `grep -rn "float" src/dataset_prep/tickfile*` prints nothing (exit 1); (5) diff outside `dataset-prep/` against the base tag is empty (the CI commit is after the merge, see Deviations).
- What was built: `dataset_prep.tickfile` (`Tick`, `parse_decimal8`, `format_decimal8`, `write_dataset`, `read_dataset`, `read_manifest`, `validate_dataset`, `Problem`, `total_rows`) and the `dataset-prep validate <dir>` command (exit 0 valid, 1 invalid; a bad command line exits 2 from argparse). The E0.2 samples are copied into `tests/fixtures/ticks/` with `SOURCE.md`.
- **Byte-identical round trip, decided from the samples:** the E0.2 `.gz` files come from Node's zlib. Python's zlib gives a payload one byte longer for the same text at every level and memLevel I tried, so the samples' bytes cannot be reproduced. The round-trip test therefore compares the decompressed CSV of every file and the manifest with sha256 set aside (`test_roundtrip_valid_sample_csv_is_byte_identical`), and a second test proves our own output is byte-identical across two writes (`test_write_is_deterministic_byte_identical`; gzip header with no mtime, no filename, no flags). The spec's test name `test_roundtrip_valid_sample_is_byte_identical` is not used because it would be untrue. The manifest sorts keys (the sample's does not), so the manifest text differs but its content is equal.
- Cross-checks outside the tests: the contract's Node validator accepts our writer's output (`OK 80 rows`), and it reports the same number of problems as ours on all 11 invalid samples.
- Review (fresh context, subagent, diff + spec + format + folder rules): critical none, high none. Medium, fixed with tests: the validator could raise (a `ts_us` or `seq` over 4300 digits, a deeply nested manifest, an unreadable file); leading zeros such as `095000.00000000` were accepted where validate.mjs rejects them; a failed write could leave `manifest.json` behind. Also fixed: handle release on an error, hashing a day file in chunks instead of reading it whole, a type check so only `Tick` objects are written, a directory named like a tick file no longer counts as one, and a malformed manifest now raises `ValueError` from `read_dataset`. Not fixed (low): the reader does not check seq continuity, day bounds, hashes or counts (its docstring says to validate first); a file with CRLF or a missing header line is accepted by the reader; `mkdir(parents=True)` can leave new parent folders after a failed write; compressed bytes (and so the manifest sha256) can differ between zlib builds, so cross-machine determinism of the hashes is not proven; `datetime.fromisoformat` rejects the leap second `23:59:60` that RFC 3339 allows; the validator is stricter than validate.mjs on a few exotic manifest values (a seed beyond 2^53, a date-only `createdAt`, `"rows": 20.0`).
- **Finding in the contract (E0.2), not fixed here:** `contracts/ticks/validate.mjs` rejects prices and quantities whose first fractional digit is non-zero, for example `0.50000000` or `0.10000000` (its `POSITIVE_DECIMAL_8` pattern). FORMAT.md allows them, and real data has them (a quantity of 0.5 BTC). Our validator accepts them. A contract change is its own WP: fix `validate.mjs`, add a valid sample with such a value, release a new contracts tag. Until then, do not use the Node validator on real datasets.
- Break-it check: not required (no critical area).
- Deviations: (a) the test name above; (b) `make test` and `make lint` in `dataset-prep/` also run the probe's gate (Makefile edit inside the folder); (c) after the merge, pp-market-data's `ci` went red because the runner had no `uv`. The owner approved fixing it with one CI-only commit to `.github/workflows/ci.yml` (adds `astral-sh/setup-uv` v10.3.3, MIT, pinned by SHA), outside this WP's folder.
- Assumptions: seq is supplied by the caller and must be exactly 1, 2, 3 per symbol (the writer refuses otherwise rather than renumbering); the writer never overwrites a non-empty folder and removes what it wrote when it fails; leading zeros in a decimal are invalid; gzip level 6; `createdAt` is passed in by the caller (no clock inside the library).
- New dependencies: dev only: pytest (MIT), hypothesis (MPL-2.0), ruff (MIT), mypy (MIT). No runtime dependencies. CI: astral-sh/setup-uv (MIT).
- Not verified: Linux or macOS (only Windows 11 and the Linux CI runner for lint and tests); the `dataset-prep` console script on another OS (the test that launches it looks for `dataset-prep.exe` on Windows and `dataset-prep` elsewhere, and CI ran it on Linux). Hidden checks: 0/2 not run (optional): one property test and one invalid dataset not among the E0.2 samples.
