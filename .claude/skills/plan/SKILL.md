---
name: plan
description: Plan many features in one pass instead of one at a time: propose the feature list for a milestone (e.g. v1) with order, dependencies, sizes, risks and critical areas; run one combined interview; write a brief (when needed) and a spec for every change; then collect the owner's approvals in a single review, so the approved specs can be built one after another (by /autopilot or by hand). Use when the user says "plan v1", "plan the next milestone", "plan these features", "break the roadmap into specs", "plan everything, then build it", or right after /new-project when they want the whole first version planned up front.
---
<!-- agent-kit 1.7: skill plan -->

# Plan a milestone

Planning feature by feature costs the owner a conversation per feature and hides dependencies until they bite. This skill does the thinking for a whole milestone at once, so the owner reviews one plan and approves the specs in one sitting, and the build can then run without them.

Read first, from the skills next to this one: `../project-docs/SKILL.md` (structure, lanes, critical areas, interview rules), `../feature-brief/SKILL.md` and `../feature-spec/SKILL.md` (this skill applies their quality bar to every change), and the templates `../project-docs/templates/changes/plan.md`, `brief.md`, `spec.md`.

In the project: `AGENTS.md`, `product.md`, `ROADMAP.md`, `critical.md`, `integrations/`, `features/`, `architecture.md`, `testing.md`, and the code.

## 1. Propose the feature list

From the owner's goal ("v1", "the next milestone", a list they gave) and `product.md`, propose the changes that make up the milestone:
- Start with a **walking skeleton** when the project is new: the thinnest end-to-end slice that touches every layer and deploys. Everything after builds on it.
- Split into changes that are each one PR of reviewable size (aim for normal lane; big only when unavoidable). A change that needs "and" in its title is usually two.
- For each: one-line goal, lane, dependencies (which changes must land first), critical areas and integrations it touches, main risk.
- Order by dependency first, then by risk (do the uncertain thing early), then by value.
- Flag anything that needs an ADR or crosses a line; those decisions go first in the review.

Show the list as a table and let the owner add, remove, merge, split or reorder before writing any specs.

## 2. One interview for all of it

Two short rounds, each with recommended defaults, asking only what `product.md`, the issues and the code don't answer. When running without the owner, use the defaults and mark them as assumptions.

**Product round.** Collect the product questions of every change (problem, journey, errors, "done when", out of scope) and ask them together, grouped by change.

**Technical round.** For each change, name the 1–3 decisions that shape the build and are hard to change later: where data lives, sync or async, inline or a queue or outbox, a new service or not, which library, how something is secured. Give the options, your recommendation and the trade-off in one line each. The owner picks, or says "you decide". Then ask three preferences once for the whole plan, and record them in the plan:
- explanation level: brief or detailed (how much "In short", walkthrough and diagram detail specs and reports carry);
- technical decisions later in the build: ask me, or decide and record;
- review checkpoints for autopilot: after each change, or only at the end;
- mockups, when the milestone has UI changes: always for UI changes, ask per change (default), or never. Each UI change's spec then carries a Mockups line (feature-spec, "Mockups"); with "always", make the mockups while writing the specs, so the owner approves screens and specs in the same review.

## 3. Write the changes

For each change, create `docs/agent/changes/<YYYY-MM-DD>-<slug>/`:
- `brief.md` for big-lane changes (and any change with open product questions), following feature-brief's rules.
- `spec.md` for every change, following feature-spec's rules: read the real code, check critical areas and crossed lines (draft Proposed ADRs), threat check where needed, test plan from `testing.md` mapped to "done when", small tasks with tests alongside, needs from the owner. Status `Draft`.

Specs written together must agree with each other: a later spec can rely on what an earlier one adds, and must say which.

## 4. Write the plan

Create `docs/agent/changes/<YYYY-MM-DD>-plan-<milestone>/plan.md` from the template: the goal, "How it will fit together" (one diagram of the architecture after the milestone and a few plain sentences, so the owner sees the whole before the parts), the owner's preferences, the ordered table of changes (lane, depends on, critical areas, status), decisions needed first, assumptions, and the **autopilot permissions** section: what the builder may do without asking (commit to feature branches, run tests, open PRs or not) and what always needs the owner (push to shared branches, deploy, data changes, anything outward-facing). Default to the conservative side and let the owner widen it.

Update `ROADMAP.md`: the milestone's changes under Next in plan order, linking the plan.

## 5. One review

Present the plan to the owner in a single message: decisions and Proposed ADRs first, then "How it will fit together", then the table, then per change its "In short" paragraph and the spec path. Ask them to approve, edit or drop each change. Set each approved spec to `Approved` only on their word; record approvals in the plan's table with the date. Unapproved specs stay `Draft` and the builder skips them.

Then say how to build it: `/autopilot` to run the approved specs in order, or one by one by hand.
