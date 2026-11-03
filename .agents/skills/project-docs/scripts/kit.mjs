#!/usr/bin/env node
// agent-kit 1.7: script kit
// Puts the kit's skills inside a project repo, keeps them up to date, removes them, and marks a
// project's docs with the template they follow. Global installs (links into ~/.claude, ~/.cursor,
// ~/.gemini) are done by install.ps1 / install.sh instead.
//
//   node <kit>/project-docs/scripts/kit.mjs install   <repo> [--set core|all|a,b,c] [--tools claude,codex,antigravity] [--force]
//   node <kit>/project-docs/scripts/kit.mjs status    <repo>
//   node <kit>/project-docs/scripts/kit.mjs uninstall <repo> [--force]
//   node <kit>/project-docs/scripts/kit.mjs mark-docs <repo> [--dry-run]
//   node <kit>/project-docs/scripts/kit.mjs next      <repo> [--json]
//   node <kit>/project-docs/scripts/kit.mjs hooks     <repo> [--scope local|project] [--tools claude,cursor] [--remove]
//
// install copies skills into <repo>/.claude/skills (read by Claude Code and Cursor), with
// --tools codex into <repo>/.agents/skills (read by Codex CLI and Cursor), and with
// --tools antigravity into <repo>/.agent/skills. It records every file and its hash in
// <repo>/.agent-kit.json. Running it again with a newer kit replaces only the files nobody edited;
// edited files are listed and left alone (--force overwrites them). Commit the copies and the
// manifest: the whole team then uses the same version, and an upgrade is one reviewable diff.
//
// next prints the project's state (note, specs, plans, git, stamp, doc errors) and what to run
// next, with the reason; --json for scripts and the /next skill. It only reads.
//
// hooks registers the kit's opt-in hooks (project-docs/scripts/hooks.mjs): Claude Code's
// SessionStart, Stop and PreToolUse(Bash), and Cursor's stop (the only Cursor event that worked
// in the 1.6 spike). --scope local (default) writes .claude/settings.local.json pointing at this
// kit; --scope project writes .claude/settings.json pointing at the in-repo copy (install first),
// for a team. The owner's own hooks are kept; the kit's entries carry "--agent-kit-hook" and are
// recorded in .agent-kit.json, so --remove and uninstall take out exactly them.
// install --hooks runs it with --scope project after copying the skills.
//
// uninstall removes the copied skills (unedited ones, or all with --force) and the manifest.
// It never touches the project's own docs (AGENTS.md, CLAUDE.md, docs/agent/): those are the
// project's, not the kit's.

import crypto from "node:crypto";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { MARKER, templateFor } from "./lib.mjs";
import { projectState, suggestions } from "./state.mjs";

const kitRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..", "..");
const MANIFEST = ".agent-kit.json";
const TOOL_DIRS = { claude: ".claude/skills", codex: ".agents/skills", antigravity: ".agent/skills" };
// Skills a teammate needs in daily work. Milestone and setup skills (plan, autopilot,
// new-project, adopt-project, incident) stay with whoever runs the project; add them with --set all.
const CORE = ["project-docs", "feature-brief", "feature-spec", "feature-report", "bugfix", "pr", "explain", "docs-check", "resume", "handoff", "next"];

const [command, repoArg, ...rest] = process.argv.slice(2);
const flags = {};
for (let i = 0; i < rest.length; i++) {
  if (!rest[i].startsWith("--")) continue;
  const key = rest[i].slice(2);
  const next = rest[i + 1];
  if (next && !next.startsWith("--")) { flags[key] = next; i++; } else flags[key] = true;
}

const usage = () => {
  console.log(fs.readFileSync(fileURLToPath(import.meta.url), "utf8").split("\n").filter((l) => l.startsWith("//   ")).map((l) => l.slice(3)).join("\n"));
  process.exit(1);
};
if (!command || !repoArg) usage();
const repo = path.resolve(repoArg);
if (!fs.existsSync(repo)) { console.error(`No such folder: ${repo}`); process.exit(1); }

