# Friction log

One entry per problem. Newest first. Write it at handoff, while the evidence is fresh. Statuses: `open` → `triaged: rejected | kept | experiment` → `done` (with where the fix landed).

Format:
```
### 2026-11-22 Squashing stacked WP branches leaves stale files, and a hook blocks the repair
- Symptom: three stacked branches (E4.4, E4.3, E4.2) were squash-merged one by one; a file the later branch had renamed (`ReplayClock.cs` to `Valkey.cs`) stayed in the tree and broke the build on two intermediate commits. The pre-commit hook refused an `--amend` outside a squash state, but the push had already gone out, so a follow-up commit was needed.
- Evidence: umbrella run of 2026-11-22; commits `1bd7575`, `dfb507d`, then `d2d01b2` in pp-market-data.
- Proposed fix: for a stack, merge only the tip branch (one squash, one commit) or check `git diff --name-status main wp/<tip>` for the folder after each squash and before the commit. Do not chain `git commit ... ; git push` with `;` after a command that may fail.
- Candidate source: new (a note for the `wp` skill)
- Scope: project-only
- Status: open (medium)

### 2026-11-22 A planted-bug check that cannot fail is not a check
- Symptom: E3.6's "commit offsets before the insert" planted bug passed the end-to-end test in 9 of 9 runs, even with many random kills: PostgreSQL finishes an INSERT it already received when the client dies, so a SIGKILL cannot expose it reliably.
- Evidence: E3.6 Result; the fix was a watcher that compares committed offsets with stored rows while the replay runs.
- Proposed fix: when a spec demands a planted-bug check, run it before calling the test done and, if it does not go red, assert the property directly (an invariant sampled during the run) instead of relying on a lucky crash. Add that sentence to the test-type WP template.
- Candidate source: new
- Scope: general (agent-kit candidate)
- Status: open (medium)

### <YYYY-MM-DD> <short title>
- Symptom: what happened, in one or two lines
- Evidence: command output, file, WP, run record
- Proposed fix: the smallest change that would have prevented it
- Candidate source: agent-kit as is | ECC <piece> | new
- Scope: project-only | general (agent-kit candidate)
- Status: open
```

### 2026-11-10 A CI recipe was documented without being run, and the failure message misled (E0.10, E0.6-md)
- Symptom: E0.10 shipped a README recipe (a raw `git -c http.extraheader … clone`) that was never run, because the secret did not exist yet. The pilot CI then failed with `403 Write access to repository not granted` on a plain read, which looks like a permission-direction bug but meant the fine-grained token could not read pp-platform.
- Evidence: pp-market-data PR #1 and #2 pin job logs; fixed on the token side (resource owner, repository access, Contents read-only, org approval) without changing the secret; the recipe was replaced by `actions/checkout`.
- Proposed fix: a doc or recipe that cannot be run in its WP must say "not run" in its text and in the Result; the token requirements (resource owner, `pp-platform` only, Contents read-only, org approval) now live in the E0.6-md spec and `.github/README.md`. Prefer the pinned `actions/checkout` over hand-rolled git auth.
- Candidate source: new
- Scope: project-only
- Status: done (2026-11-10): the `wp` skill's Record step says to write "not run" in the text and in the Result

### 2026-11-10 The build roadmap still names Redis and MinIO after ADR-011 chose Valkey and SeaweedFS
- Symptom: `docs/roadmap/build-roadmap.md` (E0.4 and E14a.5 rows, and the E0.4 test-mode line) says Redis and MinIO, while ADR-011, the E0.4 spec and the running stack use Valkey and SeaweedFS.
- Evidence: build-roadmap.md lines 74, 118 and 292 against ADR-011 and `deploy/compose/docker-compose.yml`.
- Proposed fix: update those three rows in a docs pass (docs-check does not catch product-name drift); consider a grep check for `Redis|MinIO` outside ADR-011 in `make docs`.
- Candidate source: new
- Scope: project-only
- Status: triaged: kept (2026-11-10): fix the three rows in build-roadmap.md and add a grep check to `make docs` (small docs WP)

### 2026-11-10 A second agent re-ran a merge that was already done (E0.4)
- Symptom: another session reported "E0.4 was not merged or pushed" and left `main` mid-`git merge --squash` with conflicts in four doc files, 17 minutes after E0.4 had been squash-merged and pushed as `d90a4ed`.
- Evidence: a `SQUASH_MSG` file present in the git directory with no `MERGE_HEAD`; `git diff HEAD wp/E0.4-compose -- deploy` empty; the conflicts were the branch's older doc edits against newer `main`. Resolved with `git reset --merge` after backing the files up; nothing was lost.
- Proposed fix: before merging a WP branch, check the WP spec status and `git log main --grep=<ID>`; `/wp` preflight should refuse a WP whose Status is Done. Parallel sessions should start from `git fetch` and read `CURRENT_STATE.md` on `main`, not from a stale hand-off message.
- Candidate source: new
- Scope: general (agent-kit candidate)
- Status: done (2026-11-10): `/wp` preflight stops on a Done spec and checks `git log main --grep=<ID>`; `wp <ID> reopen` added

