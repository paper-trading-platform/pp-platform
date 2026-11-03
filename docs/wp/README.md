# Work package specs

One file per work package: `docs/wp/<ID>.md` (for example `E6.3.md`, `E2a.5.md`, `E14a.6.md`), made from [_template.md](_template.md). This folder holds **intent**: what a WP must do and how we check it. What exists after a WP is merged is described in the living docs (`docs/agent/`) and the WP's own Result section.

Why here and not in `docs/agent/changes/`: WPs are keyed by roadmap ID, not by date, and the comparison protocol hands the spec file itself to each agent. See [ADR-001](../agent/decisions/ADR-001-monorepo-and-docs-layout.md).

## Lifecycle

1. **Draft.** Copy the template. Seed it from the roadmap row ([build-roadmap.md](../roadmap/build-roadmap.md)). Turn "Done when" into commands.
2. **Ready.** Inputs are merged, the checks are concrete, and the hidden checks exist outside the repo. Tag `main` as `wp/<ID>-base`.
3. **In progress.** The agent works on `wp/<ID>-<slug>`, or `wp/<ID>-run-<agent>-<n>` for comparisons.
4. **Done.** The owner merges and fills in the Result section. The status line in [the roadmap hub](../agent/ROADMAP.md) moves.

A spec is not rewritten after Done. Follow-up work becomes a new WP, or a bug with a regression test.

## Starter set (spec these first)

E6.3, E7.1, E5.4, E3.1, E1.5, E11.5, E3.6, E0.4: one per kind of work. E0.1 (repo skeleton) is partly done by the initial setup. Its spec should list what is left: a real `make up`, real per-folder test targets, and verifying it on all teammates' machines.
