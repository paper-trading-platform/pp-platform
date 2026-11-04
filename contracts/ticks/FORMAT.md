# Tick file format

Version 1 defines a replayable market-tick dataset. Dataset preparation writes it; ingestion reads it.

## Layout

```
<dataset>/
  manifest.json
  <SYMBOL>/
    <SYMBOL>-<YYYY-MM-DD>.csv.gz
```

`SYMBOL` is upper-case `[A-Z0-9]{2,20}`. Every `.csv.gz` tick file must be listed in `manifest.json`; unlisted files are invalid. The file date is the UTC calendar day of every row in that file.

## CSV files

Files are gzip-compressed UTF-8 text with LF (`\n`) line endings, comma separators and no quoting. A field must not contain a comma. The first line is exactly:

```text
symbol,ts_us,seq,price,qty,side
```

| Column | Format | Rule |
|---|---|---|
| `symbol` | upper-case symbol | Equals the containing file's symbol. |
| `ts_us` | decimal integer | Microseconds since the Unix epoch, UTC; within the file's UTC day. |
| `seq` | positive decimal integer | Starts at 1 for the symbol's first row in the dataset, then increments by 1 across that symbol's files in date order. |
| `price` | decimal string | Greater than zero, exactly 8 fractional digits. |
| `qty` | decimal string | Greater than zero, exactly 8 fractional digits. |
| `side` | enum | `buy`, `sell`, or `unknown`: the aggressor side. |

Rows sort by (`ts_us`, `seq`): timestamps never decrease and sequence numbers strictly increase. Price and quantity are decimal strings, never binary floating-point values.

## Manifest

`manifest.json` validates against [`manifest.schema.json`](manifest.schema.json), JSON Schema draft 2020-12. It contains:

- `formatVersion`: `"1"`.
- `datasetId`: a non-empty dataset identifier.
- `createdAt`: RFC 3339 creation time.
- `source`: `binance-aggtrades`, `bars-bridge`, or `synthetic`.
- `synthetic`: whether the source is synthetic; `seed`: an integer or `null`.
- `priceScale` and `qtyScale`: both `8`.
- `symbols`: each symbol and its files, including the relative forward-slash `path`, date, row count, first/last sequence and timestamp, and SHA-256 of the compressed `.gz` bytes.

The manifest is a complete index: a missing listed file, an unlisted tick file, or metadata that disagrees with its file is invalid.

## Multi-symbol replay order

Readers stream one reader per symbol, then merge rows by (`ts_us`, `symbol`, `seq`). Equal timestamps from different symbols sort by symbol name.

## Validation

Run from `contracts/`:

```bash
node ticks/validate.mjs ticks/samples/valid
```

The validator streams each gzip file line by line and returns `OK <n rows>` on success. On failure it writes one or more `<file>:<line>: <reason>` lines and exits with status 1.

## Sample fixtures

The committed fixtures are synthetic and deterministic; they do not come from Binance or another external source. [`generate-samples.mjs`](generate-samples.mjs) creates the valid dataset (two symbols, two UTC days, twenty rows per file), calculates each compressed file's SHA-256, then copies and changes one condition for each invalid dataset.

Regenerate them from `contracts/` with:

```bash
make generate-samples
```

The generator sets all timestamps, prices, quantities, sides and the seed in source. It regenerates manifest metadata after CSV mutations, except where the test deliberately makes manifest metadata invalid.
