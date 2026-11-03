# ECC backlog

Ideas from ECC (v2.2.3, MIT, a local checkout beside this repo) that may improve our flow, and later agent-kit. Each one gets a plain explanation, what agent-kit does today, and the smallest experiment that would show whether it helps. Nothing here is installed. A piece is ported only after an experiment, with an attribution line ("adapted from ECC <path>, MIT"). A few tools from outside ECC with the same purpose are listed at the end.

**How the two kits differ, in one paragraph.** agent-kit is **docs-first**. It keeps a project's knowledge true across sessions and tools (living docs vs plans vs history), takes each change through brief, spec, report and PR, and has strong stopping rules for autonomous work. ECC is **harness-first**. It ships many specialist sub-agents (reviewers, build fixers), per-language rule packs, hooks that observe and gate the agent, evaluation tooling, and a learning loop that turns repeated corrections into skills. The two are complementary: agent-kit says *what is true and what to do next*, and ECC adds *who checks the work, how we measure it, and how the setup learns*.

**ECC's core loop**, Plan → Test → Implement → Review → Verify → Remember → Improve, is adopted as the shape of every WP ([working-modes.md](working-modes.md#the-loop)). The pieces below are how ECC fills each step.

Priority reflects this project's goals: measuring agents (goal 2), the critical areas (goal 1), and improving the flow (goal 3).

## P1: try during Layers 0 and 1

| ECC piece | Loop step | What it is | agent-kit today | First experiment here |
|---|---|---|---|---|
| **`skills/continuous-learning-v2`** | Remember, Improve | The learning system. Hooks observe each session (prompts, tool use) and record **instincts**: a trigger ("when writing a migration"), an action, a confidence score from 0.3 to 0.9, the evidence, and a scope (this project, or global). A background analysis groups recurring instincts and promotes them into skills, commands or agents. Instincts seen in two or more projects can become global. Version 2.1 scopes them per project, so one repo's habits don't leak into another | the Gotchas lessons loop; our [friction log](friction-log.md), written by hand | Enable it for one person on Claude Code for all of Layer 1. At the layer's end, compare its instincts with the friction log: what did each catch that the other missed? Promote nothing without triage. Check where it stores data (outside the repo) and that no secrets end up in observations |
| `skills/agent-eval`, `skills/eval-harness` | Verify | Agent tasks defined as files with a judge command, a worktree per run, pass rate, cost and time, and pass@k and pass^k reliability | none | Write E6.3's comparison as a task file with its checks as the judge. Run Claude Code and Codex twice each, and compare with our manual [run record](agent-comparison.md) |
| `agents/code-architect` | Plan | A sub-agent that studies a codebase's existing patterns, then gives a blueprint for a feature: design decisions with reasons, files to create and modify, data flow, and the build order (types → core → integration → UI → tests → docs). It prefers the simplest design that fits the existing patterns | `/feature-spec` (decisions, design, tasks) | Ask it for the "Planned layout and build order" section of the first WP spec in each service (E6.1, E3.1) and compare with `/feature-spec`. It was also used, as a method, to review the initial setup docs (2026-11-04), which found the read-model contradiction ([ADR-008](../decisions/ADR-008-published-read-models.md)) and three contract gaps |
| Reviewer agents: `agents/code-reviewer`, `security-reviewer`, `go-reviewer`, `csharp-reviewer`, `database-reviewer`, `silent-failure-hunter`, `pr-test-analyzer` | Review | Sub-agents that review a diff from a fresh context, each with a checklist for one language or concern | the report's break-it check; no reviewer agents | Use `csharp-reviewer` and `security-reviewer` as the fresh-context review on E1.5. Record findings by severity, and compare with a plain "review this diff" prompt |
| `rules/common`, `rules/golang`, `rules/csharp`, `rules/angular`, `rules/python` | Implement | Always-on rule packs per language: style, patterns, security, testing, hooks | conventions.md, written per project | Diff ECC's Go and C# rules against our [conventions](../conventions.md) stack files. Adopt only the rules that would have caught a real finding |
| `skills/verification-loop` | Verify | A fixed six-phase check before claiming done (build, types, lint, tests, security grep, diff review), ending in a PASS or FAIL report | `feature-report` with evidence; the gate in AGENTS.md | Use its phases as the Result checklist of one WP and see whether it catches anything our template missed |
| `skills/tdd-workflow` | Test | Red → green → refactor, with ECC's 80% coverage target | testing.md (risk-based) | The basis of the **autonomous-TDD** build mode ([ADR-009](../decisions/ADR-009-build-modes.md)), without the coverage gate ([ADR-006](../decisions/ADR-006-risk-based-testing.md)) |

