# ADR-002: .NET services use vertical slices with Minimal APIs, no mediator
<!-- agent-kit 1.7: template adr -->

Status: Accepted · Date: 2026-11-03

## Context
Five .NET services (auth, gateway, market-data-api, ledger, leaderboard) are built mostly by agents, one WP at a time. Layered architectures spread one use case across controllers, services, repositories and mappers. That makes a WP touch many files and hides the SQL that matters on the money path.

## Options considered
| Option | Pros | Cons |
|---|---|---|
| Vertical slices, Minimal API, one folder per use case, plain handler classes | a WP touches one folder; easy to read and review; no hidden dispatch | some duplication across slices |
| The same with MediatR | pipeline behaviors for cross-cutting concerns | indirection; commercial license since 2025 |
| Clean or onion layers with repositories | familiar | many files per change; repositories hide EF Core and locking |
| Controllers per feature | familiar | more ceremony than Minimal APIs |

## Decision
Vertical slices. `Features/<Area>/<UseCase>/` holds the endpoint, the request and response, the FluentValidation validator and a plain handler class registered in DI. Endpoints are Minimal APIs, mapped explicitly per area. A service's shared rules live in its `Domain/` folder, and its plumbing in `Infrastructure/`. A slice never calls another slice. Data access is EF Core used directly in handlers (no repositories), with raw SQL for row locks and conditional updates. Errors are ProblemDetails in the shape defined in `contracts/`. Details: [conventions/dotnet.md](../conventions/dotnet.md).

## Consequences
- No MediatR, no AutoMapper, no repository layer. Adding a mediator needs a new ADR. The trigger: the same cross-cutting code sits in three or more handlers, and an endpoint filter can't remove it.
- Tests mirror the slice folders and run against real Postgres and Redis.

## Revisit if
Cross-cutting duplication grows past what endpoint filters can handle, or a service grows past about 30 slices and needs splitting.
