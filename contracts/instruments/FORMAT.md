# Instrument seed file

Version 1 defines `instruments.json`, the list of tradable instruments. Dataset preparation (E2a.7) writes it; market-data-api (E4.1) reads it and loads it into its own database. The two share this file format, not code ([ADR-003](../../docs/agent/decisions/ADR-003-no-shared-code.md)).

## Where it lives

- At the root of a dataset folder, next to `manifest.json` (see [ticks/FORMAT.md](../ticks/FORMAT.md)).
- Optionally standalone, as the curated list of real instruments (E2a.7).

**Rule:** every symbol in a dataset's `manifest.json` has an entry in that dataset's `instruments.json`. The file may list more symbols than the dataset has. Inside a dataset folder, that dataset's `instruments.json` is the one that counts for it; a standalone curated list is only a source the writer (E2a.7) copies entries from. A dataset may ship a `disabled` instrument. An empty `instruments` array is valid on its own, but fails the rule above for any dataset with symbols. The reader (E4.1) decides how a reload treats symbols that are no longer in the file.

## File

UTF-8 JSON, one object:

| Field | Type | Rule |
|---|---|---|
| `formatVersion` | string | exactly `"1"` |
| `instruments` | array | sorted by `symbol` (plain code-point order), symbols unique |

Each item has exactly these fields, no others (`lotSize`, `minQty` and similar belong to the limit-order WPs, not here):

| Field | Type | Rule |
|---|---|---|
| `symbol` | string | `[A-Z0-9]{2,20}` |
| `name` | string | has at least one non-space character |
| `exchange` | string | has at least one non-space character |
| `currency` | string | `USD` (USDT-quoted pairs count as USD) |
| `tickSize` | string | a `Price8` decimal string (`^[0-9]+\.[0-9]{8}$`, as in the event schemas), greater than 0. Never a JSON number ([ADR-012](../../docs/agent/decisions/ADR-012-contract-conventions.md)) |
| `status` | string | `active` or `disabled` |
| `synthetic` | boolean | true for generated data (E2a.5); dashboards may label such symbols |

The first six fields are the `Instrument` schema of [openapi/market-data.yaml](../openapi/market-data.yaml). `synthetic` exists in the seed file only: the OpenAPI schema is unchanged, and whether to expose it is a decision for E4.1.

## Example

```json
{
  "formatVersion": "1",
  "instruments": [
    { "symbol": "BTCUSDT", "name": "Bitcoin / Tether", "exchange": "SYNTHETIC", "currency": "USD", "tickSize": "0.01000000", "status": "active", "synthetic": true }
  ]
}
```

## Checking

`node instruments/validate.mjs <file> [--manifest <manifest.json>]` validates the JSON Schema ([instruments.schema.json](instruments.schema.json)), then sortedness, unique symbols and `tickSize` > 0. With `--manifest` it also checks the rule above. `make test` runs it on [samples/valid](samples/valid) and on each file in [samples/invalid](samples/invalid) (the list is in the `instruments` target of the Makefile: add a new sample there), each with the manifest of `ticks/samples/valid`. Each must fail with its own reason; `missing-symbol.json` fails only with `--manifest`.
