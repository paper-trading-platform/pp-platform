# <Project name>

<!-- Two sentences: what this is, who it serves, where it runs. An agent reads this first in every session, so it must be true and short. Keep the whole file under ~70 lines; details belong in docs/agent/. -->
<What it is and who it is for.> <Where it runs and how people reach it.>

## Non-negotiable rules
<!-- 5–8 rules. Each must be concrete enough that a reviewer can point at a line and say "this breaks rule 3". Prefer rules a tool enforces, and say which tool. No "write clean code". Include the reason when it isn't obvious. -->
- <e.g. Never bind to anything but 127.0.0.1; the app is published only through the reverse proxy.>
- <e.g. Business logic lives in services, never in route handlers (see conventions.md).>
- <e.g. No `any` / no `unwrap` outside tests — enforced by eslint / clippy.>
- <e.g. Secrets are read from the environment only; never committed, never logged.>
- New dependencies: permissive licenses only (MIT, Apache-2.0, BSD, ISC); anything else needs the owner's OK and an ADR.

## Commands
<!-- The exact commands, copy-pasteable. The gate is what must pass before a PR. -->
```bash
<install>      # first-time setup
<dev>          # run locally
<test>         # all tests
<lint>         # lint + format check
<typecheck>    # type check
```
Gate before any PR: `<test> && <lint> && <typecheck>`

## Where things are
<!-- If the project keeps some docs elsewhere, write the real path here; skills follow this map over the defaults. -->
Docs structure: agent-kit 1.7
- Product, what it does, how it fits: `docs/agent/product.md`
- Project terms: `docs/agent/glossary.md`
- Critical areas (extra care when changing): `docs/agent/critical.md`
- External services: `docs/agent/integrations/`
- Environment and how to run: `docs/agent/context.md`
- Architecture and module map: `docs/agent/architecture.md`
- Code rules and tooling: `docs/agent/conventions.md`
- What to test and how: `docs/agent/testing.md`
- Release, deploy, rollback: `docs/agent/release.md`
- UI design rules: `docs/agent/design.md`
- Decisions and why: `docs/agent/decisions/` (do not re-argue an accepted ADR; propose a new one)
- How each feature works now: `docs/agent/features/` (read only the one you touch)
- Plans, history, reports: `docs/agent/changes/`
- Current state and next step: `docs/agent/CURRENT_STATE.md`

## How we work
- Read `docs/agent/CURRENT_STATE.md` at the start of a session; update it before you stop.
- Size the change first (tiny / bug / normal / big / spike) and use the matching docs.
- Keep docs true in the same change that makes them true. A doc that contradicts the code is a bug.
- Verify before you claim: run it, test it, read the output. Say plainly what you did not verify.
- Ask before anything outward-facing or hard to undo: pushing, deploying, posting, deleting data, starting long-running services.
