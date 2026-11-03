# Report: <change title>
<!-- agent-kit 1.7: template report -->

Date: <YYYY-MM-DD> · Spec: ./spec.md · PR: <link or pending> · Commits: <base..head>
<!-- As-built evidence and explanation, written by /feature-report from the diff and real command output, never from memory of the conversation. Everything stated here will be read as verified, so verify it or mark it as not verified. Write the walkthrough for the owner: someone who did not write the code should understand how it works after reading it. -->

## Summary
<!-- 3–5 bullets: what is true now that wasn't before, in plain words. -->

## How it works now
<!-- A walkthrough of what was built: the flow in a few sentences, a diagram, and a reading path through the code. Define terms the first time. -->
```mermaid
flowchart LR
  a[<trigger>] --> b[<component>] --> c[(<data>)]
```
Reading path:
1. `<path>`: <what to look at here and why>
2. `<path>`: <…>

## Implementation decisions
<!-- Choices made while building that the spec didn't settle, so the owner sees them instead of discovering them later. "None" is valid. -->
| Decision | Chosen | Why | Alternatives |
|---|---|---|---|

## Done-when check
| Criterion | Result | Evidence |
|---|---|---|
| <from the brief or spec> | ✅ / ❌ / ⚠️ partial | <test name and result, command output, screenshot path> |

## Tests
<!-- What was added, against testing.md. For the key tests, the "break it" proof. -->
- Added: <test names, by behavior>
- Break-it check: <test> went red when <deliberate break>; restored, green.
- Full run: `<command>` → <result>

## Deviations from spec
<!-- What changed against the plan and why. "None" is a valid answer. -->

## Verification
<!-- Commands run and results; manual checks and what was seen. Then, plainly: what was NOT verified. -->

## Docs updated
<!-- Every row gets an answer: "updated" (what changed) or "not needed: <why>". A skipped row is how the overview docs drift while the feature docs stay current. check-docs requires this section. -->
| Doc | Done |
|---|---|
| `features/<name>.md` (How it works, invariants, history) | <updated: … / not needed: …> |
| `product.md` "What it does" (a capability a user would name; nothing built still called planned) | |
| `architecture.md` modules, data model, main flows (every new module, table, store key or flow) | |
| `glossary.md` (every new term) | |
| `integrations/<service>.md` | |
| `critical.md` / `critical/<area>.md` | |
| ADR | |
| `ROADMAP.md`, `CURRENT_STATE.md`, the spec's status | |

## Follow-ups
<!-- Known gaps, debt, next steps. Each one: keep here, or (after the owner's OK) becomes a board issue. -->