// ---- helpers
const kitVersion = () => {
  const log = path.join(kitRoot, "project-docs", "CHANGELOG.md");
  return (fs.readFileSync(log, "utf8").match(/Current version: \*\*(\d+\.\d+)\*\*/) || [])[1] || "unknown";
};
// Hash with normalized line endings, so a Windows checkout (CRLF) doesn't look edited.
const hashText = (buf) => crypto.createHash("sha256").update(buf.toString("utf8").replace(/\r\n/g, "\n")).digest("hex");
const hashFile = (p) => (fs.existsSync(p) ? hashText(fs.readFileSync(p)) : null);
const posix = (p) => p.split(path.sep).join("/");
const listFiles = (dir) => {
  const out = [];
  const walk = (d) => {
    for (const e of fs.readdirSync(d, { withFileTypes: true })) {
      if (e.name.startsWith(".") || e.name.endsWith("-workspace") || e.name === "node_modules") continue;
      const p = path.join(d, e.name);
      if (e.isDirectory()) walk(p); else out.push(p);
    }
  };
  walk(dir);
  return out;
};
const kitSkills = () => fs.readdirSync(kitRoot, { withFileTypes: true })
  .filter((e) => e.isDirectory() && fs.existsSync(path.join(kitRoot, e.name, "SKILL.md")))
  .map((e) => e.name);
const readManifest = () => {
  const p = path.join(repo, MANIFEST);
  return fs.existsSync(p) ? JSON.parse(fs.readFileSync(p, "utf8")) : null;
};
const removeEmptyDirs = (dir, stop) => {
  let d = dir;
  while (d.startsWith(stop) && d !== stop && fs.existsSync(d) && fs.readdirSync(d).length === 0) {
    fs.rmdirSync(d);
    d = path.dirname(d);
  }
};
// Files that only matter for developing the kit.
const DEV_ONLY = new Set(["evals.json"]);
const today = () => new Date().toISOString().slice(0, 10);

