---
name: one-pager
description: Make a one-page PDF about a project or a milestone for an audience (a product summary for partners, a milestone summary for investors, a status page for the team), from facts in the project's own reports and living docs only, laid out on A4 in the look of design-system.md and rendered with the browser already installed; the HTML and the PDF are kept with their sources in docs/comms/<date>-<slug>/. In Claude Code it can also create a private Docs artifact when the owner wants to edit and comment together. Never sends anything. Use whenever the user says "one-pager", "one page PDF", "summary PDF", "fact sheet", "investor update PDF", "status page", "односторінковик", "одна сторінка", "PDF про проєкт", "PDF для партнерів". Not for slides (that's /deck), plain text (/announce), images (/visual) or the design system's brand book (/design).
---
<!-- agent-kit 1.7: skill one-pager -->

# One-pager

A one-pager is read in a minute by someone who wasn't there. Its value is what it leaves out: a handful of points the reader can repeat, one figure, and a clear next step. The facts come from the project's own reports and living docs, never from memory, and the page is laid out to fit one sheet by cutting content, not by shrinking the text.

Read first: `../project-docs/SKILL.md`, the section "Telling people" (the rules apply to every step), `../announce/SKILL.md` (steps 1–3, which this skill follows as written: audience, scope, language, collect, key points with sources and "Not said", owner's approval), and the template `../project-docs/templates/changes/comms.md`. In the project: `design-system.md` (tokens, fonts, voice) and the tokens file it names, if they exist.

## 1. Settle and collect

Do `../announce/SKILL.md` steps 1–3 for this piece. Add one question if the purpose isn't clear, with a default: **inform** (what it is and what changed), **ask** (the page ends with one request) or **status** (where we are, what's next). The key points are 3–5 here, not 7.

## 2. Layout

Use these blocks, in this order, and drop the ones with nothing true to put in them:
1. **Title and one line**: what it is or what changed, for this reader.
2. **Key points**: 3–5, as short cards or a list; each one a benefit or a fact with its source in `comms.md`.
3. **One figure**: a number from a report, a small chart, or a diagram (a picture made with `../visual/SKILL.md` goes here when that skill exists in this install). A figure without a source is not shown.
4. **What's next**: only from `ROADMAP.md`, worded as planned, and only when the owner asked for it; or the single request, for "ask".
5. **Contact or link**: a bracketed placeholder (`[contact]`, `[link]`) unless the owner gave one.

## 3. Write the page

Write `one-pager.html` in the comms folder: self-contained, light theme only (it is printed), `@page { size: A4; margin: 14mm }` (Letter when the owner or the audience's country asks), the design system's tokens as CSS custom properties on `:root`, fonts as `design-system.md` names them (a local font file with `@font-face`, or the design system's host; no other external request). Body text 9pt or larger. No design system: a plain neutral look, and one line saying so.

## 4. Render and fit

```bash
node ../project-docs/scripts/render.mjs one-pager.html one-pager.pdf --wait 8000
```
The command prints the page count. More than one page: cut (fewer points, shorter sentences, a smaller figure), never below 9pt, and render again. Exit code 2 means no browser: keep the HTML and tell the owner to open it and use Print → Save as PDF. Look at the result once (convert the PDF's first page to an image or open the HTML) for cut-off text and low contrast before showing it.

## 5. Docs artifact (Claude Code, only when asked)

When the owner wants to edit or comment on the text together, ask first ("create a private doc named <title>?"), then create it from the Docs artifact type and fill it through the Claude Docs connector as the type's own instructions say. Put its link in `comms.md`. The connector's export tool returns one tab inline as base64 (Markdown, PDF, Word, HTML): save a small Markdown export in the folder as `one-pager-doc.md`; a PDF made this way is optional, since `one-pager.pdf` comes from the HTML. Never share the doc or delete it.

## 6. Save and hand over

`docs/comms/<YYYY-MM-DD>-<slug>/`: `comms.md` (Sources, Message, Outputs, Not said), `one-pager.html`, `one-pager.pdf`. Show the PDF path (and the doc link). On the owner's OK set Status to "Approved by the owner <date>". Never send or share; say that this is the owner's step, and offer `/announce` for the matching text.

## Rules

- Every claim and figure traces to a source in `comms.md`, or is a visible placeholder.
- One page, text never below 9pt; cut instead of shrinking.
- Intent (specs, plans, ROADMAP) only when asked, worded as planned.
- No personal identifiers in the page.
