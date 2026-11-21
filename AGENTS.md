# Paper-trading platform

A paper-trading platform: users register, watch replayed market prices update live, and place paper market and limit orders against 100,000 virtual USD. It is a university course project with Go, .NET, Python and Angular services, in five repos: this umbrella, **pp-platform**, plus four domain repos cloned inside it (`market-data/`, `trading/`, `identity-edge/`, `web/`; [ADR-015](docs/agent/decisions/ADR-015-domain-repos-with-umbrella.md)). Always work from this umbrella folder. Everything runs locally from docker-compose, then on a local Kubernetes cluster (kind).

Read [docs/CONSTITUTION.md](docs/CONSTITUTION.md) first: goals, principles, how work flows, and how the dev flow improves. Each folder has its own `AGENTS.md` with its scope, strategy, work packages and gate.

## Non-negotiable rules
- One work package (WP), one component folder. Edit only the folder named in the WP spec (`docs/wp/<ID>.md`); everything else is read-only. Run git in the repo that owns that folder (`node scripts/repos.mjs repo-of <folder>`). A contract change is its own WP.
- Money is never a float: integers in fixed scales or `NUMERIC`, in every language. Enforced by review and E6.3 property tests.
- Services share no code, only `contracts/` ([ADR-003](docs/agent/decisions/ADR-003-no-shared-code.md)). No service reads another service's storage, except the read models tick-writer publishes in `contracts/` ([ADR-008](docs/agent/decisions/ADR-008-published-read-models.md)).
- Every consumer tolerates redelivery (idempotent keys, `ON CONFLICT DO NOTHING`, conditional updates), and a test proves it.
- .NET services use vertical slices, Minimal APIs and one folder per feature. No MediatR, no repository layer, no AutoMapper ([ADR-002](docs/agent/decisions/ADR-002-dotnet-vertical-slices.md)).
- Secrets come from the environment only: never committed, never logged. `.env` is gitignored; `.env.example` lists the names. **Stage files by name** (`git add <paths>`), never `git add -A` or `git add .`, and check `git status` before every commit: untracked files in the tree may be someone's keys.
- Never invent requirement text (FR-x); the requirements document is not in the repo yet.
- New dependencies: permissive licenses only (MIT, Apache-2.0, BSD, ISC, MPL-2.0). Anything else needs an ADR.

## Commands
```bash
make clone         # first time: clone the four domain repos into place (repos.json)
make status        # branch and state of every repo
make up            # start the dev stack (planned: E0.4)
make test          # every folder's tests (each folder's own `make test`)
make -C trading/ledger test   # one folder only
```
Gate before any PR: `make -C <wp folder> test` green, plus the WP's acceptance checks in `docs/wp/<ID>.md`.

## Where things are
Docs structure: agent-kit 1.7
- Constitution (goals, principles, flow): `docs/CONSTITUTION.md`
- User guide for people (setup, daily loop, commands): `docs/USER-GUIDE.md`
- Repos and how they join: `repos.json`, `repos.lock.json`, `scripts/repos.mjs` ([ADR-015](docs/agent/decisions/ADR-015-domain-repos-with-umbrella.md))
- Roadmap hub, the short version with links: `docs/agent/ROADMAP.md`
- Full build roadmap (every epic and WP): `docs/roadmap/build-roadmap.md`
- WP specs and their template: `docs/wp/`
- Requirements (placeholder until the owner adds them): `docs/requirements/`
- Open questions (undecided, with defaults): `docs/agent/open-questions.md`
- Product, users, non-goals: `docs/agent/product.md`
- Project terms: `docs/agent/glossary.md`
- Critical areas (extra care when changing): `docs/agent/critical.md`
- Environment and how to run: `docs/agent/context.md`
- Architecture and module map: `docs/agent/architecture.md`
- Database layout (every table, guards, indexes, measured examples, normalization) and the one-database `schema.sql`: `docs/database/README.md`
- Code rules, overall and per stack: `docs/agent/conventions.md`, `docs/agent/conventions/`
- What to test and how: `docs/agent/testing.md`
- Branches, PRs, release: `docs/agent/release.md`
- Decisions and why: `docs/agent/decisions/` (do not re-argue an accepted ADR; propose a new one)
- Dev-flow improvement (friction log, ECC backlog, agent comparison): `docs/agent/devflow/`
- Current state and next step: `docs/agent/CURRENT_STATE.md`
- Layer reports (goal vs achieved, for the developer): `docs/reports/`

## How we work
- Read `docs/agent/CURRENT_STATE.md` at the start of a session; update it before you stop.
- Work from a WP spec. No spec yet? Write it from the template first, and ask the owner about any gaps. Follow the spec's build mode: clarify-first means ask before coding, and autonomous-TDD means failing tests first and assumptions recorded ([working modes](docs/agent/devflow/working-modes.md)).
- **WP checklist:** (1) in the repo that owns the WP's folder, branch `wp/<ID>-<slug>` from `wp/<ID>-base`, never work on `main`; (2) build in the spec's build mode, tests first where it says so; (3) run the acceptance checks and the diff outside the folder; (4) fill the Result section and set Status in `docs/wp/<ID>.md`; (5) squash-merge into that repo's `main` and push (critical-area WPs: ask the owner first); (6) update `CURRENT_STATE.md` and `ROADMAP.md` in the umbrella. The project skill `wp` runs this checklist (`/wp <ID>`, Codex `$wp <ID>`), and a git hook (`make hooks`) refuses WP code committed on `main`.
- Kit skills that normally write a date-keyed change spec or report write it into `docs/wp/<ID>.md` instead; the report is the spec's Result section.
- Size the change (tiny / bug / normal / big / spike). Critical areas are never tiny.
- Keep docs true in the same change. A doc that contradicts the code is a bug.
- Verify before you claim: run the checks and read the output. Say plainly what you did not verify.
- You may commit, merge a WP branch into `main` and push, once the WP's checks pass and its Result is filled in. **Critical-area WPs merge only with the owner's OK** ([ADR-013](docs/agent/decisions/ADR-013-agents-commit-merge-push.md)). Ask before deploying, deleting data, force-pushing or rewriting `main`, deleting remote branches or tags, and starting long-running services.
- Hit friction (a misfiring skill, a vague spec, a missing check)? Add one line to `docs/agent/devflow/friction-log.md` at handoff.