// ---- install / upgrade
function install() {
  const all = kitSkills();
  const old = readManifest();
  const setFlag = flags.set || old?.set || "core";
  let skills = setFlag === "all" ? all : setFlag === "core" ? CORE : String(setFlag).split(",").map((s) => s.trim());
  const unknown = skills.filter((s) => !all.includes(s));
  if (unknown.length) { console.error(`Unknown skills: ${unknown.join(", ")} (have: ${all.join(", ")})`); process.exit(1); }
  if (!skills.includes("project-docs")) skills = ["project-docs", ...skills]; // every skill reads it
  const tools = String(flags.tools || old?.tools?.join(",") || "claude").split(",").map((t) => t.trim());
  for (const t of tools) if (!TOOL_DIRS[t]) { console.error(`Unknown tool "${t}" (use: ${Object.keys(TOOL_DIRS).join(", ")}; Cursor reads .claude/skills and .agents/skills)`); process.exit(1); }

  const oldFiles = old?.files || {};
  const files = {};
  const report = { added: [], updated: [], same: [], keptEdited: [], keptForeign: [], removed: [], keptRemoved: [] };

  for (const tool of tools) {
    for (const skill of skills) {
      for (const src of listFiles(path.join(kitRoot, skill))) {
        if (DEV_ONLY.has(path.basename(src))) continue; // the kit's own test cases, not for projects
        const relInSkill = path.relative(path.join(kitRoot, skill), src);
        const destRel = posix(path.join(TOOL_DIRS[tool], skill, relInSkill));
        const dest = path.join(repo, destRel);
        const content = fs.readFileSync(src);
        const newHash = hashText(content);
        const curHash = hashFile(dest);
        if (curHash === null) {
          fs.mkdirSync(path.dirname(dest), { recursive: true });
          fs.writeFileSync(dest, content);
          files[destRel] = newHash; report.added.push(destRel);
        } else if (curHash === newHash) {
          files[destRel] = newHash; report.same.push(destRel);
        } else if (flags.force || oldFiles[destRel] === curHash) {
          fs.writeFileSync(dest, content);
          files[destRel] = newHash; report.updated.push(destRel);
        } else if (oldFiles[destRel]) {
          files[destRel] = oldFiles[destRel]; report.keptEdited.push(destRel); // still the kit's, edited here
        } else {
          report.keptForeign.push(destRel); // a file the kit didn't put there
        }
      }
    }
  }
  // Files the kit put there before but no longer ships (a skill dropped from the set, a file removed).
  for (const [f, h] of Object.entries(oldFiles)) {
    if (files[f] !== undefined || report.keptForeign.includes(f)) continue;
    const p = path.join(repo, f);
    if (!fs.existsSync(p)) continue;
    if (flags.force || hashFile(p) === h) { fs.rmSync(p); removeEmptyDirs(path.dirname(p), repo); report.removed.push(f); }
    else { files[f] = h; report.keptRemoved.push(f); }
  }

  const manifest = {
    kit: kitVersion(),
    updated: today(),
    set: setFlag,
    tools,
    skills,
    note: "Skills copied from agent-kit. Edit them in the kit, not here; `kit.mjs install` replaces unedited files on upgrade.",
    files: Object.fromEntries(Object.entries(files).sort()),
    ...(old?.hooks ? { hooks: old.hooks } : {}),
  };
  fs.writeFileSync(path.join(repo, MANIFEST), JSON.stringify(manifest, null, 2) + "\n");

  const from = old ? `${old.kit} → ${manifest.kit}` : manifest.kit;
  console.log(`agent-kit ${from}: ${skills.length} skills into ${tools.map((t) => TOOL_DIRS[t]).join(", ")} (set: ${setFlag})`);
  console.log(`  added ${report.added.length}, updated ${report.updated.length}, unchanged ${report.same.length}, removed ${report.removed.length}`);
  const list = (title, arr, hint) => { if (arr.length) { console.log(`\n${title} (${arr.length}) — ${hint}`); arr.forEach((f) => console.log(`  ${f}`)); } };
  list("Edited in this repo, left as is", report.keptEdited, "merge the kit's version by hand, or rerun with --force to take it");
  list("Not put there by the kit, left as is", report.keptForeign, "rename yours, or rerun with --force to replace it");
  list("No longer shipped but edited here, left as is", report.keptRemoved, "delete by hand if unused");
  console.log(`\nCommit ${MANIFEST} with the copied skills. Docs in AGENTS.md and docs/agent/ are not touched by this command.`);
  if (flags.hooks) { flags.scope = flags.scope || "project"; flags.tools = flags["hook-tools"] || "claude"; hooks(); }
}

// When a hook last ran for this repo, from the stamps hooks.mjs keeps in the temp folder.
const hookLastRun = () => {
  try {
    const dir = path.join(os.tmpdir(), "agent-kit-hooks");
    const runs = fs.readdirSync(dir).map((f) => { try { return JSON.parse(fs.readFileSync(path.join(dir, f), "utf8")); } catch { return null; } })
      .filter((x) => x && x.root && path.resolve(x.root) === repo).map((x) => x.lastRun).sort();
    return runs.length ? `; last ran ${runs.at(-1)}` : "; not run yet";
  } catch { return "; not run yet"; }
};

