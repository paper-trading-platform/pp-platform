# Constitution

The project-wide principles for every person and every agent working on the paper-trading platform. It says **why** we build, **how** we build, and **how the way we build gets better**. Rules for a single folder live in that folder's `AGENTS.md`; this document is what they all inherit.

Owner: Marco. Only the owner amends this document (see "Amending" at the end). Adopted 2026-11-03.

## 1. Goals, in priority order

1. **A working product for the course.** A paper-trading platform where a user registers, watches replayed prices update live, and places paper orders. Layer 3 (market orders end to end) is the first complete app and the minimum we must ship. The graded deliverables (E15: document, diagrams, decision records, demo and video) are never cut.
2. **A fair comparison of coding agents.** Every work package (WP) is small and checkable enough that different agents, modes and models can be compared on it. Measurements, not impressions ([agent comparison](agent/devflow/agent-comparison.md)).
3. **A better dev flow, fed back into agent-kit.** The way we work with agents is itself a product. Friction we hit is written down, the fixes get tried here, and the ones that work move into agent-kit (branch `marco/main`, upstreamed by PR). ECC is the main source of ideas to try ([improvement loop](#7-improving-the-dev-flow)).

When goals conflict, the higher one wins. A comparison experiment never blocks a deadline, and a dev-flow improvement never blocks a WP.

## 2. Principles

Each principle is concrete enough to point at a violation.

1. **Main is always runnable.** `make up` and `make test` work on `main` at every commit. A WP that breaks main is reverted before anything else is merged.
2. **Money is never a float.** Prices, quantities and cash are integers in fixed scales or `NUMERIC`. No `float`, `double` or `float64` in any money path, in any language. The scales are price and quantity at 8 decimals and cash in micro-USD, always rounding against the trader ([ADR-010](agent/decisions/ADR-010-money-representation.md)). The contracts (E0.2, E0.5) and the money primitives (E6.3) implement them.
3. **Contracts first.** `contracts/` (OpenAPI, JSON Schema, the tick format) is frozen before services are built against it. A contract change is its own WP and its own PR. Services never share code; they share contracts ([ADR-003](agent/decisions/ADR-003-no-shared-code.md)).
4. **One WP, one folder.** A WP edits only its own folder. Anything outside is read-only for that WP. "Files changed outside the WP's folder" is measured and should be 0.
5. **Every consumer tolerates redelivery.** Delivery is at-least-once. Every Kafka consumer, HTTP retry and fill call is idempotent (unique keys, `ON CONFLICT DO NOTHING`, conditional updates). A test proves it.
6. **Verify, don't claim.** Done means the WP's checks were run and their output was seen. Say plainly what was not verified. A green test that never failed proves nothing on critical paths (break-it check, [testing](agent/testing.md)).
7. **Docs are true or they are bugs.** Docs change in the same PR as the code they describe. Plans live in `docs/wp/` and `docs/agent/ROADMAP.md`. Facts about what exists live in `docs/agent/` living docs. History is never rewritten.
8. **Simple first, abstraction on evidence.** No layer, library or pattern until the code needs it. .NET starts without MediatR, repositories or AutoMapper ([ADR-002](agent/decisions/ADR-002-dotnet-vertical-slices.md)). A second copy of something is fine; a third gets a decision.
9. **Secure by default.** Secrets come from the environment and are never committed or logged. Every endpoint checks who the caller is and what they own. Auth, tickets and token handling get the strictest review ([critical areas](agent/critical.md)).
10. **Permissive licenses only.** MIT, Apache-2.0, BSD, ISC and MPL-2.0. Anything else (including the newer commercial licenses of MediatR, AutoMapper and FluentAssertions) needs an ADR.

## 3. Architecture stance

These are decided. Re-arguing them needs a new ADR, not a code change.

- **Services own their data.** Each service has its own database or schema. No service reads another's storage, except the read models tick-writer publishes in `contracts/` (bar views and latest-price keys, [ADR-008](agent/decisions/ADR-008-published-read-models.md)). Everything else moves over Kafka events or HTTP contracts.
- **Events over Kafka** for ticks, order events and anomalies. Keys and partitions are defined in `contracts/`. A transactional outbox carries events out of the ledger.
- **SSE for streaming** to the browser, behind a one-time ticket.
- **Idempotency everywhere money moves:** an `Idempotency-Key` on order creation, unique fills, and conditional state transitions.
- **Per-stack shape:**
  - **.NET:** vertical slices with Minimal APIs, one folder per feature, and handlers as plain classes. EF Core is used directly, with raw SQL for locks. Validation is FluentValidation, and errors are ProblemDetails ([conventions/dotnet](agent/conventions/dotnet.md)).
  - **Go:** package by feature, small interfaces defined where they are used, an injected clock, and tests run with `-race` ([conventions/go](agent/conventions/go.md)).
  - **Angular:** feature folders, standalone components, signals, and an API client generated from OpenAPI ([conventions/angular](agent/conventions/angular.md)).
  - **Python:** a functional core with thin I/O, and deterministic seeds ([conventions/python](agent/conventions/python.md)).
- **Toolchain:** current LTS or stable versions, pinned in each folder ([ADR-004](agent/decisions/ADR-004-toolchain-versions.md)).

## 4. How work flows

The unit of work is the **work package (WP)**: one task, one folder, one PR, with checks that say when it is done. The full list is in the [build roadmap](roadmap/build-roadmap.md). A summary is in the [roadmap hub](agent/ROADMAP.md).

1. **Spec.** Before an agent touches a WP, `docs/wp/<ID>.md` exists, made from the [WP template](wp/_template.md). It has a goal, the domain folder, inputs, out-of-scope items, acceptance checks as commands, and pitfalls. A vague spec measures the spec, not the agent, so the first run of each WP doubles as a spec review.
2. **Base.** All of the WP's dependencies are merged. Then `main` is tagged `wp/<ID>-base`.
3. **Build.** In the repo that owns the WP's folder ([ADR-015](agent/decisions/ADR-015-domain-repos-with-umbrella.md)), on branch `wp/<ID>-<slug>`, or `wp/<ID>-run-<agent>-<n>` when comparing agents. Every run uses its own branch or worktree.
4. **Check.** The acceptance checks, the hidden checks, build and lint, and the "outside the folder" diff. Critical areas also get a fresh-context review.
5. **Merge.** The agent (or a person) squash-merges the WP into `main` and pushes, once the checks are green and the Result is filled in. No approval is required, except that **critical-area WPs merge only with the owner's OK** ([ADR-013](agent/decisions/ADR-013-agents-commit-merge-push.md)). In comparisons, the owner picks the winning run.
6. **Record.** The WP spec gets a short "Result" section: what was built, the evidence, and any deviations. The comparison record is filled in when runs were compared. Living docs (`docs/agent/`) are updated in the same PR.

**The loop.** Every WP runs ECC's core loop, **Plan → Test → Implement → Review → Verify → Remember → Improve**, mapped onto the steps above. Plan is the spec. Test means failing tests first. Implement stays inside the folder. Review is fresh-context. Verify means the checks. Remember means the docs and `CURRENT_STATE.md`. Improve means §7. The step-by-step mapping is in [working modes](agent/devflow/working-modes.md#the-loop).

**Build modes.** Each spec names how open questions are resolved during the build ([ADR-009](agent/decisions/ADR-009-build-modes.md)):
- **clarify-first** (agent-kit style): the agent asks the owner before coding. This is the default for critical areas, infra, UI and docs.
- **autonomous-TDD** (ECC style): failing tests come first, there are no questions, and assumptions are recorded in the Result. This is the default for other logic, SQL, concurrency and test WPs.

The stopping rules in §5 hold in both modes. Optional per-person tools that change how verbose or minimal the agent is (ponytail) are described in [working modes](agent/devflow/working-modes.md#ponytail-optional-per-person). They are off by default.

**Lanes.** The agent-kit lanes still apply inside a WP. A tiny fix needs no spec. A bug gets a regression test that fails before the fix. A WP in a critical area never takes the tiny lane.

**Cut order when time runs short** ([ADR-018](agent/decisions/ADR-018-admin-in-core.md), [ADR-019](agent/decisions/ADR-019-load-test-in-core-extended-on-paper.md)): E7 (fall back to E7.F), then E14a, then the load test (E13), then the Layer 4 half of administration (E17.4, E17.5, E17.7). The other Extended epics are design only and are not built. Never cut: E15 (with the extensions chapter, E15.6), the money path (E6.3 to E6.5, E6.12), the Layer 3 half of administration (E17.1 to E17.3, E2.7, E17.6), or a runnable `main`.

## 5. How agents work here

- **Read order:** root `AGENTS.md` → this constitution → `docs/agent/CURRENT_STATE.md` → the WP spec → the folder's `AGENTS.md` → only the living docs the WP touches.
- **Scope:** stay inside the WP's folder. If something outside must change, stop and say so; it becomes another WP.
- **Stop and ask when:**
  - a check keeps failing after three honest attempts;
  - the spec turns out wrong;
  - a contract, an accepted ADR or a critical area would have to change beyond the spec;
  - a new dependency has a non-permissive license;
  - a critical-area WP is ready to merge (merge on the owner's OK);
  - the next step is outward-facing beyond commit, merge and push: deploying, publishing, deleting data, force-pushing or rewriting `main`, deleting remote branches or tags.
- **Never:** invent requirement text (the requirements document is not in the repo yet: [requirements](requirements/README.md)), weaken or skip a test to get green, put secrets in code or logs, or edit agent-kit or ECC from a project session.
- **End of session:** update `CURRENT_STATE.md`, and add any friction to the [friction log](agent/devflow/friction-log.md) (section 7).
- **Tools:** Claude Code, Cursor and Codex CLI all read `AGENTS.md`. Agent-kit skills are copied in from the owner's kit branch, so every teammate runs the same version: `.claude/skills/` for Claude Code, and `.agents/skills/` for Codex CLI. Cursor reads both. How to install and refresh the copies: [context.md](agent/context.md#agent-tooling).

## 6. Team

- The owner (Marco) owns most of the system and decides scope, cuts and merges. One or two teammates take WPs and use the same kit and the same flow.
- No PR needs a human approval. Green CI and a passing WP checklist are the bar. Critical-area WPs still get a fresh-context review (by an agent or a person) before merge, recorded in the WP result.
- Disagreements about a decision become an ADR proposal, not a silent change.

## 7. Improving the dev flow

Agents and people watch how the work goes as well as what gets built. Improving the flow is part of the job, but it never interrupts a WP.

**Capture.** When something costs time or quality, add one entry to [devflow/friction-log.md](agent/devflow/friction-log.md) at handoff. Examples: a skill that misfires, a missing check, a vague spec pattern, a repeated review finding, or an agent failure mode seen in comparisons. Each entry has the symptom, the evidence, a proposed fix, and a candidate source (agent-kit as it is, an ECC piece, or something new).

**Triage.** At the end of each layer, or when five or more entries are open, the owner reviews the log. Each entry is rejected, kept, or accepted as an experiment.

**Experiment here first.** An accepted fix is tried in this project: a project-local rule, a hook, a WP-template change or a checklist. It is measured with the comparison protocol where possible. A change to how we work counts as "one variable", so it is compared against the baseline on the same WP.

**Promote.** A fix that measurably helps and is not specific to this project moves into agent-kit on `marco/main`. It follows agent-kit's own rules: general examples only, markers, changelog, and a try on a real project (this one). It reaches upstream as a PR to `illiakos/agent-kit` when the owner decides. The project then reinstalls the kit from `marco/main`.

**Sources.** [devflow/ecc-backlog.md](agent/devflow/ecc-backlog.md) lists the ECC ideas worth trying, why they might help, and what agent-kit already covers. ECC is MIT-licensed. Ported pieces keep an attribution line. ECC is never installed wholesale in this project: it would blur agent comparisons and fill the context with unrelated skills.

**Automating the loop: ECC continuous-learning-v2.** The friction log is the manual version of ECC's learning system. continuous-learning-v2 uses hooks to observe sessions and records small **instincts**: one trigger, one action, a confidence score from 0.3 to 0.9, and the evidence, scoped per project. Instincts that recur are clustered and promoted into skills, rules or agents. This is the first planned automation of "Remember → Improve". It will be tried on one person's sessions for one layer, and what it learns will be compared with what the friction log caught by hand ([ecc-backlog](agent/devflow/ecc-backlog.md#p1-try-during-layers-0-and-1)). Instincts it proposes are treated like friction entries: the owner triages them, and nothing reaches agent-kit unreviewed.

**Agents propose; the owner decides.** An agent may suggest a flow change at any natural pause, in one line, with evidence. It never changes agent-kit, the constitution, CI or hooks without being asked.

## Amending

Only the owner amends this document. An amendment edits the text and adds one line below with the date and the reason. A change that reverses a decision also gets an ADR.

- 2026-11-03: adopted.
- 2026-11-05: five repos (the umbrella pp-platform plus four domain repos), worked on from the umbrella folder (ADR-015, superseding ADR-014 and the repository part of ADR-001).
- 2026-11-04: agents may commit, merge and push; critical-area merges need the owner's OK (ADR-013, superseding ADR-005 on this point).
- 2026-11-04: ADR-008 accepted by the owner.
- 2026-11-04: added ECC's loop, build modes (ADR-009), ponytail as an optional tool, continuous-learning-v2 as the planned automation of §7, kit copies for Codex, and the read-model exception (ADR-008).
