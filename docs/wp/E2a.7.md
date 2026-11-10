# WP E2a.7: Instrument seed
Epic E2a, layer 1, size S, type logic
Status: Draft, approved by the owner 2026-11-10
Base tag: `wp/E2a.7-base` (set when E2a.1, E0.14 and E0.16 are merged)
Critical area: none
Build mode: autonomous-TDD (default for `logic`)

## Goal
A curated instrument list for the 30 to 50 real symbols, and a command that writes a contract-valid `instruments.json` (E0.14) for any dataset, synthetic symbols included.

## Domain
`market-data/dataset-prep/` (excluding `probe/`).

## Inputs
- E0.14 (`contracts/instruments/FORMAT.md`, schema, samples) via the pinned release `contracts/v0.4.0` (E0.16).
- E2a.1 (reading a dataset's manifest).
- The probe report from E2a.8, if ready: it decides whether the real list is crypto (plan A, C) or US equities (plan B). If it is not ready, build the list for plan A and record the assumption.

## What to build
1. `src/dataset_prep/instruments/curated.json`: 30 to 50 real symbols in the E0.14 format, `synthetic: false`, sorted. Names and tick sizes from the exchange's public documentation, with the source noted in a README next to it. Currency `USD` (USDT pairs are treated as USD, as in the E0.5 example; say so in the README).
2. `dataset-prep instruments curated --out <file>`: writes the curated list.
3. `dataset-prep instruments from-dataset <dataset-dir>`: writes `<dataset-dir>/instruments.json` with one entry per manifest symbol: curated entry if known; otherwise a synthetic entry (`name` "Synthetic <SYMBOL>", `exchange` `SYNTHETIC`, a default tick size of `0.01000000`, `synthetic: true`).
4. A schema check in the tests against the contract schema from the pinned release.

## Out of scope
The 500-symbol scale (E13.1). Loading into a database (E4.1).

## Acceptance checks
All commands run in `market-data/dataset-prep/`.

| # | Command | Expected |
|---|---|---|
| 1 | `make test` | green; the curated file and every generated file validate against the E0.14 schema; `from-dataset` on the E0.2 valid sample and on an E2a.5 dataset covers exactly the manifest's symbols; output is deterministic (sorted, same bytes twice) |
| 2 | `uv run dataset-prep instruments curated --out /tmp/i.json` | a file with 30 to 50 entries |
| 3 | `make lint` | clean |
| 4 | `git -C .. diff --stat wp/E2a.7-base -- . ':!dataset-prep'` | empty |

## Hidden checks
1 schema check against a symbol set the agent has not seen.

## Constraints
- `tickSize` is a decimal string; never a float.
- Stay inside the domain folder (diff rule as in the template).

## Pitfalls from the design
- The 500-symbol scale is a load-test multiplication (E13.1), not real data.
- Do not invent exchange data: if a tick size is not in a public source, leave the symbol out and note it.

## Result
<!-- Filled in when the WP is merged. -->