// ---- status
function status() {
  const m = readManifest();
  if (!m) { console.log(`No ${MANIFEST}: the kit's skills are not installed in this repo (global installs don't show here).`); return; }
  if (m.hooks) console.log(`Hooks: ${m.hooks.scope} scope, ${m.hooks.tools.join(", ")} (${m.hooks.files.join(", ")})${hookLastRun()}`);
  if (!m.skills) return;
  const edited = Object.entries(m.files).filter(([f, h]) => fs.existsSync(path.join(repo, f)) && hashFile(path.join(repo, f)) !== h).map(([f]) => f);
  const missing = Object.keys(m.files).filter((f) => !fs.existsSync(path.join(repo, f)));
  const current = kitVersion();
  console.log(`Installed: agent-kit ${m.kit} (${m.updated}), set ${m.set}, tools ${m.tools.join(", ")}`);
  console.log(`Skills: ${m.skills.join(", ")}`);
  console.log(`Kit available: ${current}${current !== m.kit ? "  → run install again to upgrade" : ""}`);
  if (edited.length) { console.log(`\nEdited here (${edited.length}):`); edited.forEach((f) => console.log(`  ${f}`)); }
  if (missing.length) { console.log(`\nMissing (${missing.length}): reinstall restores them`); missing.forEach((f) => console.log(`  ${f}`)); }
}

// ---- uninstall
function uninstall() {
  const m = readManifest();
  if (!m) { console.log(`No ${MANIFEST} in ${repo}; nothing to remove.`); return; }
  if (m.hooks) { removeHooksFrom(m.hooks.files); delete m.hooks; }
  const kept = [];
  let removed = 0;
  for (const [f, h] of Object.entries(m.files)) {
    const p = path.join(repo, f);
    if (!fs.existsSync(p)) continue;
    if (flags.force || hashFile(p) === h) { fs.rmSync(p); removeEmptyDirs(path.dirname(p), repo); removed++; }
    else kept.push(f);
  }
  if (kept.length) {
    m.files = Object.fromEntries(kept.map((f) => [f, m.files[f]]));
    fs.writeFileSync(path.join(repo, MANIFEST), JSON.stringify(m, null, 2) + "\n");
    console.log(`Removed ${removed} files. Kept ${kept.length} edited file(s) (rerun with --force to remove them too):`);
    kept.forEach((f) => console.log(`  ${f}`));
  } else {
    fs.rmSync(path.join(repo, MANIFEST));
    console.log(`Removed ${removed} files and ${MANIFEST}.`);
  }
  console.log("The project's docs (AGENTS.md, CLAUDE.md, docs/agent/) stay: they belong to the project. Delete them by hand only if the project drops the structure.");
}

