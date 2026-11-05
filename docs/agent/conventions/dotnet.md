# .NET conventions

Applies to `identity-edge/auth/`, `identity-edge/gateway/`, `market-data/market-data-api/`, `trading/ledger/` and `trading/leaderboard/`. Decided in [ADR-002](../decisions/ADR-002-dotnet-vertical-slices.md). Target: .NET 10 (LTS), C# with nullable reference types on.

## Vertical slices

Code is organized **by feature, not by layer**. A slice is everything one use case needs (endpoint, request, response, validator, handler) in one folder. A change to "place a market order" touches one folder, not five layers.

Each service is laid out like this (the ledger shown as the example):
```
trading/ledger/
  Ledger.slnx                      solution (or .sln if tooling needs it)
  src/Ledger.Api/
    Program.cs                     wiring only: config, DI, middleware, Map<Area>Endpoints()
    Features/
      Orders/
        PlaceMarketOrder/
          PlaceMarketOrderEndpoint.cs    static Map(IEndpointRouteBuilder): route, auth policy, OpenAPI metadata
          PlaceMarketOrderRequest.cs     request and response records
          PlaceMarketOrderValidator.cs   FluentValidation AbstractValidator<Request>
          PlaceMarketOrderHandler.cs     the use case: a plain class with HandleAsync(request, ct)
        GetOrder/ …
        OrdersEndpoints.cs               MapOrdersEndpoints(): maps every slice in the area
      Portfolio/ …
    Domain/                        types shared by slices of THIS service only: entities, value objects (Money, Quantity), domain errors
    Infrastructure/                plumbing only: DbContext and migrations, Redis, Kafka, outbox relay, clock
  tests/Ledger.Tests/
    Features/Orders/PlaceMarketOrder/ …  tests mirror the slice folders
```

**Rules**

| Rule | Why |
|---|---|
| One folder per slice under `Features/<Area>/<UseCase>/`, with files named `<UseCase><Role>.cs` | find and change a feature in one place; easy for an agent to scope |
| Handlers are plain classes registered in DI (`AddScoped<PlaceMarketOrderHandler>()`); the endpoint resolves and calls it | no mediator indirection; a reader can follow the call with "go to definition" |
| A slice never calls another slice's handler. Shared logic moves to `Domain/` (pure rules) or `Infrastructure/` (I/O) | slices stay independent; a change to one never breaks another |
| Handlers use the `DbContext` directly. No repository or unit-of-work wrappers | EF Core already is both; wrappers hide the SQL we need to see on the money path |
| Explicit endpoint mapping (one `Map…Endpoints()` per area), no reflection scanning | wiring stays visible in `Program.cs` |
| Keep `Program.cs` thin: config validation, DI, middleware, endpoint mapping | startup is easy to read and test |
| One project per service (`*.Api`) plus one test project. Split only with an ADR | fewer moving parts; slices give the structure |

**When MediatR (or another mediator) may be added:** only when the same cross-cutting behavior (validation, a transaction, logging, idempotency) is copied into three or more handlers, *and* an endpoint filter or a small decorator cannot remove the duplication. That needs a new ADR, including the license: MediatR is commercially licensed since 2025.

## Endpoints, validation, errors
- Minimal APIs. Each endpoint declares its route, auth policy, and OpenAPI metadata that matches `contracts/`.
- **FluentValidation** (Apache-2.0): one validator per request, run by a shared endpoint filter, or called at the top of the handler (choose one per service and keep it). Validation failures return **400 ProblemDetails** with field errors in the shape `contracts/` defines (E0.5).
- Domain failures (insufficient cash, order not open) are typed results from the handler, mapped to ProblemDetails with a stable `type` URI and the right status (409, 422). Never throw for expected business outcomes.
- Unhandled exceptions go to the global exception handler and become a 500 ProblemDetails with no stack trace and no internals.

## Data access
- EF Core with Npgsql. Migrations live in each service's own Infrastructure folder. Every service has its own database or schema.
- **Money path (ledger):** an explicit transaction per command. Lock the account row with raw SQL (`SELECT … FOR UPDATE` via `FromSql`) or use the guard E6.12 chooses. Conditional state changes are written as `UPDATE … WHERE status = 'open'`, with the affected row count checked. Unique constraints back idempotency (one fill per order, unique idempotency key).
- Money columns are `bigint` (minor units) or `numeric(p,s)`. In C#, use the E6.3 Money and Quantity types. `decimal` only inside them, and **never** `double` or `float`.
- Reads that must be consistent (E8.1) run in one transaction, or as one query.
- Use `AsNoTracking()` for read-only queries.

## Async, DI, config
- `async` all the way down. Every handler takes a `CancellationToken`. No `.Result` or `.Wait()`.
- Options are bound to typed classes and validated at startup (`ValidateOnStart`).
- `TimeProvider` is injected for the clock. Never call `DateTime.UtcNow` directly in handlers.

## Testing
- xUnit, with plain `Assert` or Shouldly (BSD-3). Not FluentAssertions, which became commercial in v8.
- Integration tests through `WebApplicationFactory`, against real Postgres and Redis via Testcontainers (MIT). No in-memory EF provider for anything that touches SQL behavior (locks, constraints, `ON CONFLICT`).
- One test class per slice, named by behavior: `PlaceMarketOrder_rejects_sell_above_owned_quantity`.
- Concurrency tests (E6.2, E6.9, E6.12) run real parallel requests against a real database.

## Tooling
- `TreatWarningsAsErrors`, nullable enabled, and the built-in .NET analyzers at the recommended level.
- `dotnet format --verify-no-changes` in `make lint`.
- `make test` runs `dotnet test` for the service's solution.
- Pin the SDK with `global.json` in each service folder (first WP of each service).

## Gotchas
