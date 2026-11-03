---
name: docs-check
description: Audit a project's agent docs against its actual code and list every place they disagree: false facts (wrong names, defaults, fields, commands), plans written as if they exist, stale statuses in ROADMAP/specs/CURRENT_STATE, broken links and pointers to files that moved, and rules no longer enforced. Reports findings with evidence (doc line vs file:line) and fixes them only with the owner's OK. Use when the user asks "are the docs up to date", "check the docs", "docs drift", "audit AGENTS.md/CLAUDE.md", before a release or PR on a docs-heavy change, after a big refactor, or when an agent seems to be acting on wrong information from the docs.
---
<!-- agent-kit 1.7: skill docs-check -->

# Docs check

Stale docs are worse than none: they're confidently wrong and get believed, by people and by agents. This skill finds where the docs and the code disagree and says which one is right, with evidence. It doesn't rewrite docs on its own.

Read `../project-docs/SKILL.md` (what belongs where; the three kinds of truth). In the project, start from `AGENTS.md` "Where things are".

## 1. Scope

- Default: all living docs: `AGENTS.md`/`CLAUDE.md`, `docs/agent/` (`context`, `architecture`, `conventions`, `testing`, `release`, `design`, `features/*`, `ROADMAP.md`, `CURRENT_STATE.md`), `README`, `.env.example`.
- Narrow, when asked or before a PR: only docs about the areas the branch touched (`git diff <base>...HEAD --stat` → their `features/` docs and anything they mention).
- Finished change records (reports, bug and incident files, accepted ADRs) are history: check only their links, not their content.

## 2. Check claim by claim

Start with the mechanical pass: `node ../project-docs/scripts/check-docs.mjs <repo-root>`. Its errors (machine paths, broken links, missing files, map entries that don't exist) and warnings (emails, missing tests, an outdated stamp) go straight into the findings.

Then, for each concrete claim, find the code or config that decides it and compare. Typical claims and where they're decided:

| Claim type | Check against |
|---|---|
| config variable names, defaults, required-ness | the config loader in code, `.env.example` |
| commands (test, lint, build, deploy) | package scripts, Cargo/pyproject, CI workflows; run cheap ones |
| routes, endpoints, fields, types | route definitions, generated types, schemas |
| module names, file paths, "where to look" pointers | the tree |
| invariants ("uploads never overwrite") | the implementation and its tests |
| rules and how they're enforced | the lint configs, CI, branch protection |
| status ("not built", "next step", unticked roadmap items) | whether the thing exists in the code |
| links between docs | the files they point to |
| coverage: modules, tables and flows in `architecture.md` | the code: every module and every table or collection that exists appears in the Modules table and the Data model (a missing one is a finding) |
| live facts in `CURRENT_STATE.md` (what's running, live settings) | a read-only live check when possible; a live claim with no "checked via" is at best unverified |
| terms used in docs | `glossary.md`: a project term used without a definition anywhere is a finding |

Classify each finding:
- **False**: contradicts the code (show both sides).
- **Plan in a "now" doc**: describes something that doesn't exist, inside `features/` or another living doc.
- **Stale status**: ROADMAP, spec status or `CURRENT_STATE` behind or ahead of reality.
- **Broken pointer**: a link or file path that doesn't resolve.
- **Unenforced rule**: a rule the docs say a tool enforces, which no tool actually enforces.
- **Unverifiable**: can't be checked from here; needs the owner or a running system.

Don't list style nits or wording preferences; only things that would mislead someone acting on the doc.

Two more checks:
- **Kit version**: compare the `Docs structure: agent-kit X.Y` stamp in `AGENTS.md` with the current version in `../project-docs/CHANGELOG.md`. If it's behind, say so and suggest "upgrade the kit docs" (`/adopt-project`).
- **Risk map**: confirm that every path in `critical.md` and `critical/*.md` still exists and every test named in an area's test matrix still exists, and list candidate critical areas the map doesn't cover yet (signals in project-docs "Critical areas"), as candidates for the owner, not findings.

## 3. Report

Give the owner a table, most misleading first:

| Doc:line | Says | Code says (file:line) | Kind | Suggested fix |
|---|---|---|---|---|

Then a one-line verdict ("12 findings: 5 false, 3 plans in living docs, …"). If it's long, also save it as `docs/agent/changes/<YYYY-MM-DD>-docs-check/report.md`.

When docs and code disagree and the code might be the bug (a security default that changed silently, a removed check), flag it as a possible bug rather than suggesting the doc be "fixed" to match. If it's risky, raise it first, before the table.

## 4. Fix, with OK

Apply fixes only after the owner agrees (all, or a chosen subset). Follow project-docs: false facts get corrected or replaced by a pointer to the code; plans move to a Draft spec in `changes/` with the original text; statuses get updated; nothing is silently deleted. Re-run the check on what you changed.
