---
name: announce
description: Write text that tells people what changed, for an audience (users, partners, team, investors) and a scope (one change, a milestone, a period, the whole project), from facts in the project's own reports, milestone report, changelog and living docs only: release notes, a social or messenger post, or a message to the team, in the audience's language, translated from internals into what changed for the reader, saved with its sources in docs/comms/<date>-<slug>/. Never posts anything. Use whenever the user says "announce", "release notes", "what's new", "write a post about", "tell the team", "tell our users", "changelog for users", "оголошення", "напиши пост", "що нового", "розкажи команді", "повідом користувачів". Not for the technical PR description (that's /pr), the as-built report (/feature-report), a one-page PDF (/one-pager), slides (/deck) or images (/visual).
---
<!-- agent-kit 1.7: skill announce -->

# Announce

An announcement fails in one of two ways: it says something that isn't true yet (a feature half built, a number nobody measured), or it says something true that the reader can't use (a table name, a branch, a kit term). This skill prevents both by writing only from sources and translating for the reader, and by showing the owner the key points, with their sources, before any text exists.

Read first: `../project-docs/SKILL.md`, the section "Telling people" (the seven rules; they apply to every step below), and the template `../project-docs/templates/changes/comms.md`. In the project: `AGENTS.md` map, `product.md`, `design.md` ("UI language") and `design-system.md` (voice) if they exist.

## 1. Audience, scope, format, language

Take them from the request; ask only what is missing, in one round with a default each:
- **Audience**: users, partners, team, investors, or another. Default: users for a release, the team for something internal.
- **Scope**: one change, a milestone, a period, or the whole project. Default: the latest milestone report if there is one, else the latest change report.
- **Format**: release notes, a post (name the platform if the owner has one), a team message; several are fine, written from one set of key points. Default: release notes for users, a team message for the team.
- **Language**: the audience's (rule 3). Default: users, the product's UI language; team, the language of the team's docs.

## 2. Collect

Read only what the scope needs, and list each source as you use it:
- **One change**: its `report.md` (and `bug.md` or `incident.md`); the spec only for the "In short" when the owner wants intent, labelled planned.
- **A milestone**: the plan's milestone `report.md` first, then the change reports it links.
- **A period**: reports and changelog entries dated inside it (the folder names carry dates; `git log --since` on `docs/agent/changes` confirms).
- **The whole project**: `product.md` "What it does", the `features/` docs they link, the changelog if there is one.

Skip anything a report marks "not verified" or "not done": it goes under "Not said", never into the text. If a fact the owner expects isn't in any source, ask where it is or leave a bracketed placeholder.

## 3. Key points, then the owner

Write 3–7 key points in the reader's words, each with its source, plus **Not said** (what you left out and why: internal, unverified, not for this audience). Translate as you go: what the reader can now do or no longer has to do, not how it works inside. A benefit needs its evidence: "faster" only with the report's number; otherwise say what changed. Show the points and Not said; the owner edits or approves. Don't write the text before that.

## 4. Write

Write each requested format from the approved points, and nothing else:
- **Release notes**: a title, one opening sentence, then sections "New", "Better", "Fixed" (only those that have items), each item one or two sentences of benefit; "What you need to do" when the reader must act. No version numbers or file names unless the audience is the team.
- **Post**: a hook line, two to four short lines, `[link]` as a placeholder. Within the platform's limit when the owner named one (for example 280 characters for X), else under 1,200 characters. No hashtags or emoji unless the owner's voice (`design-system.md`) uses them.
- **Team message**: what changed, what it means for their work, what they must do and by when, and where to read more (repo-relative links are fine for a team that works in the repo).

State only what the sources support; when a sentence sounds bigger than its source, cut it back.

## 5. Save and hand over

Create `docs/comms/<YYYY-MM-DD>-<slug>/` (`<slug>` names the audience and scope, for example `users-release-1-4`): `comms.md` from the template (Sources, Message, Outputs, Not said), and one file per format: `release-notes.md`, `post.md`, `team.md`. Show the text. On the owner's OK, set Status in `comms.md` to "Approved by the owner <date>". A revision replaces the files in the same folder; a new audience or scope is a new folder.

Never post, send, schedule or share. Say what is ready and that publishing is the owner's step; offer `/one-pager`, `/deck` or `/visual` for the same key points. Run `node ../project-docs/scripts/check-docs.mjs <repo-root>` only if you also changed anything under `docs/agent/` (the comms folder isn't scanned).

## Rules

- Every claim traces to a source listed in `comms.md`, or is a visible placeholder.
- Intent (specs, plans, ROADMAP) only when asked, worded as planned.
- No internal names, paths or branch names for an audience that isn't the team.
- No personal identifiers (private emails, phone numbers) in any output.
