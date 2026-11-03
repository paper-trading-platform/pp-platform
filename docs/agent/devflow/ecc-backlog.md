# ECC backlog

Ideas from ECC (v2.2.3, MIT, a local checkout beside this repo) that may improve our flow, and later agent-kit. Each one gets a plain explanation, what agent-kit does today, and the smallest experiment that would show whether it helps. Nothing here is installed. A piece is ported only after an experiment, with an attribution line ("adapted from ECC <path>, MIT").

**How the two kits differ, in one paragraph.** agent-kit is **docs-first**. It keeps a project's knowledge true across sessions and tools (living docs vs plans vs history), takes each change through brief, spec, report and PR, and has strong stopping rules for autonomous work. ECC is **harness-first**. It ships many specialist sub-agents (reviewers, build fixers), per-language rule packs, hooks that observe and gate the agent, evaluation tooling, and a learning loop that turns repeated corrections into skills. The two are complementary: agent-kit says *what is true and what to do next*; ECC adds *who checks the work and how we measure it*.

Priority reflects this project's goals: measuring agents (goal 2) and the critical areas (goal 1).

## P1: try during Layers 0 and 1

| ECC piece | What it is | agent-kit today | First experiment here |
|---|---|---|---|
| `skills/agent-eval`, `skills/eval-harness` | Agent tasks defined as files with a judge command, a worktree per run, pass rate, cost and time, pass@k and pass^k reliability | none | Write E6.3's comparison as a task file with its checks as the judge; run Claude Code and Codex twice each; compare with our manual run record |
| Reviewer agents: `agents/code-reviewer`, `security-reviewer`, `go-reviewer`, `csharp-reviewer`, `database-reviewer`, `silent-failure-hunter`, `pr-test-analyzer` | Sub-agents that review a diff from a fresh context, each with a checklist for one language or concern | the report's break-it check; no reviewer agents | Use `csharp-reviewer` and `security-reviewer` as the fresh-context review on E1.5; record findings by severity; compare with a plain "review this diff" prompt |
| `rules/common`, `rules/golang`, `rules/csharp`, `rules/angular`, `rules/python` | Always-on rule packs per language: style, patterns, security, testing, hooks | conventions.md written per project | Diff ECC's Go and C# rules against our [conventions](../conventions.md) stack files; adopt only the rules that would have caught a real finding |
| `skills/verification-loop` | A fixed six-phase check before claiming done: build, types, lint, tests, security grep, diff review, ending in a PASS or FAIL report | `feature-report` with evidence; the gate in AGENTS.md | Add its phases as the "Result" checklist of one WP and see whether it catches anything our template missed |

## P2: try once code exists (Layers 2 and 3)

| ECC piece | What it is | agent-kit today | First experiment here |
|---|---|---|---|
| `skills/santa-method` | Two independent reviewers with the same rubric must both pass; fix and re-review until they agree, then escalate to a person | a single review | Use it on E6.5 (market order flow) before merge |
| `skills/council` | Four "voices" argue an ambiguous decision before choosing | ADR options table | Use it for E6.12's overspend-guard decision; attach the output to the ADR |
| `skills/gateguard` | A hook that blocks the first edit until the agent has stated concrete facts (who imports this, the data shape, the user's exact words); ECC reports an A/B gain | none | One comparison variable: the same WP with and without it |
| `skills/continuous-learning-v2` | Hooks observe sessions and record small "instincts" (trigger → action, confidence 0.3 to 0.9) per project, later promoted into skills | the Gotchas lessons loop, our friction log | Run it on one teammate's sessions for a layer; compare what it learns with what the friction log captured by hand |
| `skills/contract-first` | One machine-checkable contract per boundary, generated consumer types, contract-verified integration | not covered | Check our E0.3 and E0.5 plan against its checklist before those WPs are specced |
| `skills/database-migrations`, `postgres-patterns`, `redis-patterns` | Safe migration patterns (expand and contract, concurrent indexes), Postgres and Redis design | not covered | Reference reading for E1.1, E3.1 and E6.1 specs ("Pitfalls") |

## P3: later or as reference

| ECC piece | What it is | Use |
|---|---|---|
| `skills/kubernetes-patterns`, `docker-patterns`, `deployment-patterns` | Workload, probe and image patterns | Reference for E14a specs |
| `skills/latency-critical-systems` | p50, p95, p99 latency, freshness and queue-depth checks for streaming systems | Reference for E5 and E13 |
| `skills/strategic-compact`, `context-budget` | When to compact a session; what eats the context | Session hygiene for long WPs |
| `skills/delivery-gate` | A Stop hook that refuses "done" until checks pass | Compare with agent-kit's opt-in stop hook |
| `skills/search-first` | Look for an existing library or tool before writing code | A prompt line in WP specs |
| `skills/skill-stocktake`, `rules-distill` | Audit skills for quality; turn principles that keep recurring into rules | Maintaining agent-kit itself |
| `.codex/` adapter | How ECC targets Codex CLI | Reference for the friction entry "Codex CLI teammates get no kit skills" |
| `skills/golang-testing`, `csharp-testing`, `angular-developer`, `python-testing` | Testing and idiom guides per language | Reference while writing the stack conventions |

## Not for this project
ECC's domain packs (healthcare, homelab and networking, marketing, finance ops, video, Laravel, Django, Spring and others) and its multi-harness installers. Skip them.

## Promotion criteria into agent-kit
A piece moves from here into agent-kit (`marco/main`) only when:
1. an experiment here showed a measurable gain (a comparison record, or findings that a baseline missed);
2. it can be written in agent-kit's style: general examples, tool-neutral wording with a fallback, rules in one place;
3. it fits agent-kit's model (docs-first, the owner decides, nothing outward-facing without a yes);
4. attribution to ECC is kept.
