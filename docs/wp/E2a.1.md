# WP E2a.1: Tick file library
Epic E2a, layer 1, size S, type logic
Status: Ready (approved by the owner 2026-11-10; inputs merged)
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
<!-- Filled in when the WP is merged. -->
