# Angular conventions

Applies to `web/dashboard/`. Target: the current Angular major on the current Node LTS, pinned in E11.1 (`package.json` engines and `.nvmrc`).

## Layout
```
web/dashboard/
  src/app/
    core/            app-wide singletons: auth session, http interceptors, stream client, config
    features/
      market/        instrument search, instrument page, chart
      watchlist/
      trading/       order ticket, orders list
      portfolio/
      auth/          login, register
    shared/ui/       presentational components with no service dependencies
    api/             client generated from contracts/ OpenAPI. Never edited by hand
```

## Rules
| Rule | Why |
|---|---|
| Standalone components, lazy-loaded feature routes | small bundles; features stay independent |
| Signals for component and service state; RxJS only for streams (SSE, HTTP) at the edges | simple change detection; less subscription leakage |
| The API client is generated from `contracts/` and regenerated, never hand-edited | the UI cannot drift from the contract |
| Components hold no business rules. Money formatting and order rules live in feature services | testable without the DOM |
| Money arrives as integers in the contract's scale and is formatted only for display. No float arithmetic on money | same rule as the backend |
| One idempotency key per submit attempt, reused on retry (E11.7) | no double orders on a flaky network |
| The JWT is never put in a URL. SSE uses the stream ticket | tokens don't leak into logs and history |

## Testing
The CLI's default unit-test runner at E11.1. A fake `EventSource` for the stream client (E11.5). Tests cover the states of each component (loading, empty, error, success) and key interactions. End-to-end coverage comes from the E0.8 script.

## Tooling
The ESLint setup from the Angular CLI and Prettier. `make test` and `make lint` wrap the npm scripts. The build runs inside compose (E11.1).

## Gotchas