### 2026-11-10 The smoke spec's "six calls" does not name the portfolio reads (E0.8)
- Symptom: the spec asks for a client of six calls, while step 7 needs cash and quantity, which the OpenAPI file puts on `GET /account` and `GET /positions`. Cursor, Grok 4.7, guessed both calls and a cash snapshot before the order.
- Evidence: `docs/wp/E0.8.md` "What to build" item 3 and step 7; `contracts/openapi/ledger.yaml`.
- Proposed fix: list the operations in the spec, including the account read that captures cash before the buy.
- Candidate source: new
- Scope: project-only
- Status: triaged: rejected (2026-11-10): E0.8 is Done; the general lesson (list the operations a spec needs) is covered by the contract-WP review experiment

### 2026-11-10 The WP commit example is bash, and this shell is PowerShell (E0.8)
- Symptom: `git commit -m "$(cat <<'EOF'..."` failed before git ran (`The '<' operator is reserved for future use`). Cursor, Grok 4.7, retried with a PowerShell here-string.
- Evidence: ParserError `MissingFileSpecification` on that command during the E0.8 commit.
- Proposed fix: in the project `wp` skill, show the PowerShell here-string next to the bash heredoc.
- Candidate source: new
- Scope: project-only
- Status: done (2026-11-10): "Windows shell notes" and a PowerShell commit form in the `wp` skill

### 2026-11-09 A "data survives restart" claim was never tested, and the volume was empty (E0.4)
- Symptom: the committed E0.4 compose file mounted the Kafka volume at a path Kafka does not write to, so every `make down` lost all topics (they were silently recreated by `kafka-init`). `make test` stayed green because it only checks that things exist, not that they persisted.
- Evidence: topic IDs changed across `make down && make up`; Kafka's real data dir was `/tmp/kafka-logs` (`find / -name meta.properties`); acceptance check 4 of the spec is the check that exposes it, and had not been run before the first commit. Fixed in `docker-compose.yml` and `docker-compose.local.yml`. A first attempt at the comparison passed vacuously because the capture was empty (a path mangled by Git Bash); a non-empty guard caught it.
- Proposed fix: for any WP with a persistence promise, write the test that proves it (write a marker, restart, read it back) and make it part of `make test` or a named make target; add "run every acceptance check before the first commit" to the `infra` WP pitfalls. In scripts, assert the capture is non-empty before diffing.
- Candidate source: new
- Scope: general (agent-kit candidate)
- Status: done (2026-11-10): the `wp` skill's Verify step and the template pitfalls require all infra checks before the first commit and a marker-survives-restart proof

### 2026-11-09 Agent-written check scripts came out unreadable (E0.4)
- Symptom: `deploy/compose/check.sh` mixed plumbing, awk YAML parsing, `docker inspect` templates and silent `test`/`grep` assertions. The owner could not read it, and a failure printed no reason.
- Evidence: check.sh before the refactor; replaced by a checklist plus `verify` modes and `checks/timescale.sql`; the same awk parser had also been duplicated in `init/kafka-topics.sh`.
- Proposed fix: the "Scripts" rule in `docs/agent/conventions.md` (shell is glue, logic in a real language, checks are named asserts that print a reason, verification lives next to the thing). Add "is this script readable by a human?" to the WP review for `infra` WPs.
- Second finding, same day: the agent did this refactor as a chat request, outside `/wp`, and skipped the loop's Test and Review steps until the owner asked for them. The fresh-context review then found that the new rule contradicted its own example (a 100-line `kafka-topics.sh` vs "about 30 lines") and 5 low message and edge-case gaps, all fixed with break-it cases.
- Proposed fix (addition): a refactor of a WP's files should be treated as a continuation of that WP (run the loop, fresh-context review before "done"), not as a free-standing chat edit. Candidate for the `/wp` skill: "reopen WP <ID>".
- Candidate source: new
- Scope: general (agent-kit candidate)
- Status: done (2026-11-10): the "Scripts" rule is in conventions.md; the "reopen WP" idea moved into the re-run-merge entry above

