# Conventions
<!-- agent-kit 1.7: template conventions -->

<!-- The code rules of this project. Principle: a tool enforces whatever it can; this doc holds only what tools can't check, plus the "why" of the tooling choices. Every rule must be concrete enough to point at a violation. No vague rules ("keep functions clean"). -->

## Architecture rules
<!-- Rules about where code goes and which way dependencies point. For each: the rule, why, and how it's enforced (lint rule / CI check / review only). -->
| Rule | Why | Enforced by |
|---|---|---|
| <e.g. A feature is imported only through its index.ts> | <reaching inside couples features to internals> | <eslint no-restricted-imports> |
| <e.g. Business logic lives in services, not route handlers> | <handlers stay thin and testable> | <review> |

## Code rules
| Rule | Why | Enforced by |
|---|---|---|
| <e.g. Strict typing; no any / unwrap outside tests> | | <tsc strict / clippy -D warnings> |
| <e.g. Data models are immutable by default> | | <readonly types / review> |
| <e.g. Errors are typed and mapped in one place> | | <review> |
| <e.g. Config is read and validated once at startup; fail fast> | | <test> |

## Naming and files
<!-- Case for files, components, functions; where tests live (next to code?). -->

## Errors and logging
<!-- Error type(s), how they reach the user/API, log format (JSON?), what never gets logged (secrets, personal data). -->

## Dependencies and licenses
- Permissive licenses only by default: MIT, Apache-2.0, BSD-2/3-Clause, ISC, MPL-2.0, 0BSD, Unlicense, CC0.
- GPL / LGPL / AGPL / SSPL / BSL / source-available: only with the owner's approval and an ADR.
- License check: <tool and command, e.g. `npx license-checker --onlyAllow …` / `cargo deny check licenses` / `pip-licenses`>, run in <CI / before adding a dependency>.
- Prefer the standard library and existing dependencies over adding a new one for a small job.

## Tooling
| Tool | Purpose | Config | Command | Runs in |
|---|---|---|---|---|
| <eslint / ruff / clippy> | lint | <file> | <cmd> | <hook / CI> |
| <prettier / ruff format / rustfmt> | format | <file> | <cmd> | <hook / CI> |
| <tsc / mypy> | types | <file> | <cmd> | <CI> |
| <gitleaks> | secret scan | <file> | <cmd> | <hook / CI> |
| <lefthook / pre-commit> | git hooks | <file> | <cmd> | local |
| .editorconfig | whitespace, line endings | `.editorconfig` | — | editor |

## Git
<!-- Branch naming, base branch, commit style (e.g. conventional commits with scope), one change per commit, no attribution trailers. -->

## Deliberate choices
<!-- Choices that look like omissions but are intentional ("we do not use Prettier; ESLint formats"), each linked to its ADR so nobody "fixes" them. -->

## Gotchas
