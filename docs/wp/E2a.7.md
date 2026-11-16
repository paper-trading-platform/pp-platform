# WP E2a.7: Instrument seed
Epic E2a, layer 1, size S, type logic
Status: Done (2026-11-16; hidden check pending the owner, optional)
Base tag: `wp/E2a.7-base` (set when E2a.1, E0.14 and E0.16 are merged)
Critical area: none
Build mode: autonomous-TDD (default for `logic`)

## Goal
A curated instrument list for the real symbols (10 for the first dataset, by the owner's decision of 2026-11-15; more later), and a command that writes a contract-valid `instruments.json` (E0.14) for any dataset, synthetic symbols included.

## Domain
`market-data/dataset-prep/` (excluding `probe/`).

## Inputs
- E0.14 (`contracts/instruments/FORMAT.md`, schema, samples) via the pinned release `contracts/v0.4.0` (E0.16).
- E2a.1 (reading a dataset's manifest).
- The probe report from E2a.8, if ready: it decides whether the real list is crypto (plan A, C) or US equities (plan B). If it is not ready, build the list for plan A and record the assumption.

## What to build
1. `src/dataset_prep/instruments/curated.json`: 30 to 50 real symbols in the E0.14 format, `synthetic: false`, sorted. Names and tick sizes from the exchange's public documentation, with the source noted in a README next to it. Currency `USD` (USDT pairs are treated as USD, as in the E0.5 example; say so in the README).
2. `dataset-prep instruments curated --out <file>`: writes the curated list.
3. `dataset-prep instruments from-dataset <dataset-dir>`: writes `<dataset-dir>/instruments.json` with one entry per manifest symbol: curated entry if known; otherwise, in a synthetic dataset only, a synthetic entry (an unknown symbol in a real dataset is an error); the entry is (`name` "Synthetic <SYMBOL>", `exchange` `SYNTHETIC`, a default tick size of `0.01000000`, `synthetic: true`).
4. A schema check in the tests against the contract schema from the pinned release.

## Out of scope
The 500-symbol scale (E13.1). Loading into a database (E4.1).

## Acceptance checks
All commands run in `market-data/dataset-prep/`.

| # | Command | Expected |
|---|---|---|
| 1 | `make test` | green; the curated file and every generated file validate against the E0.14 schema; `from-dataset` on the E0.2 valid sample and on an E2a.5 dataset covers exactly the manifest's symbols; output is deterministic (sorted, same bytes twice) |
| 2 | `uv run dataset-prep instruments curated --out /tmp/i.json` | a file with 10 entries (the owner's first 10 symbols) |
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
Merged 2026-11-16 into pp-market-data `main` as `2328239` (squash, pushed; `ci`, `secrets` and `contracts-pin` green). Branch `wp/E2a.7-instruments` kept. Built on the Windows machine.
- Checks 4 of 4 (check 2 with the 10-entry count, see Deviations): (1) `make test`: 396 tests pass (and the probe's 52); the curated file and every generated file validate against the E0.14 JSON schema (a copy of the v0.4.0 schema and its `Price8` definition is in `tests/fixtures/instruments/`, checked with `jsonschema`), and the three rules the schema cannot say (sorted, unique, tick size above zero) are asserted in the tests; `from-dataset` covers exactly the manifest's symbols on the E0.2 valid sample, on a synthetic E2a.5 dataset (SYN001 to SYN003 given out of order) and on a real dataset made from the committed Binance sample; the output is sorted and byte-identical when written twice, also across two different datasets with the same symbols; no JSON number with a fraction anywhere in the output; (2) `dataset-prep instruments curated --out /tmp/i.json`: a file with 10 entries, accepted by `node contracts/instruments/validate.mjs`; (3) `make lint` clean (ruff, format, strict mypy, and the probe's); (4) diff outside `dataset-prep/` empty.
- **Cross-checks with the contract's own validator** (`node contracts/instruments/validate.mjs <file> --manifest <manifest>`, which also checks that every manifest symbol has an entry): the curated file, a synthetic dataset, the E0.2 valid sample, and the real trial dataset (BTCUSDT and ADAUSDT, 27 million rows): all `ok`.
- **The data is not invented.** The tick sizes come from Binance's public `exchangeInfo` (`PRICE_FILTER.tickSize`, `data-api.binance.vision`, no key, one request, read 2026-11-16, all 10 symbols `TRADING`): BTCUSDT, ETHUSDT, BNBUSDT, SOLUSDT 0.01; ADAUSDT, XRPUSDT, TRXUSDT 0.0001; LINKUSDT, AVAXUSDT 0.001; DOGEUSDT 0.00001. Cross-check against the downloaded trades: 100,000 trades from the oldest month (2025-11) and 100,000 from the newest (2026-10) of every symbol, 2,000,000 prices, none off its tick grid. A test also checks the 500 real BTCUSDT prices of the committed sample. The names are written by hand. `src/dataset_prep/instruments/README.md` records the source and the USDT-as-USD note.
- What was built: `dataset_prep.instruments` (`load_curated`, `build_for_dataset`, `check_doc`, `dumps`) with `curated.json` and its README as package data, and the commands `dataset-prep instruments curated --out <file>` and `dataset-prep instruments from-dataset <dir> [--curated <file>]`.
- Rules for a dataset's entries: a symbol in the curated list gets that entry, and `synthetic` is forced to `true` when the dataset itself is synthetic (the data is generated, whatever the name); an unknown symbol in a synthetic dataset gets "Synthetic <SYMBOL>", exchange `SYNTHETIC`, tick size `0.01000000`, `synthetic: true`; an unknown symbol in a **real** dataset is an error naming the symbol, and nothing is written.
- Review: not run (small diff, size S; the data is cross-checked against 2,000,000 real prices and the contract's validator). Break-it check: not required.
- Deviations from the spec: (a) the curated list has **10** entries, not 30 to 50, by the owner's decision of 2026-11-15 (10 symbols first, more later), so check 2 expects 10; (b) an unknown symbol in a real dataset is an error instead of a synthetic entry, because a real instrument must not be invented (the spec pitfall "do not invent exchange data"); (c) a curated symbol in a synthetic dataset is marked `synthetic: true`.
- Assumptions (autonomous-TDD): plan A (crypto) as the spec says when the probe is not decisive; the probe did recommend plan A; `exchange` is `Binance`; `from-dataset` overwrites an existing `instruments.json` (the same bytes come out); tick sizes change rarely but can: they are the values of 2026-11-16, not necessarily those of 2025-11 (the sampled prices of both ends of the data sit on the same grid).
- New dependencies (dev only): `jsonschema` (MIT) with `referencing`, `rpds-py` and `attrs` (MIT), and `types-jsonschema` (Apache-2.0, typeshed stubs). No runtime dependencies.
- Not verified: how market-data-api (E4.1) reads the file (it does not exist yet); the hidden check, 0/1 not run (optional): a schema check against a symbol set the agent has not seen.
