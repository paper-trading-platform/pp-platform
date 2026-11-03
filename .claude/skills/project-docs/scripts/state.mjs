// agent-kit 1.7: script state
// The mechanical state of a project, gathered from its docs and git in well under a second and
// without the network, and the ordered "what next" suggestions built from it. Used by
// `kit.mjs next` (and /next) and by the session-start hook, so both say the same thing.
// Reads only: never writes, fetches or runs the project's gate.

import { execFileSync } from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { checkDocs } from "./check-docs-core.mjs";

const kitDir = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const DAY = 24 * 60 * 60 * 1000;
const read = (p) => (fs.existsSync(p) ? fs.readFileSync(p, "utf8").replace(/\r\n/g, "\n") : null);

// git with fixed arguments (no shell); null when git is missing or this isn't a repo.
const git = (repo, args) => {
  try { return execFileSync("git", ["-C", repo, ...args], { encoding: "utf8", stdio: ["ignore", "pipe", "ignore"], timeout: 3000 }).trim(); }
  catch { return null; }
};

function changeFolders(repo) {
  const dir = path.join(repo, "docs", "agent", "changes");
  if (!fs.existsSync(dir)) return [];
  return fs.readdirSync(dir, { withFileTypes: true }).filter((e) => e.isDirectory()).map((e) => path.join(dir, e.name));
}

