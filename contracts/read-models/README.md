# Published market-data read models

Tick-writer owns the following read-only models. Only market-data-api and ledger may
read them, under the `marketdata_reader` database role (ADR-008).

## Latest price

Each symbol is a Redis hash at `price:latest:<SYMBOL>`:

| Field | Type |
| --- | --- |
| `price` | `Price8` decimal string |
| `tsUs` | microseconds since Unix epoch |
| `seq` | positive integer |

Tick-writer updates a hash only when its `(tsUs, seq)` tuple is newer than the stored
tuple.

Other Valkey keys that two services share (the stream ticket) are in [../redis/README.md](../redis/README.md).

## Bar views

The `ticks` database exposes `bars_1m`, `bars_5m`, and `bars_1d`. Each view has:

- `symbol` (`text`) and `bucket_start` (`timestamptz`, UTC);
- `open`, `high`, `low`, `close` (`bigint`, scale 8);
- `volume` (`bigint`, scale 8) and `trade_count` (`bigint`).

`final` is not stored: readers compute it as false when the bucket end is later than
the symbol's replay clock, which is the `tsUs` of `price:latest:<SYMBOL>` (not the wall clock,
[ADR-017](../../docs/agent/decisions/ADR-017-replay-clock.md)). A symbol with no latest-price key has no replay clock, so all its bars are final.
