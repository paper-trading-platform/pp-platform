# ADR-016: Authorization by permissions in the token, mapped from roles in auth only
<!-- agent-kit 1.7: template adr -->

Status: Accepted · Date: 2026-11-10

## Context
Until now, authorization was only implicit: two roles (`trader`, `admin`) in the JWT, the gateway rejecting non-admins on `/api/admin/*`, and ownership checks in each service. Three gaps:
- It is not written down whether services check anything themselves or trust the gateway. The ledger is reachable inside the compose network.
- It is not written down that `admin` grants no access to other users' data.
- There is no path for the admin features already in the backlog (ban and unban users, disable instruments) and E11b.1 (replay screen). With role checks, each new admin feature would mean finding and editing every `role == admin` check in every service.

No auth code exists yet (E1 hasn't started), so the model costs almost nothing to choose now.

## Options considered
| Option | Pros | Cons |
|---|---|---|
| Roles only, written down | no contract change | role names spread into the gateway and every service; a new admin feature means touching all checks |
| **Roles mapped to permissions, in the token** | checks name what they protect (`replay:control`); the role → permission mapping lives in one place (auth); a new feature adds a permission, not a rework | a small contract change; permission changes take effect at the next token refresh (at most 15 minutes) |
| Full RBAC (roles and permissions in a database, editable, groups) | flexible | far too much for one admin action and a two-month project |

## Decision
1. **Permissions, not roles, are what code checks.** Auth puts a `perms` claim (an array of strings) in every access token. The gateway and the services check permissions. No code outside auth compares role names. `roles` stays in the token and in responses for display only.
2. **One mapping, in auth.** The role → permission table lives only in identity-edge/auth (ADR-003: no shared code). The **catalogue** of permission names is a contract: the `Permission` enum in `contracts/openapi/common.yaml`. Every operation that needs one declares it in its OpenAPI security requirement (`bearer: [replay:control]`).
3. **Names** are `<area>:<action>`, lower case. The initial catalogue:

   | Permission | Allows | Granted by |
   |---|---|---|
   | `orders:write` | placing and cancelling one's own orders (E6.5, E6.8, E6.9) | `trader` |
   | `replay:control` | everything under `/api/admin/replay` (E2.5, E11b.1) | `admin` |

   Reserved for the backlog, and not issued until their WP lands: `users:manage` (ban and unban), `instruments:manage` (disable and enable).
4. **What needs a permission:** actions that are privileged, or that an account could be barred from (trading, so a later "freeze" removes one permission). Reading one's own data (account, orders, positions, watchlists) and editing one's own watchlists need only a valid token, plus ownership.
5. **Ownership is separate, and always checked by the owning service:** a resource belongs to the token's `sub` (account id = user id, ADR-012). Another user's resource gives 404. **No permission grants access to another user's data**, `admin` included.
6. **Defense in depth:** the gateway enforces each route's permission (E12.2), **and** the owning service checks the same permission on its privileged operations. Both verify the JWT locally with auth's keys, so the ledger never trusts a request just because it came through the network.
7. **Deny by default:** an operation is either listed as public on purpose (`security: []`) or requires a valid token. A contract check enforces this.
8. **Between services**, nothing changes: the internal token (`X-Internal-Token`), never user permissions.
9. **Seeded users:** the admin seeded by E1.1 gets the roles `trader` and `admin`, so it can trade in demos. New users get `trader`.

## Consequences
- Contract WP **E0.12** adds `permissions` to the token response and `/me`, the `Permission` enum, and per-operation permissions, and releases contracts/v0.3.0 (a git tag).
- E1.3 and E1.4 issue `perms`; E12.2 enforces permissions per route; E2.5, E6.5, E6.8 and E6.9 check them in the service too.
- Revoking a permission takes effect within one access-token lifetime (15 minutes). That's acceptable for a paper-trading platform; a later "ban" can also revoke the refresh tokens.

## Amendment (2026-12-13, E17.1, [ADR-018](ADR-018-admin-in-core.md))
- **Point 3:** `users:manage` and `instruments:manage` are no longer reserved. They are issued to the `admin` role since contracts/v0.6.0 (E17.1); auth starts issuing them in E17.2.
- **Point 5, narrowed for one permission:** `users:manage` lets its holder see other users' **identity fields** (id, email, roles, status, created and banned times) through the admin user API, because finding a user to ban needs them. It still grants no access to another user's trading data (account, orders, positions, fills), and nothing else changes: every other permission, `admin` included, sees only its own user's data. The contract pins the fields (`AdminUser`, rule 8 of `contracts/openapi/check.mjs`).
- **A ban is checked live for admin calls:** auth refuses every `users:manage` operation when the caller's own status is not `active`, read from its user table on each request, so a banned admin's unexpired token cannot undo the ban.

## Revisit if
Permissions need to differ per resource (for example "manage only this instrument"), or there are more than about ten of them. Then consider scoped grants or a policy engine.