// ---- mark-docs: add "<!-- agent-kit X.Y: template <name> -->" under the title of each doc
function markDocs() {
  const agents = path.join(repo, "AGENTS.md");
  const stamp = fs.existsSync(agents) ? (fs.readFileSync(agents, "utf8").match(/Docs structure: agent-kit (\d+\.\d+)/) || [])[1] : undefined;
  if (!stamp) { console.error('AGENTS.md has no "Docs structure: agent-kit X.Y" stamp; set it first.'); process.exit(1); }
  const docs = [];
  const base = path.join(repo, "docs", "agent");
  if (fs.existsSync(base)) for (const f of listFiles(base)) if (f.endsWith(".md")) docs.push(f);
  let marked = 0, skipped = 0;
  for (const f of docs) {
    const r = posix(path.relative(repo, f));
    const t = templateFor(r);
    if (!t) { skipped++; continue; }
    const text = fs.readFileSync(f, "utf8");
    if (MARKER.test(text)) continue;
    // Living docs follow the structure the stamp names. Records (changes/, decisions/) were written
    // with whatever template existed then; "legacy" says so, and they are never rewritten.
    const version = t.living ? stamp : "legacy";
    const marker = `<!-- agent-kit ${version}: template ${t.name} -->`;
    const eol = text.includes("\r\n") ? "\r\n" : "\n";
    const lines = text.split(/\r?\n/);
    const h1 = lines.findIndex((l) => /^# /.test(l));
    if (h1 >= 0) lines.splice(h1 + 1, 0, marker); else lines.unshift(marker);
    if (!flags["dry-run"]) fs.writeFileSync(f, lines.join(eol));
    console.log(`${flags["dry-run"] ? "would mark" : "marked"} ${r}  (${t.name}, ${version})`);
    marked++;
  }
  console.log(`\n${marked} docs ${flags["dry-run"] ? "to mark" : "marked"}; ${skipped} not from a kit template (left alone).`);
}

// ---- hooks: merge the kit's entries into the tools' settings, or remove them
const HOOK_MARK = "--agent-kit-hook";
const isKitHook = (h) => [h.command, ...(h.args || [])].some((x) => String(x || "").includes(HOOK_MARK));
const readJson = (file) => {
  if (!fs.existsSync(file)) return {};
  const text = fs.readFileSync(file, "utf8");
  if (!text.trim()) return {};
  try { return JSON.parse(text); } catch (e) { console.error(`${posix(path.relative(repo, file))} is not valid JSON (${e.message}); nothing changed.`); process.exit(1); }
};
const writeJson = (file, data) => {
  fs.mkdirSync(path.dirname(file), { recursive: true });
  const tmp = file + ".agent-kit-tmp";
  fs.writeFileSync(tmp, JSON.stringify(data, null, 2) + "\n");
  fs.renameSync(tmp, file); // never a half-written settings file
};
// Drop the kit's entries from one event list, keeping everything else as it was.
const withoutKit = (groups = []) => groups
  .map((g) => (g.hooks ? { ...g, hooks: g.hooks.filter((h) => !isKitHook(h)) } : g))
  .filter((g) => !(g.hooks && g.hooks.length === 0) && !(g.command && isKitHook(g)));

function hookFiles(scope, tools) {
  const files = [];
  if (tools.includes("claude")) files.push(posix(path.join(".claude", scope === "project" ? "settings.json" : "settings.local.json")));
  if (tools.includes("cursor")) files.push(".cursor/hooks.json");
  return files;
}
function removeHooksFrom(files) {
  for (const rel of files) {
    const file = path.join(repo, rel);
    if (!fs.existsSync(file)) continue;
    const data = readJson(file);
    if (!data.hooks) continue;
    for (const ev of Object.keys(data.hooks)) {
      data.hooks[ev] = withoutKit(data.hooks[ev]);
      if (!data.hooks[ev].length) delete data.hooks[ev];
    }
    if (!Object.keys(data.hooks).length) delete data.hooks;
    const onlyVersion = rel.endsWith("hooks.json") && Object.keys(data).every((k) => k === "version");
    if (!Object.keys(data).length || onlyVersion) fs.rmSync(file); else writeJson(file, data);
    console.log(`  removed the kit's hooks from ${rel}`);
  }
}
function hooks() {
  const m = readManifest();
  if (flags.remove) {
    const files = m?.hooks?.files || hookFiles("local", ["claude", "cursor"]).concat(hookFiles("project", ["claude"]));
    removeHooksFrom(files);
    if (m?.hooks) {
      delete m.hooks;
      if (m.skills) saveManifest(m); else fs.rmSync(path.join(repo, MANIFEST)); // it only held the hooks
    }
    return;
  }
  const scope = flags.scope || "local";
  if (!["local", "project"].includes(scope)) { console.error('--scope is "local" or "project"'); process.exit(1); }
  const tools = String(flags.tools || "claude").split(",").map((t) => t.trim());
  for (const t of tools) if (!["claude", "cursor"].includes(t)) { console.error(`Unknown tool "${t}" for hooks (claude, cursor)`); process.exit(1); }
  const inRepo = posix(path.join(".claude", "skills", "project-docs", "scripts", "hooks.mjs"));
  if (scope === "project" && !fs.existsSync(path.join(repo, inRepo))) { console.error(`--scope project needs the in-repo copy (${inRepo}); run "kit.mjs install <repo>" first, or use --scope local.`); process.exit(1); }
  const script = scope === "project" ? `${"$"}{CLAUDE_PROJECT_DIR}/${inRepo}` : posix(path.join(kitRoot, "project-docs", "scripts", "hooks.mjs"));
  const files = hookFiles(scope, tools);
  // Re-registering replaces the kit's earlier entries everywhere they were recorded.
  if (m?.hooks?.files) removeHooksFrom(m.hooks.files.filter((f) => !files.includes(f)));
  const entry = (sub) => ({ type: "command", command: "node", args: [script, sub, HOOK_MARK], timeout: 15 });
  for (const rel of files) {
    const file = path.join(repo, rel);
    const data = readJson(file);
    data.hooks = data.hooks || {};
    if (rel.endsWith("hooks.json")) {
      data.version = data.version || 1;
      const cursorScript = scope === "project" ? inRepo : script;
      data.hooks.stop = withoutKit(data.hooks.stop);
      data.hooks.stop.push({ command: `node "${cursorScript}" stop --tool cursor ${HOOK_MARK}`, timeout: 15, loop_limit: 1 });
    } else {
      for (const [ev, matcher, sub] of [["SessionStart", "startup|resume|clear|compact", "session-start"], ["Stop", undefined, "stop"], ["PreToolUse", "Bash", "pre-bash"]]) {
        data.hooks[ev] = withoutKit(data.hooks[ev]);
        data.hooks[ev].push({ ...(matcher ? { matcher } : {}), hooks: [entry(sub)] });
      }
    }
    writeJson(file, data);
    console.log(`  ${rel}: the kit's hooks registered (${rel.endsWith("hooks.json") ? "stop" : "SessionStart, Stop, PreToolUse(Bash)"})`);
  }
  const man = m || { kit: kitVersion(), updated: today(), files: {} };
  man.hooks = { scope, tools, files, ...(m?.hooks?.deploy ? { deploy: m.hooks.deploy } : {}) };
  saveManifest(man);
  if (scope === "local") {
    const gi = path.join(repo, ".gitignore");
    const ignored = fs.existsSync(gi) && /settings\.local\.json/.test(fs.readFileSync(gi, "utf8"));
    if (!ignored) console.log("  note: .claude/settings.local.json points at this machine's kit; keep it out of git (add it to .gitignore).");
    if (tools.includes("cursor")) console.log("  note: .cursor/hooks.json names this machine's kit path too; don't commit it, or use --scope project.");
  }
  console.log("Hooks are on for this repo. Remove them with: kit.mjs hooks <repo> --remove (or uninstall).");
}
const saveManifest = (m) => fs.writeFileSync(path.join(repo, MANIFEST), JSON.stringify(m, null, 2) + "\n");

// ---- next: the state and what to run, read-only
function next() {
  const state = projectState(repo);
  const list = suggestions(state);
  if (flags.json) { console.log(JSON.stringify({ state, suggestions: list }, null, 2)); return; }
  const g = state.git;
  console.log(`Next: ${list[0].command} — ${list[0].because}`);
  for (const x of list.slice(1, 3)) console.log(`Then: ${x.command} — ${x.because}`);
  const bits = [];
  if (state.note) bits.push(`note updated ${state.note.updated || "?"}`);
  if (state.note?.inFlight) bits.push(`in flight: ${state.note.inFlight.length > 120 ? state.note.inFlight.slice(0, 117) + "…" : state.note.inFlight}`);
  const sp = state.specs;
  bits.push(`specs: ${sp.approved.length} approved, ${sp.inProgress.length} in progress, ${sp.draft.length} draft, ${sp.doneNoReport.length} done without report`);
  bits.push(g.available ? `git: ${g.branch || "detached"}, ${g.dirty} uncommitted, ${g.base ? `${g.unmerged.length} not merged into ${g.base}` : "no base branch yet"}` : "git: no git");
  bits.push(`docs: ${state.docs.errors} errors, ${state.docs.warnings} warnings · stamp ${state.stamp || "none"}, kit ${state.kit || "?"}`);
  console.log(`\nState: ${bits.join(" · ")}`);
}

const commands = { install, status, uninstall, "mark-docs": markDocs, next, hooks };
if (!commands[command]) usage();
commands[command]();
