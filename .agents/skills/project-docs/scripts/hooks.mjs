#!/usr/bin/env node
// agent-kit 1.7: script hooks
// The kit's opt-in hooks: a short state at session start, check-docs once at the end of a turn
// that changed the docs (errors only), a one-time reminder about missing reports or a stale
// note, and a question before pushing to the main branch or deploying. Registered in a repo
// by `kit.mjs hooks <repo>`; the tool calls it with a subcommand and the event's JSON on stdin.
//
//   node hooks.mjs session-start                (Claude Code SessionStart)
//   node hooks.mjs stop [--tool cursor]         (Claude Code Stop; Cursor stop)
//   node hooks.mjs pre-bash                     (Claude Code PreToolUse, matcher Bash)
//
// Rules: quiet when nothing is wrong; never writes project files, never calls the network,
// never runs the project's gate; any failure of its own exits 0 silently, so a hook can never
// break the tool. Only a deliberate "ask" or "block" changes what the tool does.

import crypto from "node:crypto";
import { execFileSync } from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { checkDocs } from "./check-docs-core.mjs";
import { projectState, suggestions } from "./state.mjs";

const MAX_CONTEXT = 1600; // characters, about 400 tokens
const STAMP_DIR = path.join(os.tmpdir(), "agent-kit-hooks");
const WEEK = 7 * 24 * 60 * 60 * 1000;

const args = process.argv.slice(2);
const sub = args[0];
const tool = args.includes("--tool") ? args[args.indexOf("--tool") + 1] : "claude";

function readInput() {
  if (process.stdin.isTTY) return {};
  try { const raw = fs.readFileSync(0, "utf8"); return raw.trim() ? JSON.parse(raw) : {}; } catch { return {}; }
}

// The repo root: the folder with AGENTS.md or .git, from the payload's cwd or the tool's project dir.
function findRoot(input) {
  let d = path.resolve(input.cwd || process.env.CLAUDE_PROJECT_DIR || process.env.CURSOR_PROJECT_DIR || (input.workspace_roots || [])[0] || process.cwd());
  for (let i = 0; i < 40; i++) {
    if (fs.existsSync(path.join(d, "AGENTS.md")) || fs.existsSync(path.join(d, ".git"))) return d;
    const up = path.dirname(d);
    if (up === d) break;
    d = up;
  }
  return null;
}

const hash = (s) => crypto.createHash("sha256").update(s).digest("hex").slice(0, 16);
// One stamp per session (Claude Code gives a session id; Cursor's payload may be empty, so a day per project).
const sessionKey = (input, root) => hash(input.session_id || input.conversation_id || `${tool}:${root}:${new Date().toISOString().slice(0, 10)}`);
const stampPath = (key) => path.join(STAMP_DIR, `${key}.json`);
const readStamp = (key) => { try { return JSON.parse(fs.readFileSync(stampPath(key), "utf8")); } catch { return null; } };
const writeStamp = (key, data) => {
  fs.mkdirSync(STAMP_DIR, { recursive: true });
  const tmp = stampPath(key) + ".tmp";
  fs.writeFileSync(tmp, JSON.stringify({ ...data, lastRun: new Date().toISOString() }));
  fs.renameSync(tmp, stampPath(key));
};

// A fingerprint of the docs: every file's path, size and mtime under docs/agent, plus AGENTS.md.
function docsFingerprint(root) {
  const parts = [];
  const walk = (dir) => {
    if (!fs.existsSync(dir)) return;
    for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
      const p = path.join(dir, e.name);
      if (e.isDirectory()) walk(p);
      else { const st = fs.statSync(p); parts.push(`${p}:${st.size}:${st.mtimeMs}`); }
    }
  };
  for (const f of ["AGENTS.md", "CLAUDE.md"]) { const p = path.join(root, f); if (fs.existsSync(p)) { const st = fs.statSync(p); parts.push(`${p}:${st.size}:${st.mtimeMs}`); } }
  walk(path.join(root, "docs", "agent"));
  return hash(parts.sort().join("\n"));
}

// ASCII only: on Windows the tool may decode hook output in another code page (an arrow arrived as mojibake in the live test).
const ascii = (t) => t.replace(/\u2192/g, "->").replace(/[\u2013\u2014]/g, "-").replace(/\u2026/g, "...").replace(/[\u2018\u2019]/g, "'").replace(/[\u201c\u201d]/g, "'").replace(/[^\t\n\r\x20-\x7e]/g, "?");
const out = (obj) => process.stdout.write(ascii(typeof obj === "string" ? obj : JSON.stringify(obj)));

// ---- session-start: a short state for the agent
function sessionStart(input, root) {
  // Old stamps go first, so the folder never grows.
  try { for (const f of fs.readdirSync(STAMP_DIR)) { const p = path.join(STAMP_DIR, f); if (Date.now() - fs.statSync(p).mtimeMs > WEEK) fs.rmSync(p); } } catch { /* no folder yet */ }
  const key = sessionKey(input, root);
  writeStamp(key, { root, docs: docsFingerprint(root), reminded: [] });
  const s = projectState(root);
  if (!s.note && !s.stamp) return; // not a kit project: say nothing
  const list = suggestions(s);
  const lines = [`agent-kit: next -> ${list[0].command} (${list[0].because})`];
  if (list[1]) lines.push(`then -> ${list[1].command} (${list[1].because})`);
  if (s.note?.inFlight) lines.push(`in flight: ${s.note.inFlight}`);
  if (s.docs.errors) lines.push(`check-docs errors: ${s.docs.errors} (first: ${s.docs.firstErrors[0]})`);
  lines.push(`note updated ${s.note?.updated || "never"}; read docs/agent/CURRENT_STATE.md before working.`);
  let text = lines.join("\n");
  if (text.length > MAX_CONTEXT) text = text.slice(0, MAX_CONTEXT - 3) + "...";
  out(text);
}