function readSpec(folder) {
  const text = read(path.join(folder, "spec.md"));
  if (text === null) return null;
  const status = ((text.match(/^Status:\s*([A-Za-z][A-Za-z ]*?)\b(?:\s*\(|\s*·|\s*$)/m) || [])[1] || "unknown").trim();
  const title = ((text.match(/^# +(?:Spec: *)?(.+?)\s*$/m) || [])[1] || path.basename(folder));
  const done = (text.match(/^\s*- \[x\]/gim) || []).length;
  const open = (text.match(/^\s*- \[ \]/gm) || []).length;
  return { folder: path.basename(folder), title, status, tasks: { done, total: done + open }, report: fs.existsSync(path.join(folder, "report.md")) };
}

function readPlan(folder) {
  const text = read(path.join(folder, "plan.md"));
  if (text === null) return null;
  const status = ((text.match(/^Status:\s*([A-Za-z][A-Za-z ]*?)\b(?:\s*\(|\s*·|\s*$)/m) || [])[1] || "unknown").trim();
  const rows = text.split("\n").filter((l) => /^\| *\w+ *\| *\[/.test(l)).map((l) => l.split("|").map((c) => c.trim()));
  // columns: #, change, lane, depends, touches, spec status, approved, result
  const approvedOpen = rows.filter((r) => /approved|in progress/i.test(r[6] || "")).length;
  return { folder: path.basename(folder), status, changes: rows.length, waiting: approvedOpen };
}

// opts.docs = false skips the check-docs pass (the stop hook runs it itself, only when docs changed);
// opts.git = "light" reads only the last commit date (the stop hook needs nothing else).
export function projectState(repoArg = ".", opts = {}) {
  const repo = path.resolve(repoArg);
  const now = Date.now();
  const agents = read(path.join(repo, "AGENTS.md"));
  const note = read(path.join(repo, "docs", "agent", "CURRENT_STATE.md"));
  const updated = note && (note.match(/^Updated:\s*(\d{4}-\d{2}-\d{2})/m) || [])[1];
  const line = (name) => note && ((note.match(new RegExp(`^- ${name}:\\s*(.+)$`, "m")) || [])[1] || null);

  const specs = [];
  const plans = [];
  for (const f of changeFolders(repo)) {
    if (/-plan-/.test(path.basename(f))) { const p = readPlan(f); if (p) plans.push(p); continue; }
    const s = readSpec(f);
    if (s) specs.push(s);
  }
  const by = (st) => specs.filter((s) => s.status.toLowerCase() === st);

  let gitState = { available: false };
  if (opts.git === "light") {
    const lastCommit = git(repo, ["log", "-1", "--format=%cs"]);
    gitState = { available: lastCommit !== null, lastCommit, unmerged: [], dirty: 0 };
  } else if (git(repo, ["rev-parse", "--is-inside-work-tree"]) === "true") {
    const release = read(path.join(repo, "docs", "agent", "release.md")) || "";
    const named = (release.match(/\b(main|master|trunk|develop)\b/) || [])[1];
    const base = [named, "main", "master"].find((b) => b && git(repo, ["rev-parse", "--verify", "--quiet", `refs/heads/${b}`]) !== null) || null;
    const branch = git(repo, ["branch", "--show-current"]);
    const dirty = (git(repo, ["status", "--porcelain"]) || "").split("\n").filter(Boolean).length;
    const unmerged = base ? (git(repo, ["branch", "--no-merged", base, "--format=%(refname:short)"]) || "").split("\n").filter(Boolean) : [];
    const lastCommit = git(repo, ["log", "-1", "--format=%cs"]);
    gitState = { available: true, branch, base, dirty, unmerged, lastCommit };
  }

  const docs = opts.docs === false ? { docs: null, errors: [], warnings: [] } : checkDocs(repo);
  const changelog = read(path.join(kitDir, "CHANGELOG.md")) || "";
  return {
    repo,
    note: note === null ? null : {
      updated: updated || null,
      ageDays: updated ? Math.floor((now - Date.parse(updated)) / DAY) : null,
      inFlight: line("In flight"),
      next: line("Next step"),
    },
    specs: {
      approved: by("approved"), inProgress: by("in progress"), draft: by("draft"),
      doneNoReport: by("done").filter((s) => !s.report),
    },
    plans,
    git: gitState,
    stamp: agents ? ((agents.match(/Docs structure: agent-kit (\d+\.\d+)/) || [])[1] || null) : null,
    kit: (changelog.match(/Current version: \*\*(\d+\.\d+)\*\*/) || [])[1] || null,
    docs: { count: docs.docs, errors: docs.errors.length, warnings: docs.warnings.length, firstErrors: docs.errors.slice(0, 3) },
  };
}

const older = (a, b) => a && b && Date.parse(a) < Date.parse(b);
const behind = (stamp, kit) => {
  if (!stamp || !kit) return false;
  const [a, b] = [stamp, kit].map((v) => v.split(".").map(Number));
  return a[0] < b[0] || (a[0] === b[0] && a[1] < b[1]);
};

// Ordered: the first one is what to do now. Each says why, with the evidence.
export function suggestions(s) {
  const out = [];
  const add = (command, because) => out.push({ command, because });
  if (s.docs.count === 0 && !(s.note || s.stamp)) add("/adopt-project (or /new-project)", "no AGENTS.md or docs/agent/ here");
  if (s.docs.errors) add("/docs-check", `check-docs finds ${s.docs.errors} error(s), first: ${s.docs.firstErrors[0]}`);
  const ready = s.specs.inProgress.filter((x) => x.tasks.total > 0 && x.tasks.done === x.tasks.total && !x.report);
  for (const x of ready) add("/feature-report", `spec "${x.title}" is In progress with all ${x.tasks.total} tasks ticked and no report`);
  for (const x of s.specs.inProgress.filter((y) => !ready.includes(y))) add(`continue "${x.title}"`, `spec In progress, ${x.tasks.done}/${x.tasks.total} tasks done${s.git.dirty ? `; ${s.git.dirty} uncommitted file(s)` : ""}`);
  for (const x of s.specs.doneNoReport) add("/feature-report", `spec "${x.title}" is Done but has no report`);
  if (s.specs.approved.length) {
    const inPlan = s.plans.some((p) => p.waiting > 0);
    add(inPlan ? "/autopilot" : "build the approved spec", `${s.specs.approved.length} approved spec(s) not started: ${s.specs.approved.slice(0, 3).map((x) => `"${x.title}"`).join(", ")}`);
  }
  if (s.specs.draft.length) add("review and approve the drafts", `${s.specs.draft.length} spec(s) in Draft: ${s.specs.draft.slice(0, 3).map((x) => `"${x.title}"`).join(", ")}`);
  if (s.git.available && s.git.unmerged.length >= 3) add("/pr (or merge what's confirmed)", `${s.git.unmerged.length} branches not merged into ${s.git.base}`);
  if (behind(s.stamp, s.kit)) add("/adopt-project: upgrade the kit docs", `docs structure ${s.stamp} is behind the kit (${s.kit})`);
  if (s.docs.count && !s.note) add("/handoff", "no CURRENT_STATE.md");
  else if (s.note && (s.note.ageDays > 7 || older(s.note.updated, s.git.lastCommit))) add("/handoff", `CURRENT_STATE.md updated ${s.note.updated}, last commit ${s.git.lastCommit || "unknown"}`);
  if (!out.length) add("/brainstorm", "nothing in flight, nothing waiting");
  return out;
}
