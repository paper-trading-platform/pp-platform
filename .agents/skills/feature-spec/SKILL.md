---
name: feature-spec
description: Write the technical plan for a change (changes/<date>-<slug>/spec.md) from a brief, an issue or a description, after reading the real code and the project's conventions, ADRs and testing policy: a plain "in short", the technical decisions with options for the owner, the design (components, data, flow diagram, states, new terms), invariants, threat check, risks, a test plan mapped to "done when", small ordered tasks, and what the owner must decide. Use whenever the user is about to build something non-trivial and asks to "spec", "plan", "design", "figure out how to implement", "break down" a feature or issue, or says "next step after the brief". Also use when a plan for a change is needed before coding, even if the word "spec" isn't used. Not for one-line tweaks, and it never writes the implementation itself.
---
<!-- agent-kit 1.7: skill feature-spec -->

# Feature spec

A spec is the bridge between "what the user needs" and code. A good one lets someone else, or a later session, implement the change without re-deciding anything, and lets the owner catch a wrong direction before it costs a day of work.

Two failures matter most, so most of this skill guards against them:
1. **Planning against an imagined codebase.** Docs drift; the code is the truth. A spec written from docs alone confidently proposes functions that don't exist and misses the ones that do.
2. **Quietly crossing a line.** A plan that widens a security boundary, breaks an invariant or contradicts an accepted decision must say so loudly and stop for a decision, not slip it in as task 4.

## 1. Read the conventions and the inputs

- `../project-docs/SKILL.md` (structure, lanes, statuses, licenses) and the template `../project-docs/templates/changes/spec.md`.
- The project's `AGENTS.md` "Where things are" map; follow its paths if they differ from the defaults.
- The **brief** (`changes/<…>/brief.md`) if there is one. If the source is an issue or the conversation instead, extract the problem and "done when" yourself, and if the change is big or the product side is unclear, suggest `/feature-brief` first.
- `docs/agent/features/<name>.md` for invariants and boundaries of the area.
- `architecture.md` (modules, data model, main flows), `glossary.md`, `conventions.md`, `testing.md`, and the ADRs in `decisions/` that relate to this area.
- The owner's preferences, if a plan records them (explanation level, whether technical decisions are asked or decided and recorded).
- `integrations/<service>.md` for every external service the change touches. A change that adds a new service, or uses new endpoints, secrets or limits of an existing one, includes creating or updating that file in its tasks (template `templates/docs/integration.md`).

## 2. Read the code, not just the docs

Find the real entry points and read them: the routes or handlers, the service or module, the data model, the existing tests for this area, the config loader. Use search (`rg`, Grep) for the names the brief mentions. Note the actual file paths, function names and patterns; the spec will reference them.

When a doc and the code disagree, the code is what will run. Plan against the code, and list each disagreement in the spec under "Needs from the owner" (with the file and the doc line) instead of silently trusting either. Don't fix unrelated docs here; `/docs-check` and `/feature-report` do that.

## 3. Look for lines being crossed

First check `critical.md`: if the change touches a listed area, follow that entry's extra rules on top of this skill (by default: at least the normal lane, the threat check filled in, break-it checks named in the test plan for the tests guarding the area, owner review). Name the area at the top of the spec. If the area has its own `critical/<area>.md`, read it: copy the relevant rows of its test matrix into the test plan, check the change against its failure scenarios, and add a task to update the file if the change alters the path, scenarios or runbook. If the change touches something that looks critical but isn't listed (see the signals in project-docs), mention it under "Needs from the owner" as a candidate.

Before designing, check whether the requested change:
- widens a **security boundary** (who can reach what, which paths/files/data are accessible, auth, permissions),
- contradicts an **accepted ADR** or an invariant in `features/` or a rule in `AGENTS.md`,
- changes the **stack or architecture** (new service, new database, new deploy model),
- adds a dependency with a **non-permissive license**.

If it does, the spec can still be written, but: draft a new ADR in `decisions/` with status `Proposed` (from `templates/docs/adr.md`), reference it at the top of the spec, put the decision first under "Needs from the owner", and make the tasks that depend on it clearly conditional. Never implement around an accepted ADR or edit it; propose a superseding one.

If it doesn't, don't write an ADR. A design choice that stays inside the existing rules (where a folder lives, which endpoint shape, which library among permissive ones) belongs in the spec's Technical decisions table with its alternatives, and the owner approves it with the spec. ADRs are for crossing lines; an ADR for every choice buries the ones that matter.