// ---- stop: check-docs when the docs changed (errors only), then one-time reminders
function stop(input, root) {
  if (input.stop_hook_active) return; // already continuing because of a stop hook: let it stop
  const key = sessionKey(input, root);
  const stamp = readStamp(key) || { root, docs: null, reminded: [] };
  const fp = docsFingerprint(root);
  const say = (text, isError) => {
    if (tool === "cursor") return out({ followup_message: text });
    if (isError) return out({ decision: "block", reason: text });
    return out({ hookSpecificOutput: { hookEventName: "Stop", additionalContext: text } });
  };
  if (fp !== stamp.docs) {
    const r = checkDocs(root);
    if (r.errors.length) {
      // The fingerprint is not recorded, so the next turn checks again until the errors are fixed.
      writeStamp(key, stamp);
      const shown = r.errors.slice(0, 5).map((e) => `- ${e}`).join("\n");
      return say(`agent-kit: check-docs found ${r.errors.length} error(s) in the docs changed this turn. Fix them before stopping:\n${shown}${r.errors.length > 5 ? "\n- …" : ""}`, true);
    }
    stamp.docs = fp;
  }
  const s = projectState(root, { docs: false, git: "light" });
  const due = [];
  for (const x of s.specs.inProgress) {
    if (x.tasks.total && x.tasks.done === x.tasks.total && !x.report) due.push([`report:${x.folder}`, `spec "${x.title}" has every task ticked and no report: run /feature-report`]);
  }
  if (s.note && s.git.lastCommit && s.note.updated && Date.parse(s.note.updated) < Date.parse(s.git.lastCommit)) {
    due.push([`note:${s.git.lastCommit}`, `CURRENT_STATE.md (updated ${s.note.updated}) is older than the last commit (${s.git.lastCommit}): consider /handoff before ending the session`]);
  }
  const fresh = due.filter(([id]) => !stamp.reminded.includes(id));
  stamp.reminded.push(...fresh.map(([id]) => id));
  writeStamp(key, stamp);
  if (fresh.length) say(`agent-kit reminder (once):\n${fresh.map(([, t]) => `- ${t}`).join("\n")}`, false);
}

// ---- pre-bash: ask before a push to the base branch, a force push, or a deploy
const DEPLOY = [
  /\b(npm|pnpm|yarn|bun)\s+(run\s+)?deploy\b/, /\bwrangler\s+(deploy|publish)\b/, /\bfly(ctl)?\s+deploy\b/,
  /\bvercel\b.*--prod\b/, /\bnetlify\s+deploy\b.*--prod\b/, /\bkubectl\s+(apply|rollout)\b/, /\bhelm\s+(upgrade|install)\b/,
  /\bterraform\s+apply\b/, /\bdocker\s+(--context|-H)\s+\S+.*\bup\b/, /\bdocker\s+compose\b.*(--context|-H)\s+\S+.*\bup\b/,
];
function baseBranch(root) {
  const release = (() => { try { return fs.readFileSync(path.join(root, "docs", "agent", "release.md"), "utf8"); } catch { return ""; } })();
  return (release.match(/\b(main|master|trunk)\b/) || [])[1] || "main";
}
function currentBranch(root) {
  try { return execFileSync("git", ["-C", root, "branch", "--show-current"], { encoding: "utf8", stdio: ["ignore", "pipe", "ignore"], timeout: 2000 }).trim(); } catch { return ""; }
}
export function riskyCommand(command, { base = "main", current = "", extra = [] } = {}) {
  for (const part of command.split(/&&|\|\||;|\|/).map((p) => p.trim())) {
    const push = part.match(/\bgit\s+push\b(.*)$/);
    if (push) {
      const rest = push[1];
      if (/(^|\s)(-f|--force|--force-with-lease)(\s|=|$)/.test(rest)) return "a force push";
      const words = rest.split(/\s+/).filter((w) => w && !w.startsWith("-"));
      const refs = words.slice(1); // words[0] is the remote
      const target = (r) => r.split(":").pop().replace(/^refs\/heads\//, "");
      if (refs.some((r) => target(r) === base)) return `a push to ${base}`;
      if (refs.length === 0 && current === base) return `a push from ${base}`;
      if (refs.some((r) => r === "HEAD") && current === base) return `a push to ${base}`;
    }
    for (const re of [...DEPLOY, ...extra]) if (re.test(part)) return "a deploy command";
  }
  return null;
}
function preBash(input, root) {
  const command = input.tool_input?.command || input.command || "";
  if (!command) return;
  let extra = [];
  try { extra = (JSON.parse(fs.readFileSync(path.join(root, ".agent-kit.json"), "utf8")).hooks?.deploy || []).map((p) => new RegExp(p)); } catch { /* none */ }
  const why = riskyCommand(command, { base: baseBranch(root), current: /\bgit\s+push\b/.test(command) ? currentBranch(root) : "", extra });
  if (!why) return;
  const reason = `agent-kit: this is ${why}; the kit asks the owner first.`;
  if (tool === "cursor") return out({ permission: "ask", user_message: reason, agent_message: reason });
  out({ hookSpecificOutput: { hookEventName: "PreToolUse", permissionDecision: "ask", permissionDecisionReason: reason } });
}

const isMain = process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url);
if (isMain) {
  try {
    const input = readInput();
    const root = findRoot(input);
    if (root) ({ "session-start": sessionStart, stop, "pre-bash": preBash })[sub]?.(input, root);
  } catch { /* a hook never breaks the tool */ }
  process.exitCode = 0;
}
