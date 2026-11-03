---
name: explain
description: Explain how part of a project actually works, from the code: a plain summary, a diagram of the flow or data, a reading path through the files, the key decisions and their trade-offs, the terms involved, and what to watch out for, at the depth the owner asks for. Optionally saves it into the project's living docs (the feature's "How it works", architecture.md, glossary.md). Use whenever the user asks "how does X work", "explain the implementation", "walk me through", "what did the agent build", "I don't understand this part", "give me the architecture of", "how is this structured", or wants to review code an agent wrote before trusting it. Read-only unless the owner asks to save it.
---
<!-- agent-kit 1.7: skill explain -->

# Explain

The point is understanding, not a summary of files. After reading it, the owner should be able to answer "what happens when …?", "where would I change …?" and "why is it done this way?" without opening the code, and know where to look when they do.

Read `../project-docs/SKILL.md` ("Writing for people") and, in the project, `AGENTS.md`, `glossary.md`, `architecture.md`, and the feature doc and recent change reports for the area. Use them as a starting map, then trust the code: docs can be stale, and a wrong explanation is worse than none. Where the docs and code disagree, say so.

## 1. Pin the question

What exactly does the owner want to understand: one feature, one flow ("what happens when a message arrives"), the data model, the whole system, or what changed in a recent piece of work? And how deep: an overview, or detailed? If it's unclear, ask once with a default ("the end-to-end flow, at overview depth").

## 2. Trace it in the code

Follow the real path: the entry point (route, job, event, UI action), each module it passes through, what it reads and writes, what it calls outside, how errors and retries behave, and where it ends. Note the data shapes that matter (what one row or message means) and any state machine. Run nothing that changes state; reading code, tests and logs is enough. A test that exercises the path is often the clearest evidence of how it behaves.

## 3. Explain it

Structure the answer like this, scaled to the depth asked:

1. **In short**: 3–5 plain sentences. What it does, how in principle, why it's built that way.
2. **The flow**: a Mermaid diagram (`sequenceDiagram` for interactions over time, `flowchart` for paths and decisions, `stateDiagram-v2` for lifecycles, `erDiagram` for data), then the steps in words, each naming the component and file.
3. **The pieces**: each component, its job, its file, and what it owns (data, state). Only the ones that matter for the question.
4. **Why it's built this way**: the key decisions and their trade-offs, with alternatives where you can tell them (from ADRs, specs, reports, or the code's own comments). Say plainly when the reason isn't recorded anywhere.
5. **Reading path**: the order to open files to see it for yourself, with what to look for in each.
6. **Terms**: every project term or pattern used, defined.
7. **Watch out for**: the non-obvious parts: invariants, failure modes, places where a change would break something, and anything that looked wrong or risky (flag it; don't fix it here).

Detailed depth adds: the important data fields, error and retry behavior, concurrency, configuration that changes behavior, and how it's tested.

## 4. Offer to keep it

Ask whether to save the explanation into the living docs, so the next person doesn't need to ask again: the feature's "How it works" section, `architecture.md` (flows, data model), and new terms into `glossary.md`. Save only on a yes, follow project-docs rules (repo-relative links, no copied code, explained at the level of components and data), and run `node ../project-docs/scripts/check-docs.mjs <repo-root>` afterwards.