### 2026-11-06 The fresh-context review caught what the acceptance checks didn't (E0.5)
- Symptom: E0.5 passed its 5 acceptance checks, but a fresh-context review found 3 high-severity contract problems:
  - the internal ledger API was reachable through the gateway;
  - the `Idempotency-Key` wasn't scoped per account;
  - register revealed whether an email exists.

  It also found 10 medium ones.
- Evidence: the E0.5 Result section; the fixes are in commit `f686d69`.
- Proposed fix: make the fresh-context review standard for every `spec` (contract) WP, not only for critical areas: contracts are where later critical WPs inherit mistakes. Add "who can reach this endpoint, and scoped to whom?" to the WP template's pitfalls for any API spec.
- Candidate source: ECC reviewer agents (security-reviewer, code-reviewer); agent-kit `/feature-spec` threat check
- Scope: general (agent-kit candidate)
- Tool: Claude Code (Opus 5.5), reviewer = Claude subagent
- Status: experiment (2026-11-10, in effect): the `wp` skill's Review step makes it standard for contract WPs and asks who can reach each endpoint; evaluate on the next contract WP

### 2026-11-06 The contracts gate is slow, and an agent's JS patch script mangled `$'`
- Symptom 1: `make test` in `contracts/` takes about 45 seconds, mostly 12 `npx redocly bundle` processes (two per API).
- Symptom 2: an agent's Node patch script used `String.replace(a, b)` with regex patterns ending in `$'` inside `b`. JavaScript reads `$'` as "the text after the match", which corrupted `common.yaml`. Caught at once by the lint (hundreds of unresolved refs); the files were restored from git.
- Proposed fix:
  - bundle once with Redocly's Node API (`@redocly/openapi-core`) inside `check.mjs` instead of 12 CLI calls;
  - agents should use `replace(a, () => b)` or `split/join` for literal text, or the editor tool.
- Candidate source: new
- Scope: project-only (the speed); general (the replace gotcha)
- Status: triaged: rejected (2026-11-10) for the 45-second gate: not painful yet; the `replace(a, () => b)` gotcha stays as an agent-kit candidate note