## P2: try once code exists (Layers 2 and 3)

| ECC piece | What it is | agent-kit today | First experiment here |
|---|---|---|---|
| `skills/santa-method` | Two independent reviewers with the same rubric must both pass. Fix and re-review until they agree, then escalate to a person | a single review | Use it on E6.5 (market order flow) before merge |
| `skills/council` | Four "voices" argue an ambiguous decision before choosing | the ADR options table | Use it for E6.12's overspend-guard decision, and attach the output to the ADR |
| `skills/gateguard` | A hook that blocks the first edit until the agent has stated concrete facts (who imports this, the data shape, the user's exact words). ECC reports an A/B gain | none | One comparison variable: the same WP with and without it |
| `skills/contract-first` | One machine-checkable contract per boundary, generated consumer types, contract-verified integration | not covered | Check our E0.3 and E0.5 plan against its checklist before those WPs are specced |
| `skills/database-migrations`, `postgres-patterns`, `redis-patterns` | Safe migration patterns (expand and contract, concurrent indexes), Postgres and Redis design | not covered | Reference reading for the E1.1, E3.1 and E6.1 specs ("Pitfalls") |
| `skills/backend-patterns` | API design, query optimization (N+1, indexes, pooling), caching, background jobs, error handling, middleware. **Written for Node, Express and Next.js, and it recommends a repository layer, which [ADR-002](../decisions/ADR-002-dotnet-vertical-slices.md) rules out for .NET** | not covered | Reference only, and only its stack-neutral parts (caching, N+1, rate limiting, background jobs) when speccing E4 and E6. Not as a structure guide |

## P3: later or as reference

| ECC piece | What it is | Use |
|---|---|---|
| `skills/kubernetes-patterns`, `docker-patterns`, `deployment-patterns` | Workload, probe and image patterns | Reference for E14a specs |
| `skills/latency-critical-systems` | p50, p95, p99 latency, freshness and queue-depth checks for streaming systems | Reference for E5 and E13 |
| `skills/strategic-compact`, `context-budget` | When to compact a session, and what eats the context | Session hygiene for long WPs |
| `skills/delivery-gate` | A Stop hook that refuses "done" until checks pass | Compare with agent-kit's opt-in stop hook |
| `skills/search-first` | Look for an existing library or tool before writing code | A prompt line in WP specs |
| `skills/skill-stocktake`, `rules-distill` | Audit skills for quality, and turn principles that keep recurring into rules | Maintaining agent-kit itself |
| `skills/golang-testing`, `csharp-testing`, `angular-developer`, `python-testing` | Testing and idiom guides per language | Reference while writing the stack conventions |
| `.codex/`, `.agents/skills/` adapters | How ECC targets Codex CLI | Done differently: agent-kit now installs into `.agents/skills` (`--tools codex`, branch `marco/main`) |

## Outside ECC: token and verbosity tools

| Tool | What it is | Status here |
|---|---|---|
| [ponytail](https://github.com/DietrichGebert/ponytail) (MIT) | Makes the agent write the smallest complete change; levels lite, full and ultra; switch with `/ponytail … \| off`; works in Claude Code, Codex and Cursor | **Optional per person, off by default.** When to switch it on: [working-modes.md](working-modes.md#ponytail-optional-per-person). Experiment: ponytail off vs full on one non-critical WP, then the same on a weaker model |
| [caveman](https://github.com/JuliusBrussee/caveman) (Apache-2.0) | Terser agent replies; compresses logs and test output before the model reads them; an optional proxy that routes requests to cheaper models (sends prompts to its cloud); CLI telemetry is on by default (`DO_NOT_TRACK=1`) | **Backlog only.** A possible experiment for verbose test-output phases. Never the routing proxy |

## Not for this project
ECC's domain packs (healthcare, homelab and networking, marketing, finance ops, video, Laravel, Django, Spring and others) and its multi-harness installers.

## Promotion criteria into agent-kit
A piece moves from here into agent-kit (`marco/main`) only when:
1. an experiment here showed a measurable gain (a comparison record, or findings that a baseline missed);
2. it can be written in agent-kit's style: general examples, tool-neutral wording with a fallback, rules in one place;
3. it fits agent-kit's model (docs-first, the owner decides, nothing outward-facing without a yes);
4. attribution to ECC is kept.
