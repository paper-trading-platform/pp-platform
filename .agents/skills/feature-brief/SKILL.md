---
name: feature-brief
description: Turn a feature idea or a board issue into a product brief (changes/<date>-<slug>/brief.md): the problem, who it's for, the user's journey screen by screen, error and edge cases, and checkable "done when" criteria, by interviewing the owner only about what's missing. Use whenever the user wants to add, design or think through a feature or change before building it ("I want to add…", "let's do web#80", "new feature", "how should X work", "write a brief", "take this issue from the board"), or hands you an issue someone else wrote. Use it before /feature-spec on big or unclear work. Not for bug reports (use bugfix) or one-line tweaks.
---
<!-- agent-kit 1.7: skill feature-brief -->

# Feature brief

A brief captures **what** to build and **why**, from the user's side, before anyone decides **how**. Its job is to make the spec easy and the "done" unambiguous. Most rework comes from a missing answer to "what should happen when it goes wrong?" or "how do we know it's finished?", so those are the sections to get right.

The brief is product-only. If you catch yourself writing endpoints, tables or components, stop: that belongs in the spec.

## 1. Read before asking

Read the conventions first: `../project-docs/SKILL.md` (structure, lanes, interview rules) and the template `../project-docs/templates/changes/brief.md`.

Then, in the project:
- `AGENTS.md` (or `CLAUDE.md`) for the "Where things are" map. If the project keeps docs in other paths, use those.
- `docs/agent/product.md` for personas, non-goals and constraints. Refer to personas by name instead of re-asking who the users are.
- `docs/agent/features/<name>.md` for the area this touches, so the brief doesn't propose what already exists or break a stated invariant.
- `docs/agent/ROADMAP.md` and `changes/` to see whether this is already planned or half-done.

If the project has no `docs/agent/` at all, say so and offer `/adopt-project` first; a brief without product context means asking the owner everything twice. Continue only if they want a standalone brief.

## 2. Check the lane

Before interviewing, decide whether this deserves a brief (see "Sizing a change" in project-docs):
- A bug → recommend `/bugfix`.
- Tiny (copy, a value, a toggle) → say a brief is overkill and suggest going straight to the change.
- Normal with a clear product side → a brief is optional; offer `/feature-spec` directly.
- Big or unclear → continue.

Say which lane you chose in one line. The owner can overrule.

## 3. Gather the source

**From a board issue** (`#80`, `org/repo#80`, a URL):
```bash
gh issue view <N> -R <owner/repo> --json number,title,body,comments,labels,url
```
Map what the issue already says onto the brief sections. The person who wrote it may not be the owner you're talking to, so keep their words where they're good and don't re-ask what they answered. Note the gaps.

**From the conversation**: extract everything already said before asking anything.

## 4. Interview for the gaps

Follow the interview rules in project-docs: one question at a time (or up to three tightly related ones), concrete options plus "Other" for categorical questions, open questions for problems and goals, a recommended default with a short reason, never re-asking what's known. When the tool has a built-in multiple-choice question UI (for example AskUserQuestion in Claude Code), use it for the categorical questions.

Work through the gaps in this order, because each answer shapes the next:

1. **Problem**: get the mechanism, not the symptom. If the answer is a solution ("add a button that…"), ask what goes wrong today without it.
2. **Who and where they start**: persona, entry point, the exact hook, their mindset.
3. **Journey**: walk it screen by screen. Offer a draft journey and let the owner correct it; correcting is faster than dictating.
4. **Off-road moments**: mistakes, errors with exact wording, the escape hatch, slow/offline/empty states. Owners rarely volunteer these, so propose the likely ones.
5. **Finish line**: confirmation, where they land, the next action.
6. **Done when**: checkable criteria. Turn vague ones into testable ones and confirm ("fast" → "the list appears within 1 second on a phone over mobile data").
7. **Out of scope**: propose the adjacent things someone might build "while at it" and ask which are out.

Stop when every section is either answered or recorded as an open question. Don't stall on a question only the issue author can answer; record it and move on.

## 5. Write the brief

Create `docs/agent/changes/<YYYY-MM-DD>-<issue?>-<slug>/brief.md` from the template (today's date; include the issue reference when there is one, e.g. `2026-10-12-web-80-freeze-header`; a short kebab-case slug). Fill every section; delete the `<!-- -->` guidance; write "None" where something genuinely doesn't apply.

Quality bar for each section:

| Section | Weak | Strong |
|---|---|---|
| Problem | "Users need a trash." | "A mis-tap on delete removes files immediately and permanently; on a phone that happened twice last week." |
| Error wording | "Show an error." | "'Couldn't upload IMG_204.jpg: the server is offline. It'll retry when you're back online.'" |
| Done when | "Uploading works well." | "A 2 GB video uploaded over a connection that drops twice finishes without restarting from zero." |

Status is `Draft`. Show the owner the brief (or a short summary with the path) and ask whether it's ready; set `Ready` only when they say so.

## 6. Questions for the issue author

When the brief came from an issue and some open questions belong to its author, draft them as one short issue comment (numbered, each answerable in a sentence). Show the draft and post it only after the owner says yes:
```bash
gh issue comment <N> -R <owner/repo> --body "<comment>"
```

## 7. Finish

- Add the item to `ROADMAP.md` under **Next**, linking the brief.
- Tell the owner in a few lines: the path, the open questions, and that the next step is `/feature-spec`.

Don't create a spec, branch or code in this skill, and don't change the board; that's later in the flow.