### 2026-11-06 A private SSH key was committed and pushed by `git add -A`
- Symptom: the owner's key pair (`pp-trade_id`, `pp-trade_id.pub`) sat untracked in the umbrella root. An agent's docs commit used `git add -A`, which staged both, and pushed them to pp-platform (private).
- Evidence: commit 95a2155, replaced by 3dd47e1 with a force-push (owner's OK, 2026-11-06). The key is treated as compromised and the owner replaces it. GitHub may keep the old commit reachable by its SHA until its garbage collection runs; GitHub Support can purge it.
- Fixes done:
  - `.gitignore` now ignores key and credential files (`*_id`, `*_id.pub`, `id_rsa*`, `id_ed25519*`, `*.pem`, `*.key`, `*.p12`, `*.pfx`);
  - `AGENTS.md` says to stage files by name and check `git status` before committing.
- Proposed fix: a secret scan in the pre-commit hooks of all five repos (gitleaks, MIT, or a small pattern check for private-key headers). E0.6 adds gitleaks in CI, but that's after the push.
- Candidate source: ECC skills/security-scan; agent-kit hooks (pre-bash could flag `git add -A`)
- Scope: general (agent-kit candidate)
- Tool: Claude Code (Opus 5.5)
- Status: done (2026-11-10): E0.13 added a pre-commit secret scan (private keys, well-known tokens, key-named files) to all five repos; CI gitleaks stays as the backstop

### 2026-11-05 check-docs reads backticked git tags as file paths
- Symptom: a tag name such as contracts/v0.1.0 in backticks is reported as "path does not exist", so tag names must be written without backticks.
- Evidence: 5 false positives while documenting ADR-015.
- Proposed fix: agent-kit's check-docs could skip backticked strings that match `git tag -l`, or accept a `<!-- check-docs: ok -->` marker on the line (it may already do so; check).
- Candidate source: agent-kit as is
- Scope: general (agent-kit candidate)
- Status: triaged: kept (2026-11-10, agent-kit candidate, low urgency)

### 2026-11-05 Two sessions took the same ADR number
- Symptom: the E0.9 session (another tool) wrote and accepted ADR-014 (repo per service plus a contracts repo). This session, unaware of it, also wrote an ADR-014 (domain repos). Its decision then superseded the first.
- Evidence: `docs/agent/decisions/` held two ADR-014 files; resolved by renumbering to ADR-015.
- Proposed fix: before writing an ADR, list `docs/agent/decisions/` and take the next free number; `/resume` should mention ADRs added since the last handoff. Also an agent-kit candidate: check-docs could flag duplicate ADR numbers.
- Candidate source: new
- Scope: general (agent-kit candidate)
- Status: triaged: kept (2026-11-10, agent-kit candidate, low urgency): a duplicate-ADR-number check in check-docs

### 2026-11-05 WP acceptance commands need an explicit Git Bash runner on Windows
- Symptom: the E0.3 acceptance commands use POSIX `grep` and `&&`; Cursor's configured PowerShell shell rejected or could not find them.
- Evidence: E0.3 required `grep -n "OrderOpened" -A30 events/schemas/*order*`; it passed only when run through `C:\Program Files\Git\bin\bash.exe`.
- Proposed fix: WP specs should say "run from Git Bash" for acceptance commands that use POSIX syntax, or give a PowerShell equivalent.
- Candidate source: new
- Scope: project-only
- Tool: Cursor
- Model: GPT-5.6 Terra
- Status: done (2026-11-10): "Windows shell notes" in the `wp` skill and a Windows line in the template pitfalls

### 2026-11-05 Project skills need a manual copy for Codex
- Symptom: the project skill `wp` lives in `.claude/skills/wp/`; Codex needs a copy in `.agents/skills/wp/`, kept in sync with `make sync-skills`.
- Evidence: this repo; agent-kit's `kit.mjs` only installs kit skills (it leaves foreign folders alone, which was checked by reinstalling).
- Proposed fix: let `kit.mjs install` also copy a project's own skills (for example from `.claude/skills/` folders not in the manifest) to the other tool folders.
- Candidate source: new
- Scope: general (agent-kit candidate)
- Status: triaged: kept (2026-11-10, agent-kit candidate, low urgency): `make sync-skills` is the workaround

### 2026-11-05 E0.2 implemented directly on main, Result not filled
- Symptom: E0.2 was committed directly on `main` without a WP branch, and its Result, state and roadmap were left stale.
- Evidence: `bf96a75` and `f3672a9` on `main`; `docs/wp/E0.2.md` still said Ready with an empty Result section.
- Proposed fix: add the WP checklist to root `AGENTS.md` so every tool sees the branch, verification, Result and closeout steps.
- Candidate source: new
- Scope: general (agent-kit candidate)
- Tool: Cursor
- Model: GPT-5.6 Terra
- Cause: the WP checklist was not in `AGENTS.md`.
- Status: done (2026-11-05): the checklist is in `AGENTS.md`; the project skill `wp` runs it (`/wp <ID>`); the pre-commit hook (`make hooks`) refuses WP code on `main`. Tested in a throwaway clone: code on main is blocked; docs on main, code on a branch, and squash merges are allowed.

### 2026-11-04 WP Result and one-folder scope conflict
- Symptom: E0.1's code scope was the repository root, while its required Result and session state live in `docs/`. Combining those files in the implementation commit failed the WP's outside-scope acceptance check.
- Evidence: the original combined commit `e202387` had to be split into `cdd7f02` (root implementation), `d0f9cda` (WP Result) and `91f68f9` (state).
- Proposed fix: state explicitly in the WP template whether Result and handoff documentation are exempt from the domain diff, or require them as separately scoped documentation commits.
- Candidate source: new
- Scope: project-only
- Status: done (2026-11-05): the WP template and the `wp` skill allow exactly four files outside the domain folder (the WP's own spec, `CURRENT_STATE.md`, `ROADMAP.md`, the friction log). Older specs' diff commands are read with that rule.

### 2026-11-04 Cursor lists every kit skill twice
- Symptom: with `--tools claude,codex`, Cursor loads the same skills from both `.claude/skills/` and `.agents/skills/`.
- Evidence: Cursor's skills docs list both folders; the repo has both since 2026-11-04. Not yet seen in a real Cursor session (**unverified**).
- Proposed fix: check in Cursor whether the duplicates cause confusion. If they do, let `kit.mjs` install Codex and Cursor from `.agents/skills/` only and drop Cursor's reliance on `.claude/skills/`, or ask Cursor to prefer one folder.
- Candidate source: new
- Scope: general (agent-kit candidate)
- Status: triaged: rejected (2026-11-10): never seen in a real Cursor session; reopen if it happens

### 2026-11-04 The first setup docs contradicted the roadmap on read models
- Symptom: the docs said "no service reads another service's database", but E4.4 and E6.5 read tick-writer's aggregates and Redis keys.
- Evidence: found by a code-architect-style review of the docs; resolved as [ADR-008](../decisions/ADR-008-published-read-models.md) (accepted 2026-11-04).
- Proposed fix: agent-kit's `/new-project` and `/plan` could run a consistency pass (an ECC code-architect-style blueprint) over the dependency table before writing absolute rules.
- Candidate source: ECC agents/code-architect
- Scope: general (agent-kit candidate)
- Status: triaged: kept (2026-11-10, agent-kit candidate, low urgency): a consistency pass in `/new-project` and `/plan`

### 2026-11-03 GNU make is missing on Windows, but the roadmap assumes `make up` and `make test`
- Symptom: `make` is not installed on the owner's Windows machine.
- Evidence: `which make` found nothing during setup.
- Proposed fix: install make on every machine and note it in context.md; or decide on a cross-platform runner in E0.1.
- Candidate source: new
- Scope: project-only
- Status: done (2026-11-10): make 4.4.1 is installed on the owner's machine (`make check-tools`)

### 2026-11-03 Shell heredocs broke while writing docs from an agent session
- Symptom: a quoted bash heredoc holding several markdown files failed with "unexpected EOF" in the agent's Git Bash.
- Evidence: the setup session; agent-kit's own architecture.md already lists this gotcha.
- Proposed fix: agent-kit's project-docs rules could tell agents to write files with the editor tool, never heredocs, on Windows.
- Candidate source: agent-kit as is (the gotcha exists, but only in the kit's own docs)
- Scope: general (agent-kit candidate)
- Status: done (2026-11-10) in this project (editor tool, here-strings, in the `wp` skill); the kit-level rule stays an agent-kit candidate

### 2026-11-03 agent-kit has no support for comparing agents or evaluating runs
- Symptom: the roadmap's comparison protocol (base tag, hidden checks, one variable, the run record) has no kit skill or template behind it.
- Evidence: agent-kit 1.7 skill list; ECC's agent-eval and eval-harness cover this.
- Proposed fix: a kit skill and template for WP comparison runs (task file, worktree per run, record fields, pass@k), seeded from [agent-comparison.md](agent-comparison.md).
- Candidate source: ECC agent-eval, eval-harness
- Scope: general (agent-kit candidate)
- Status: triaged: experiment (2026-11-10): run the first E6.3 and E7.1 comparison with this project's own protocol, then decide whether to promote it to agent-kit

### 2026-11-03 agent-kit keys changes by date; our WPs are keyed by ID
- Symptom: kit skills write specs to `docs/agent/changes/<date>-<slug>/`, while WPs need `docs/wp/<ID>.md`.
- Evidence: [ADR-001](../decisions/ADR-001-monorepo-and-docs-layout.md); CLAUDE.md has to redirect the skills.
- Proposed fix: a kit option (in AGENTS.md "Where things are") for a WP-spec folder keyed by ID, which feature-spec, plan and autopilot respect.
- Candidate source: new
- Scope: general (agent-kit candidate)
- Status: triaged: kept (2026-11-10, agent-kit candidate, low urgency): the CLAUDE.md redirect is the workaround

### 2026-11-03 Codex CLI teammates get no kit skills
- Symptom: `kit.mjs install --tools` supports claude and antigravity only; Codex CLI reads `AGENTS.md`, but gets no skill folders.
- Evidence: agent-kit README and kit.mjs options. Where Codex CLI loads repo skills from is **unverified**.
- Proposed fix: verify Codex's skill location, then add a `codex` target to kit.mjs and the installers (ECC ships a `.codex/` adapter that could be a reference).
- Candidate source: ECC .codex adapter (reference only)
- Scope: general (agent-kit candidate)
- Status: done: agent-kit `marco/main` 0e27ae5 adds `kit.mjs install --tools codex` (`.agents/skills/`); installed here on 2026-11-04. Codex reading repo skills from `.agents/skills` is per OpenAI's skills docs, not yet tried in a Codex session

### 2026-11-13 Large multi-file heredoc failed again on Windows (E2a.8)
- Tool: Claude Code, Sonnet 5.5
- Symptom: one Git Bash call that wrote eight test files with quoted heredocs failed with "unexpected EOF" and ran nothing; the files had to be rewritten with the editor tool. The `wp` skill already says to prefer the editor tool, but the agent still tried the heredoc first.
- Proposed fix: none new; the rule exists. A reminder at the top of the skill's build step ("write files with the editor tool, not heredocs") may help.
- Scope: this project
- Status: open (low)

### 2026-11-13 A component's first WP broke repo CI because the CI toolchain lives outside its folder (E2a.1)
- Tool: Claude Code, Sonnet 5.5
- Symptom: after the squash merge and push, pp-market-data `ci` went red (`uv: No such file or directory`). The WP spec said to stay inside the folder, but `ci.yml` (outside it) is where the toolchain setup goes, as its own header says. The wp skill's step 5 does not run the repo's CI before merging, so the failure was found only after the push.
- Proposed fix: for a component's first WP (and any WP that adds a toolchain), the spec lists `market-data:.github/workflows/ci.yml` as an allowed file outside the folder, and the wp skill says to push the WP branch and wait for CI before the squash merge.
- Scope: this project (the wp skill and the spec template)
- Status: open

### 2026-11-17 A long-running command failed silently on the owner's machine (E2a.10)
- Tool: Claude Code, Sonnet 5.5
- Symptom: the owner ran the hour-long parallel convert; it ended without a dataset, without progress and without a message they could read. The code collected worker results in order and waited for all workers before reporting, and printed nothing while running, so the cause could not be found afterwards. Tests had only covered tiny inputs, where none of this shows.
- Proposed fix: for any WP whose result is a command the owner runs for more than a few minutes, the acceptance checks include progress output and a failure that names what failed and arrives promptly (a test with one failing and one slow worker), and the wp skill's infra step says to ask 'what will the owner see at minute 1, 10 and on failure?'.
- Scope: this project (the wp skill and the spec template)
- Status: open

### 2026-11-19 Shell tool turned a backslash-n inside a script into a real newline (E3.1)
- Tool: Claude Code, Sonnet 5.5
- Symptom: a Python edit script run through a Bash heredoc wrote `\n` as a line break inside a Go string literal, and the file no longer compiled; a plain command without any removal was also blocked once by the removal safety check.
- Proposed fix: none new; edit files with the editor tool and never put escape sequences in a shell-fed script. Same family as the 2026-11-13 heredoc entry.
- Scope: this project
- Status: open (low)

### 2026-11-29 The compose stack does not start on a Linux machine with SELinux enforcing (E0.21)
- Tool: Claude Code, Sonnet 5.5
- Symptom: the first `make -C deploy up-app` on the Fedora machine stopped with `ls: /docker-entrypoint-initdb.d/10-ledger.sh: Permission denied` (Postgres, TimescaleDB and SeaweedFS exited), and the half-made volumes would have skipped the init scripts on the next start. The compose files were only ever run on Windows, so bind mounts have no SELinux label. Also, `uv` was missing for `make demo-data`, and the check for "the ledger answers 502" failed on every other run here because the missing `ledger` host sometimes times out (504).
- Proposed fix: a "Linux with SELinux" note in `deploy/compose/README.md` (done in E0.21: `chcon` of the init scripts, `topics.yaml` and `data`); `make check-tools` could warn when SELinux is enforcing and `uv` is missing. `:z` on the mounts was not used because it relabels the whole dataset folder.
- Scope: this project
- Status: open (low)


### 2026-11-29 The Go version of the module is newer than the Linux machine's, and a test counted goroutines with a call that over-counts (E5.4)
- Tool: Claude Code, Sonnet 5.5
- Symptom: `go test` refused (`go.mod requires go >= 1.27.3`, local 1.24.12). `GOSUMDB=off` in this environment also blocked the automatic toolchain download until it was set to the public checksum database for one command. `TestPublishStartsNoGoroutines` (E5.3) failed about one run in five under `-count=20`: `runtime.NumGoroutine` over-counts for a moment after earlier tests ended hundreds of goroutines (the dump at the peak showed none).
- Proposed fix: say in `docs/agent/context.md` how to use the module's toolchain on an older machine (`GOTOOLCHAIN=go1.27.3 GOSUMDB=sum.golang.org`); fixed the test (it now counts from a stack dump). Repeat concurrency tests with `-count=20` several times before trusting them.
- Scope: this project
- Status: open (low)

### 2026-11-24 Long shell commands with heredocs failed to parse, and a chained docs script half-applied (E5.1 to E5.3)
- Tool: Claude Code, Sonnet 5.5
- Symptom: several long `python - <<EOF` blocks in one Bash call were refused as "unexpected EOF" (nothing ran), a command with `make docs | tail` after a failed `&&` chain still committed and pushed (the pipe hides the exit code), and a Results script that failed on its third file left two Results written and the state docs unedited, so a second pass was needed. A break-it edit to an untracked file could not be undone with `git checkout`.
- Proposed fix: write scripts with the editor tool into the scratchpad and run them; make each docs edit its own idempotent step; check `make docs` with its own exit code before committing; copy a file before a break-it edit.
- Scope: this project (the wp skill)
- Status: open

## 2026-12-04, E6.5 (Claude Code, Sonnet 5.5)
- Tool: Claude Code, Sonnet 5.5
- Symptom: the spec said the account row is locked with `FOR UPDATE` and the account is created inside the gate transaction; both were wrong for the real schema (the idempotency key row has a foreign key to `accounts`, whose `KEY SHARE` lock deadlocks with `FOR UPDATE` under parallel orders, and the key row cannot precede the account). Found only by the 30-parallel test.
- Proposed fix: for specs on the money path, name the lock mode and the order of inserts against foreign keys, and run a parallel test early (before the happy-path polish).
- Scope: this project (spec template, money-path WPs)
- Status: open

## 2026-12-04, E6.6 (Claude Code, Sonnet 5.5)
- Tool: Claude Code, Sonnet 5.5
- Symptom: the fresh-context review found one high (a producer build or flush failure could stop the whole ledger host) and several medium gaps the 12 acceptance checks did not cover (lag line silent while failing, pooled guard connection keeping the lock, lock lost mid-round). The spec listed "a Kafka outage must not take the ledger down" as a pitfall but no check exercised a failure outside a round. Also librdkafka wrote broker addresses to stderr until its log handler was taken over, found only by a log assertion.
- Proposed fix: for a hosted background service, add an acceptance check "a failure at start-up or shutdown of the worker never stops the host", and for any native client, assert in a test that its own log output passes the no-secrets rule.
- Scope: this project (spec template for background workers)
- Status: open

## 2026-12-08, E6.7 (Claude Code, Opus 5.5)
- Symptom:
  - On the Fedora machine, `dnf install dotnet-sdk-10.0` gave SDK 10.0.108, but `global.json` asks for 10.0.403 or newer (`latestFeature` does not cross feature bands).
  - The ledger's `bin/` and `obj/` were owned by root (from an earlier container build), so `make test` failed with "access denied" until the owner ran `chown`.
  - Separately, the spec's index check ("no sort node, with and without status") was stricter than the planner. Break-it (d) passed on the first test set, because page edges fell between seconds.
- Proposed fix:
  - In `docs/agent/context.md`, note "install SDK 10.0.403 with dotnet-install.sh into ~/.dotnet on Linux" and "build containers must not write into the bind-mounted tree as root".
  - Write plan checks in specs as "uses index X, no sequential scan" unless a sort is truly the problem.
  - Every cursor-paging spec should name the test "a page edge inside a group of equal sort keys".
- Scope: this project (context.md, spec template for paged reads)
- Status: open

## 2026-12-10, E8.1 (Claude Code, Opus 5.5)

- **Break-it scripts that restore with `git checkout -- <file>` also throw away uncommitted work.** A review fix to `GetAccount.cs` that was not committed yet was lost when the break-it rerun restored the file. It was noticed in `git status` and re-applied. Commit, or `git stash`, before a break-it run, or restore from a saved copy of the file instead.
- **Counting Valkey reads with `keyspace_hits + keyspace_misses` is noisy.** StackExchange.Redis reads its own `__Booksleeve_TieBreak` key when it connects and on each configuration check. Count `cmdstat_hget` calls from `INFO commandstats` instead (the fresh review caught this).
- **A concurrency test that only asserts an invariant can pass without seeing the race.** Also assert that some samples were taken mid-run (the fresh review caught this too).

## 2026-12-10, E8.2 (Claude Code, Opus 5.5)

- **The spec's break-it (c) was weaker than written.** In the contract example, average × quantity rounds to the same micro-USD as the cost basis, so the break did not fail that check. When a break-it depends on rounding, compute in the spec which case catches it in both rounding directions.
- **The cheap edge tests the review suggested found a real 500.** A cost basis of 0 met `Price`'s "always above 0" rule, while the contract allows an `averageCost` of `0.00000000`. In money WPs, add zero and boundary rows by default, not only when a review suggests them.


## 2026-12-13, parallel run: E8.3 (Claude Code, Opus 5.5, parent) with E8.4 and E11.7 (Claude Code, Sonnet 5.5, delegated children)

- **Three WPs in parallel worked with one rule: the parent takes its own worktree (under `.worktrees/`, removed after the merge), each child the repo's main checkout of a repo nobody else touches that day (or the only branch in it).** T3's worktree isolation copies only the umbrella, not the nested domain repos, so `isolation: shared` plus a separate worktree for the parent was the working setup. The children wrote their Result drafts into the umbrella without committing; the parent committed docs.
- **The Sonnet children did good work and passed every check and break-it, but the fresh-context review still found one high in E11.7.** A 2xx whose body can't be parsed was classified as "not placed", which is a double-order risk. The review caught it; the child's own tests used a `null` body, which goes down another path. Keep the fresh review for lighter-model WPs even outside the critical areas.
- **The E8.4 spec had a frozen-clock trap:** "newest first" tests need the fake clock advanced between orders, because E6.5 stamps `filled_at` in whole seconds. The spec didn't say so, and the child lost one red-to-green cycle. Specs for history and order reads should name the clock.
- **The E8.4 spec's check 9 grep lacked `-r`.** It found nothing for the wrong reason. Acceptance greps over a directory need `-r`.
- **E8.3: the Valkey price in tests must be an 8-decimal string.** A test helper that wrote "100" gave `no-price` 422s on the first red run, mixed in with the expected 404s. Read the red output, not only the count.
- **The host shell prints a Node version warning on every command in the web folder** (both children noted it). It is harmless but clutters every tool result.

## 2026-12-13, second parallel run: E11.9, E2.7, E5.6 (Claude Code, Sonnet 5.5 children), E2.7b (Claude Code, Haiku 5.5 child), UF-1 and E2.7a (Opus 5.5, parent)

- **The D5 caller search in E2.7's spec paid off.** It found a compose check that would have been skipped silently (`|| true` on a call that became a 401) and an e2e test outside the folder that would have failed. Both became follow-up WPs (E2.7a, E2.7b) merged together with E2.7. A permission WP's spec should always ask for the list of callers.
- **A follow-up branch cut from a WP branch before its review conflicts at the squash.** E2.7b's base was E2.7's pre-review head, so squashing it after E2.7's reviewed squash conflicted on E2.7's own files. Keeping `main`'s side was safe here because E2.7b touched only `tick-writer/`, but check that the staged diff is only the follow-up's folder.
- **Break-its that a library or a template already covers stay green.** E2.7 (a): golang-jwt refused HS256 and `none` on key type even without the algorithm pin, so RS384/PS256 cases were needed. E11.9 (a): `Number` gives the same sign for valid strings, so only a spy or a coercion test catches it. E11.9: the disabled button hid the code guard. When a break-it stays green, find the layer that really guards, and test that.
- **The reviews again found what the children's own checks missed:** E11.9's two request races (a Load more during a Refresh, polls on a slow ledger), and E5.6's dependence on the ledger's outbox id order, now a money-path invariant in `critical.md`.
- **Haiku 5.5 handled a small, well-specified test WP fine** (E2.7b). It found and fixed a data race in the test's log buffer that the spec didn't mention, and it noticed that the spec predicted the wrong failure point.
- **Spec slips the children reported:** E5.6 said `event: error` where the contract uses `stream-error`, and gave a wrong relative contract path. E2.7b predicted the red run would fail at the second replay, but it fails at the first poll. Specs should copy event names from the contract and give paths from the test's own folder.
- 2026-12-30 (fourth parallel round): `make lock` records each repo's checked-out HEAD, so with a WP branch checked out (identity-edge on `wp/E17.2-ban` while it waited for the owner) it pins an unmerged commit; the parent caught it in the diff and set the line back to `main`. Proposed fix: `make lock` refuses (or warns) when a repo is not on its `branch` from `repos.json`. Also seen: a new upstream advisory (NU1903 with warnings as errors) turned the auth and gateway gates red on an untouched `main`; the child worked around it with `NuGetAudit=false` and reported it, which was right, but nothing runs the gates on `main` on a schedule to catch this earlier.
- 2027-01-01 (sixth parallel round): `make lock` pinned an unmerged WP branch again (trading on `wp/E14a.2-ledger-image`); caught in the diff, same fix as 2026-12-30, still not automated. `docs/database/build-schema.py` copied a hand-written `migrationBuilder.Sql(...)` statement without its `;`, which made `schema.sql` invalid as one script while every migration still ran; fixed in the generator, and found only because the parent applied the file to a throwaway database, which no check does automatically. Proposed: a `make -C docs/database check` that applies `schema.sql` to a throwaway TimescaleDB. Reviews again found real issues the builders' own break-it checks missed (a topic-policy regex that passed `compact,delete`; a relay that kept a fatally broken Kafka producer for ever; a test that never waited for the failure it named).
- 2027-01-02 (E0.24, Claude Code with Opus 5.6, Windows): Git for Windows' grep 3.0 aborts on `-i` with `-F`, so `test-app` could not pass on Windows at an E0.21 line. Also, checks that match `"key":"value"` by text break when a service returns JSON with spaces (the ledger replays stored `jsonb`). Proposed: move `checks/app.sh` to a Go test, as `deploy/AGENTS.md` already suggests for checks that outgrow shell.