Watch for boundaries the brief crosses without saying so. "Send a link to a friend" quietly means "reachable from outside the private network"; "show the logs" may mean "read files outside the app's folder". Restate the requirement in terms of who can reach what, then compare it with the rules.

## 4. Write the spec

Create `spec.md` in the change folder (next to the brief, or a new `changes/<YYYY-MM-DD>-<issue?>-<slug>/` for a normal-lane change without a brief). Fill the template; delete the `<!-- -->` guidance; omit areas that don't change.

The spec has two readers: the implementer, who needs precision, and the owner, who needs to understand the design and choose between real options. Write for both. What each section needs to be useful:

- **In short**: 3–5 plain sentences: what will exist afterwards, how it works in principle, and the one trade-off worth knowing. Someone who reads only this should understand the change.
- **Technical decisions**: the real choices (where data lives, sync or async, inline or queued, which library, new service or not), each with its options, your recommendation and why. The owner decides, or says "you decide"; record which. If the plan or the owner's preferences say "decide and record", pick the recommendation and still list it here. Small choices that won't matter later don't belong in the table.
- **Design**: components and their jobs (with real paths), data changes (what one row means; migration on deploy or by hand; can the old version still read the new data), a flow or sequence diagram in Mermaid, states and transitions when there is a lifecycle, interfaces by reference to the type or schema file (not pasted JSON), config, dependencies with version and license, and every new term with a definition. Concrete beats vague: "Add `rename(path, new_name)` to `LocalFs` in `src/files/fs.rs`, reusing `sanitize_name`" beats "add a rename function". Name the alternatives you rejected; a reviewer learns more from "rejected X because Y" than from the chosen design alone.
- **Invariants and boundaries**: which existing rules this change must keep, and how the design keeps them.
- **Threat check**: required when the change touches auth, permissions, file paths, money, personal data, or user input reaching a shell, query or HTML. Name the misuse and what prevents it. Otherwise one line saying why it doesn't apply.
- **Risks and failure modes**: what breaks, for whom, and whether it fails safe.
- **Test plan**: built from `testing.md`'s "what each kind of change requires" table. One row per behavior that matters, with the test kind and an observable outcome, and every "done when" criterion covered by at least one row. Include negative tests for every boundary. If the project has no `testing.md`, use the project-docs template's table as the policy and say so.
- **Tasks**: small, ordered, each verifiable on its own, tests alongside the code they cover (not a single "write tests" task at the end). Put risky or decision-dependent tasks where the owner can see them. Include the living-docs task: the feature's "How it works", `architecture.md` (modules, data model, flows) and `glossary.md`.
- **Needs from the owner**: open technical decisions first, then approvals, secrets, accounts, sudo commands, doc/code disagreements. "None" if none.

**Mockups.** If the change adds or reshapes screens, and the plan's Mockups preference isn't "never", ask once: "mockup before code?" (recommended yes for a new screen or flow, no for a small tweak; "always" in the plan means don't ask, do it). On yes, run `../design/SKILL.md` in mockup mode and put its Mockups line in the Design section; on no, write `Mockups: not needed: <why>`. A UI change with no Mockups line is incomplete.

Set `Status: Draft`.

**Short, but not cryptic.** Aim for roughly 150 lines without the diagrams. The owner has to read and approve it, and every extra paragraph is a place for an error to hide. Don't restate the brief; link it. Prefer tables and short bullets, but never at the cost of understanding: a term the reader can't decode is worse than one more sentence. If the plan can't fit, the change is probably two or three changes: say so, propose the split (each its own change folder and PR), and spec the first part fully.

## 5. Size and board

Compare the plan against the issue's size on the board, if there is one. If the spec shows the work is clearly bigger (an S that touches three modules and a migration), say so and suggest the new size, or splitting it. Don't change the board yourself; offer to (via the project's board skill, e.g. `board-task`) once the owner agrees.

## 6. Hand over for approval

- Add or move the item in `ROADMAP.md` (Next, linking the spec).
- Give the owner a short summary: the "In short" paragraph, the technical decisions waiting for them (options and your recommendation), risks worth knowing, and the path. Offer to walk through the design in more detail.
- Ask for approval. Only the owner sets `Approved`. Once approved and work starts, the status becomes `In progress`.

Don't write implementation code in this skill. If the owner says "approved, go", implementation is the next step, not part of the spec.
