---
name: new-project
description: Start a new project the structured way: interview the owner about the product (problem, users, platforms, success, non-goals) and constraints, recommend 2–3 stacks with trade-offs for them to choose, agree code conventions and tooling, then generate the docs (AGENTS.md, docs/agent/ product, context, architecture, conventions, testing, release, design-system and design for UI projects (via /design), ADR-001 for the stack) and a minimal runnable scaffold whose test, lint, typecheck and build gate passes, plus .env.example, config that fails fast, git hooks, CI and deploy files. Use whenever the user wants to start, kick off, bootstrap, scaffold or "set up" a new app, bot, service, site or tool, or asks "what stack should I use for…". For an existing codebase use adopt-project instead.
---
<!-- agent-kit 1.7: skill new-project -->

# New project

The goal is a project an agent can work on correctly from day one: the "why" written down, the important choices recorded with their reasons, and a skeleton where the gate already passes, so every later change starts from green.

Read `../project-docs/SKILL.md` first (structure, interview rules, licenses) and use its templates. Stack profiles are in `references/stacks.md` next to this file. The owner's own environment (machines, servers, accounts, house rules) is in their global agent notes (`~/.claude/CLAUDE.md`, `~/.gemini/GEMINI.md` or a global `AGENTS.md`, whichever exists); read them instead of assuming.

## 1. Interview

Follow the project-docs interview rules (one question or a small group at a time, options plus "Other", a recommended default with a reason, never re-asking what's known). Use the tool's built-in multiple-choice question UI for categorical questions when there is one (for example AskUserQuestion in Claude Code). Go round by round; each round's answers shape the next.

**Round 1: product** (becomes `product.md`)
- The one-sentence pitch.
- The problem: the mechanism, who it hurts, how it's handled today.
- Users: who, their goal in their own words, context and device.
- Platforms and access: web, PWA, mobile, bot, CLI, API; public, team-only, or private (e.g. reachable only over a VPN).
- Success: how we'll know it works.
- Non-goals: what it deliberately won't do.

**Round 2: constraints**
- Where it runs (the owner's server, a cloud service, a phone store) and who operates it.
- Data: what's stored, how sensitive (personal data, money), how much.
- Integrations and their limits (APIs, quotas, auth providers).
- Budget, deadline, team (solo or others will contribute).

**Round 3: stack.** Pick the 2–3 profiles from `references/stacks.md` that fit the answers (or compose one), and present each with: what it's good at for this project, what it costs (learning, hosting, complexity), and how it deploys on the owner's setup. Recommend one and say why in two sentences. The owner chooses. Record it as `decisions/ADR-001-stack.md` with the options table.

**Round 4: conventions.** Show the chosen profile's defaults as one compact list and ask the owner to confirm or change: architecture pattern and dependency direction; code rules (typing strictness, error handling, immutability, logging); lint, format and type tools; test tools and the critical paths; git hooks; commit style; CI; deploy target. Any deliberate unusual choice (e.g. "no Prettier, ESLint formats") gets its own ADR.

**Design (UI projects only).** One question: the look comes from an existing design system (reuse: one in Claude Design, another repo's `design-system.md`), a new one (create), or later. Recommend reuse when the owner has design systems (in Claude Code, list their Design System artifacts to show what exists), else create. "Later" is fine: the project then gets a ROADMAP item "run /design" instead of a design-system doc.

Stop interviewing when every template section has an answer or an explicit open question.

## 2. Generate

In the project folder (ask where if it isn't obvious; create it only after the owner agrees):

**Docs** from the project-docs templates, filled from the interview: `AGENTS.md` (5–8 concrete rules, real commands, the map), `CLAUDE.md` (`@AGENTS.md`), `docs/agent/product.md` (with "What it does" and a "How it fits" diagram), `glossary.md` (the domain words from the interview), `context.md`, `architecture.md`, `conventions.md`, `testing.md` (with the critical paths named), `release.md` (deploy, rollback, watching), for UI projects `design-system.md` (run `../design/SKILL.md` in the mode chosen in the design question; its tokens go into the profile's tokens file in the scaffold) and `design.md` (process, from the template), `ROADMAP.md` (Now: the first feature), `CURRENT_STATE.md`, `decisions/ADR-001-stack.md` and any convention ADRs, `integrations/<service>.md` for each external service named in the interview, and `critical.md` seeded from the interview (ask once: "what would hurt most if it broke?"; money, data, access and external writes are the usual answers). Stamp `AGENTS.md` with the current kit version from `../project-docs/CHANGELOG.md`. For a team project with a board, add `.github/ISSUE_TEMPLATE/` from the templates.

**Scaffold**: the smallest runnable thing that proves the stack end to end, following the profile:
- the layout from `architecture.md`, with one example module that follows the layering;
- typed config read once at startup that fails fast, plus `.env.example` with every variable and a comment;
- one real test per layer that exists (a unit test, and an integration test if there's an API or DB);
- lint, format and type configs; `.editorconfig`; `.gitignore` (env files, build output, dependencies);
- git hooks (format + lint + secret scan) and a CI workflow running the gate on push and PR;
- deploy files for the chosen target (systemd user unit, Compose file, Dockerfile, or the platform's config) that bind privately by default;
- a `LICENSE` only if the owner chose one; README with the pitch and the commands.

Keep the scaffold small: no features beyond a health check or "hello" path. Features go through `/feature-brief` and `/feature-spec`.

## 3. Prove the gate

Install dependencies and run the gate (tests, lint, typecheck, build) locally. Fix until green. Record the real result in `CURRENT_STATE.md`. Don't claim the project is set up if the gate doesn't pass. Then run `node ../project-docs/scripts/check-docs.mjs <project>` and fix its errors.

## 4. Outward steps need a yes

Creating a GitHub repo, pushing, creating folders or services on a server, starting containers, enabling a domain or public exposure: propose each with the exact command and do it only after the owner agrees. Admin steps needing sudo or a web console go to the owner as exact instructions (add them to `release.md` too).

## 5. Hand over

Summarize: the stack and why, the design source (or "later"), the docs created, the gate result, the outward steps still pending, and the first roadmap item, with `/feature-brief` as the next step. If more than one person (or tool) will work on it, offer to copy the kit's skills into the repo so everyone uses the same version: `node ../project-docs/scripts/kit.mjs install <project>` (see project-docs, "Kit skills inside the repo"). Offer the kit's hooks once, as opt-in ("a short state at session start, check-docs at the end of a turn that changed the docs, a question before pushing to main or deploying"): `node ../project-docs/scripts/kit.mjs hooks <project>` (`--scope project` for a team, after the in-repo install). Don't commit unless asked.
