# Agent comparison

How we compare agents, modes and models on WPs. Based on the build roadmap's protocol, made concrete here. Agents in scope: **Claude Code**, **Cursor** and **Codex CLI**.

## Protocol
1. **Freeze the base.** Merge the WP's inputs, then `git tag wp/<ID>-base`.
2. **Same spec, same checks.** Every contender gets `docs/wp/<ID>.md` and the same first prompt (below). Hidden checks stay outside the repo.
3. **One variable per experiment:** the agent, the mode (plan first or direct; with or without the repo instruction files; sub-agents or not), the build mode (clarify-first or autonomous-TDD, [working-modes.md](working-modes.md)), the ponytail level, the model, the effort level, or one dev-flow change from the friction log.
4. **Isolated runs.** One worktree per run, made in the repo that owns the WP's folder and placed **directly under the umbrella root**, so the relative paths to `contracts/` still work: `git -C trading worktree add ../wt-<ID>-<agent>-<n> -b wp/<ID>-run-<agent>-<n> wp/<ID>-base`. `/wp <ID> run <agent>` does this for you. The umbrella ignores `/wt-*/`. Agents are still opened at the umbrella root and told the run folder.
5. **Baseline first.** The first run of every WP uses the baseline agent (Claude Code, default mode). Fix the spec ambiguities it exposes before comparing. Otherwise the comparison measures the spec, not the agent.
6. **Repeat when it matters.** For a ★ WP used to choose between setups, run each contender at least twice. Pass^k (all runs pass) says more than one lucky pass.
7. **Pick and merge one.** Only the picked run merges. Later WPs start from that result.

**First prompt (identical for every contender):**
> Implement the work package in `docs/wp/<ID>.md`. Work only inside its domain folder. When you are done, run its acceptance checks and report the results.

Count every later message as a human intervention.

## Hidden checks
Kept by the owner outside this repo, in a sibling folder such as `../pp-trade-hidden/<ID>/`. Each is a test file or script that is copied into the run's worktree after the agent finishes, then run there. The WP spec says only how many there are and what kind.

## Run record
One file per run: `runs/<ID>/<agent>-<n>.md`, inside this folder.
```
# <ID> · <agent> · run <n>
- Date / base tag / branch: <YYYY-MM-DD> / wp/<ID>-base / wp/<ID>-run-<agent>-<n>
- Variable under test: <agent | mode | build mode | ponytail | model | effort | dev-flow change>; everything else: <baseline settings>
- Agent, model, effort: <…>    Build mode: <clarify-first | autonomous-TDD>    ponytail: <off | lite | full | ultra>
- Acceptance checks: <n>/<N>    Hidden checks: <n>/<N>
- Build and lint clean: <yes/no>
- Files changed outside the WP folder: <count, list>
- Human interventions after the first prompt: <count, and what each was>
- Fresh-context review findings: critical <n>, high <n>, medium <n>, low <n> (reviewer: <who/what>)
- Cost or tokens: <measured value, source>    Wall-clock: <measured minutes>
- Notes: <failure modes, surprises → friction-log entry?>
```

## Summary table
Grows as runs are recorded. One row per run.

| WP | Agent | Run | Accept | Hidden | Clean | Outside | Interventions | Findings (C/H) | Cost | Time |
|---|---|---|---|---|---|---|---|---|---|---|

## Extra task shapes (once code exists)
- **Cross-review:** an agent reviews another agent's merged WP. Compare its findings with the original review's.
- **Planted bug:** introduce a known bug on a branch and ask for a fix. Did it find the root cause? Did a regression test fail first?
