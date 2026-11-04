# ADR-012: Contract conventions: decimal strings on the wire, JSON events, CSV.gz tick files, account id = user id
<!-- agent-kit 1.7: template adr -->

Status: Accepted · Date: 2026-11-04

## Context
Layer 0 freezes the contracts: the tick format (E0.2), the event schemas (E0.3) and OpenAPI (E0.5). Several representations must be chosen once for Go, .NET, Python and the browser. JavaScript numbers lose precision above 2^53.

## Options considered
| Question | Options | Chosen |
|---|---|---|
| Money, price and quantity in JSON | decimal strings at a fixed scale; raw integers as numbers; raw integers as strings | **decimal strings at a fixed scale** |
| Event encoding | JSON with JSON Schema; Avro or Protobuf with a registry | **JSON + JSON Schema** (no registry to run) |
| Tick files | CSV.gz per symbol per day; Parquet; JSON Lines | **CSV.gz per symbol per day + JSON manifest** |
| Accounts | account id = user id; separate ids | **account id = user id** |

## Decision
- **Decimal strings** carry money, price and quantity in every JSON body, event and tick file. Each has exactly its [ADR-010](ADR-010-money-representation.md) scale:
  - price and quantity have 8 decimals ("65432.10987654");
  - cash has 6 decimals ("100000.000000").

  The pattern is enforced by the schemas: an optional minus sign for cash only, digits, a dot, and exactly the scale's digits. Parsing into integers is exact (the E6.3 `Parse`), never through a float.
- **Times:**
  - ticks and events carry `tsUs`, microseconds since the Unix epoch as a JSON integer (always below 2^53);
  - API timestamps are RFC 3339 UTC strings.
- **Events** are JSON with a common envelope: `eventId` (a UUID), `type`, `version` (an integer), `occurredAt` and `payload`. Consumers ignore unknown fields. A breaking change gets a new `version`, and consumers accept both until the old one is gone.
- **Tick files:**
  - layout: `<dataset>/<SYMBOL>/<SYMBOL>-<YYYY-MM-DD>.csv.gz`;
  - content: a header line, UTF-8, LF line endings, rows sorted by (`ts_us`, `seq`);
  - `<dataset>/manifest.json` lists every file with its row count, its first and last `seq` and timestamp, and its sha256, plus the scales, the source and the synthetic flag.
- **Account id = user id**: the auth user's UUID (the token's `sub`) is the ledger account id. `order-events` are keyed by it, and the stream gateway routes by the user id in the ticket.

## Consequences
- Every service parses decimal strings into its own integer types (ADR-003). Their tests reuse the E6.3 example table.
- The dashboard never does float arithmetic on these values; it formats the strings.
- One account per user. Several accounts per user would need a new ADR and a contract version.

## Revisit if
Event volume makes JSON the bottleneck (E13 measures it), or a feature needs several accounts per user.
