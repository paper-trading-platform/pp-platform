# Working modes

How a WP gets built: the loop every WP follows, the two **build modes**, and the optional **ponytail** levels. Decided in [ADR-009](../decisions/ADR-009-build-modes.md). The constitution links here from §4.

## The loop

ECC describes its core loop as **Plan → Test → Implement → Review → Verify → Remember → Improve**. agent-kit covers the same ground with different names. Here is how each step maps onto a WP:

| ECC step | What it means here | Where it lives |
|---|---|---|
| **Plan** | The WP spec: goal, domain, inputs, acceptance checks, pitfalls, build mode | `docs/wp/<ID>.md` ([template](../../wp/_template.md)); agent-kit `/feature-spec` |
| **Test** | Acceptance checks turned into failing tests before the code (test-first) | the WP branch; [testing.md](../testing.md) |
| **Implement** | The smallest change that turns the tests green, inside the domain folder | the WP branch; [conventions](../conventions.md) |
| **Review** | A fresh-context review of the diff (mandatory in critical areas) | WP Result; ECC reviewer agents ([ecc-backlog](ecc-backlog.md)) |
| **Verify** | Acceptance checks, hidden checks, build and lint, the "outside the folder" diff, the break-it check | WP Result; [agent-comparison.md](agent-comparison.md) |
| **Remember** | Living docs updated in the same PR; `CURRENT_STATE.md`; gotchas | `docs/agent/`; agent-kit `/handoff` |
| **Improve** | The friction log, triage, experiments, promotion into agent-kit; later automated with ECC **continuous-learning-v2** | [friction-log.md](friction-log.md), [ecc-backlog.md](ecc-backlog.md) |

Every WP runs every step. The build mode only changes **who resolves open questions, and when**.

## Build modes

agent-kit asks the owner questions before it builds. ECC's agentic TDD builds on its own, tests first. The two can coexist because agent-kit's interview happens while the **spec** is written. The real difference is what the agent does when something is unclear **during the build**.

| | **clarify-first** (agent-kit) | **autonomous-TDD** (ECC) |
|---|---|---|
| Before coding | The agent reads the spec and code, lists its open questions, and **asks the owner** before writing code | The agent writes the acceptance checks as failing tests first, with no questions |
| When something is unclear mid-build | Stop and ask | Take the most conservative option that satisfies the spec, and record it under "Assumptions" in the WP Result |
| Order of work | Questions → tests → code → review → verify | Failing tests → code → review → verify |
| When it fits | Unclear product behaviour, critical areas, infra and UI where taste matters | Well-specified logic with exact answers |
| Cost | More owner time, fewer wrong turns | Less owner time; a wrong assumption costs a rework |

**Defaults, by WP type** (the spec may override them, with a reason):

| WP | Build mode | Testing |
|---|---|---|
| A critical area ([critical.md](../critical.md)): ledger, auth, token and ticket checks, order-engine fills | **clarify-first** | test-first, with a mandatory break-it check |
| `logic`, `sql` and `concurrency` outside critical areas | **autonomous-TDD** | test-first |
| `infra`, `ui`, `docs`, `spec` | **clarify-first** | tests per the acceptance checks |
| `test` (the WP *is* the tests, for example E3.6 or E7.5) | **autonomous-TDD** | the tests must fail against a planted bug |

The stopping rules from the constitution (§5) apply in **both** modes. Autonomous-TDD never crosses a contract, an accepted ADR, a critical area or an outward-facing step without the owner.

The build mode is also a **comparison variable**: the same WP from the same base tag, built once in each mode ([agent-comparison.md](agent-comparison.md)).

## ponytail (optional, per person)

[ponytail](https://github.com/DietrichGebert/ponytail) (MIT) is a skill, with hooks, that makes the agent write the smallest complete change. It walks a checklist (skip, reuse, standard library, platform feature) before writing code, and ends each reply with what it skipped or didn't check. It keeps validation, error handling and security, and adds a small test for risky logic. Its author reports less code, time, cost and tokens on Claude Code with an Opus-class model. There is **no published data for weaker models**. That is why we treat it as an experiment.

**Setup.** Each person installs it into their own tool. It is never committed to this repo, because that would silently change everyone's runs.
- Claude Code: `/plugin marketplace add DietrichGebert/ponytail`, then `/plugin install ponytail@ponytail` (needs `node`).
- Codex CLI: `codex plugin marketplace add DietrichGebert/ponytail`, then `codex plugin add ponytail@ponytail`, then trust its hooks in `/hooks`.
- Cursor: the hooks installer or the rule file from its install guide. Use one, not both. Cursor subagents don't get the rules.
- Default **off**: set `PONYTAIL_DEFAULT_MODE=off` (or `defaultMode` in its config file).
- Switch any time: `/ponytail lite | full | ultra | off`, or say "stop ponytail".
- In Claude Code, `PONYTAIL_SUBAGENT_MATCHER` limits which subagents get it. Set it so fresh-context **reviewers never get it**.

**When to switch it on:**

| Phase | Level | Why |
|---|---|---|
| Writing or reviewing a WP spec, ADRs, docs | off | planning should be thorough, not minimal |
| Implementing a non-critical WP | full | this is where it saves tokens |
| Implementing in a critical area | lite, or off | minimal code is good, but never at the cost of a guard or a test |
| Fresh-context review, writing hidden checks | off | reviewers should look wide |
| A weaker or cheaper model on any phase | lite at most, until a comparison run shows it helps there | no data exists for weaker models |

**Recording it.** A run with ponytail on writes its level in the run record ("Agent, model, mode, effort, ponytail"). Comparing ponytail off against full on the same WP is one of the first planned experiments.

A related tool, **caveman** (terser replies and compressed tool output), is in the [ECC backlog](ecc-backlog.md) as an experiment only.
