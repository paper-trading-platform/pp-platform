---
name: brainstorm
description: Help the owner decide what to build next: read what the project already knows (product.md problem, personas, success and non-goals; ROADMAP; open issues and feedback when the owner points to them), generate many ideas from several angles, drop the ones that clash with non-goals or already exist, and narrow to 3–5 finalists with who they help, value, effort, risk and the evidence behind each; the owner picks, and picked ideas go to /feature-brief, /plan or ROADMAP "Later". Use whenever the user says "brainstorm", "ideas", "what should we build next", "what's missing", "how do we get more users", "що далі робити з продуктом", "ідеї", "що покращити", or a roadmap is empty. Not for planning a list the owner already has (that's /plan), for one idea they want to shape (that's /feature-brief), or for "which command next" (that's /next).
---
<!-- agent-kit 1.7: skill brainstorm -->

# Brainstorm

Owners who build alone run out of perspective before they run out of ideas: the next feature is whatever annoyed them last. This skill widens the view first (many ideas, from angles the owner may not take), then narrows hard, so the owner chooses between a few well-argued options instead of a list of fifty. Every finalist has to point at something real in the project; a generic idea ("add AI", "add dark mode") without evidence doesn't reach the table.

Read first: `../project-docs/SKILL.md` (interview rules, the three kinds of truth). In the project: `product.md` (problem, users and their goals, success, non-goals), `ROADMAP.md`, `features/` (what exists), `CURRENT_STATE.md`, and any changes in flight. Read the board's open issues and any feedback (support messages, reviews, notes) only when the owner names where they are; don't go looking in systems they didn't mention.

## 1. Set the goal

If the owner's message or `product.md` "Success" already says what matters now, use it. Otherwise ask one question, with options and a default: "What should the next ideas move: more users, users staying, revenue, less support work, or something else?" (default: the success metric in `product.md`).

## 2. Diverge

Write 15–30 ideas, one line each, grouped by angle. Use the angles that fit the product:
- **Pain**: a persona's goal that the product makes slow, confusing or impossible today.
- **The metric**: what would move the goal from step 1 directly.
- **Remove a step**: a journey that takes more screens, clicks or waiting than it needs.
- **Trust and errors**: where users hesitate, lose data or contact support.
- **Reach**: a new entry point, channel, language or platform for the same users.
- **Delight**: a small thing users would mention to someone else.
- **Debt that slows work**: something that makes every change harder (tests, structure, a manual release step).

Mark each idea with its evidence in a few words (`product.md` persona X's goal, issue #12, feedback "…", roadmap Later item) or "no evidence". Show the full list briefly; it often sparks the owner's own ideas.

## 3. Converge

Drop ideas that contradict a non-goal, already exist (check `features/`), duplicate a roadmap item (mention it instead), or have no evidence. Merge near-duplicates. Then pick 3–5 finalists and show them as a table:

| Idea | Who it helps | Value, and why | Effort (S/M/L) | Risk | Evidence |
|---|---|---|---|---|---|

Effort comes from the code and docs: S fits one normal-lane change, M one big change, L a milestone. Risk is what could go wrong or what is unknown. Recommend one, in two sentences.

## 4. The owner picks

Ask which to take forward, with the recommendation as the default:
- **one** → `/feature-brief` with the idea and its evidence (or straight to `/feature-spec` if it is small and clear);
- **several** → `/plan` for a milestone made of them;
- **keep for later** → one line each under ROADMAP "Later", with the evidence;
- **none** → nothing is written.

Nothing is written before the owner picks. Ideas are intent at most: they never go into `features/` or `product.md` "What it does". Posting an idea to a board needs the owner's yes.

## 5. Finish

If ROADMAP changed, run `node ../project-docs/scripts/check-docs.mjs <repo-root>`. Tell the owner what was kept and the next step.
