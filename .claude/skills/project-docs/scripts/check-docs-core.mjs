// agent-kit 1.7: script check-docs-core
// The checks behind check-docs.mjs, as a function other scripts can call (kit.mjs next, hooks.mjs).
// checkDocs(root) returns { root, docs, errors, warnings }; it prints nothing and never exits.

import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { MARKER, requiredSections, templateFor, versionAtLeast } from "./lib.mjs";

const kitDir = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const SKIP_DIRS = new Set(["node_modules", ".git", "target", "dist", "build", ".next", "coverage", ".venv", "venv", "__pycache__", "vendor"]);

export function checkDocs(rootArg = ".") {
const root = path.resolve(rootArg);
const errors = [];
const warnings = [];
const err = (where, msg) => errors.push(`${where}  ${msg}`);
const warn = (where, msg) => warnings.push(`${where}  ${msg}`);

// ---- collect docs
const docs = [];
const walk = (dir, out, filter) => {
  if (!fs.existsSync(dir)) return;
  for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
    if (SKIP_DIRS.has(e.name)) continue;
    const p = path.join(dir, e.name);
    if (e.isDirectory()) walk(p, out, filter);
    else if (filter(p)) out.push(p);
  }
};
for (const f of ["AGENTS.md", "CLAUDE.md"]) if (fs.existsSync(path.join(root, f))) docs.push(path.join(root, f));
walk(path.join(root, "docs", "agent"), docs, (p) => p.endsWith(".md"));
if (docs.length === 0) return { root, docs: 0, errors, warnings };
const rel = (p) => path.relative(root, p).replace(/\\/g, "/");
const topLevel = new Set(fs.readdirSync(root));

// History and plans describe the past or the future; only links are checked there.
const isRecord = (r) => /^docs\/agent\/changes\//.test(r);

// ---- per-line checks
const pathToken = /`([^`\s]+)`/g;
for (const file of docs) {
  const r = rel(file);
  const lines = fs.readFileSync(file, "utf8").split(/\r?\n/);
  let inFence = false;
  lines.forEach((line, i) => {
    const where = `${r}:${i + 1}`;
    if (/^\s*```/.test(line)) inFence = !inFence;
    if (line.includes("check-docs: ok")) return;

    const machinePath = /\b[A-Za-z]:[\\/](Users|home|Documents|Projects)[\\/]/i.test(line) || /\/c\/Users\//i.test(line);
    if (/file:\/\/\//i.test(line)) {
      err(where, "file:/// link; use a repo-relative path");
    } else if (machinePath && r === "docs/agent/context.md") {
      warn(where, "machine-specific path; fine for saying where a clone lives, nowhere else");
    } else if (machinePath) {
      err(where, "machine-specific path; use a repo-relative path");
    } else if (/(^|[\s`(])\/(home|Users)\/[a-z0-9._-]+\//i.test(line)) {
      warn(where, "absolute home-directory path; prefer ~ or a repo-relative path unless it is a real server path");
    }

    for (const m of line.matchAll(/[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}/g)) {
      const addr = m[0];
      if (/@(example\.(com|org|net)|users\.noreply\.github\.com)$/i.test(addr)) continue;
      if (/^(git|noreply|no-reply)@/i.test(addr)) continue;
      warn(where, `email address "${addr}": keep personal addresses out of docs; mark functional ones with <!-- check-docs: ok -->`);
    }

    for (const m of line.matchAll(/\]\(([^)\s#]+)(#[^)]*)?\)/g)) {
      const target = m[1];
      if (/^(https?:|mailto:|tel:)/i.test(target)) continue;
      if (/^file:/i.test(target)) continue; // reported above
      if (target.includes("<")) continue;
      if (!fs.existsSync(path.resolve(path.dirname(file), decodeURIComponent(target)))) err(where, `broken link -> ${target}`);
    }

    if (inFence || isRecord(r)) return;
    for (const m of line.matchAll(pathToken)) {
      if (/branch(es)?\W{0,3}$/i.test(line.slice(0, m.index))) continue; // a branch name like feat/x
      let p = m[1].replace(/[),.;]+$/, "").replace(/#.*$/, "").replace(/:\d+(-\d+)?$/, "");
      if (!p.includes("/") || /[<>*{}$]/.test(p) || p.includes("://")) continue;
      if (/^[A-Za-z0-9_.-]+:[^/]/.test(p)) continue; // sibling repo reference: repo-name:path
      if (p.startsWith("~") || p.startsWith("/") || p.startsWith("..")) continue;
      if (p.startsWith("./")) p = p.slice(2);
      const first = p.split("/")[0];
      if (!topLevel.has(first)) continue; // not a repo path (a route, a package name, …)
      if (!fs.existsSync(path.join(root, p))) err(where, `path does not exist: ${p} (planned files belong in changes/, other repos as repo-name:path)`);
    }
  });
}

// ---- kit stamp
const agents = path.join(root, "AGENTS.md");
const changelog = path.join(kitDir, "CHANGELOG.md");
if (fs.existsSync(agents)) {
  const stamp = fs.readFileSync(agents, "utf8").match(/Docs structure: agent-kit (\d+\.\d+)/);
  const current = fs.existsSync(changelog) ? (fs.readFileSync(changelog, "utf8").match(/Current version: \*\*(\d+\.\d+)\*\*/) || [])[1] : undefined;
  if (!stamp) warn("AGENTS.md", 'no "Docs structure: agent-kit X.Y" stamp');
  else if (current && stamp[1] !== current) {
    const [a, b] = [stamp[1], current].map((v) => v.split(".").map(Number));
    if (a[0] < b[0] || (a[0] === b[0] && a[1] < b[1])) warn("AGENTS.md", `docs structure ${stamp[1]} is behind the kit (${current}); say "upgrade the kit docs"`);
  }
}

// ---- template markers and the sections each template promises
const stampVersion = fs.existsSync(agents) ? (fs.readFileSync(agents, "utf8").match(/Docs structure: agent-kit (\d+\.\d+)/) || [])[1] : undefined;
const headings = (text) => new Set([...text.matchAll(/^#{2,3} +(.+?)\s*$/gm)].map((m) => m[1].trim().toLowerCase()));
let unmarked = 0;
const behind = [];
for (const file of docs) {
  const r = rel(file);
  const t = templateFor(r);
  if (!t) continue;
  const text = fs.readFileSync(file, "utf8");
  const m = text.match(MARKER);
  if (!m) {
    if (t.living && stampVersion && versionAtLeast(stampVersion, "1.5")) unmarked++;
    continue;
  }
  const [line, version] = m;
  if (line.includes("check-docs: ok") || text.includes("<!-- check-docs: ok sections -->")) continue;
  if (t.living && stampVersion && versionAtLeast(stampVersion, version) && version !== stampVersion) {
    behind.push(`${r} (${version})`);
  }
  const have = headings(text);
  for (const s of requiredSections(m[3], version)) {
    if (!have.has(s.toLowerCase())) warn(r, `missing section "${s}" (required by the ${m[3]} template)`);
  }
}
if (unmarked) warn("docs/agent", `${unmarked} living docs have no agent-kit template marker; run kit.mjs mark-docs`);
if (behind.length) warn("docs/agent", `${behind.length} living docs follow a template older than the structure (${stampVersion}); bring their sections up to date and bump their markers: ${behind.slice(0, 6).join(", ")}${behind.length > 6 ? ", …" : ""}`);

// ---- every feature is reachable from the overview docs, and nothing built is still called planned
// "Planned: …" or "- Later: …" at the start of an item, "(planned)", "is planned", "not built", "coming soon";
// not "can be planned and built", which is a capability.
const PLANNED = /(^\s*(?:[-*]\s*)?(?:\*\*)?(?:planned|later|coming soon|not built( yet)?)\b)|\((?:planned|coming soon|not built( yet)?)\)|\b(?:is|are) (?:planned|not built)\b|\bcoming soon\b/i;
const featureDir = path.join(root, "docs", "agent", "features");
if (fs.existsSync(featureDir)) {
  const read = (n) => { const p = path.join(root, "docs", "agent", n); return fs.existsSync(p) ? fs.readFileSync(p, "utf8") : null; };
  const product = read("product.md");
  const architecture = read("architecture.md");
  for (const f of fs.readdirSync(featureDir).filter((n) => n.endsWith(".md"))) {
    const text = fs.readFileSync(path.join(featureDir, f), "utf8");
    if (text.includes("<!-- check-docs: ok coverage -->")) continue;
    for (const [name, body] of [["product.md", product], ["architecture.md", architecture]]) {
      if (body !== null && !body.includes(`features/${f}`)) warn(`docs/agent/${name}`, `never links features/${f}; a reader of the overview can't find it`);
    }
    if (product === null) continue;
    const title = ((text.match(/^# +(?:Feature: *)?(.+?)\s*$/m) || [])[1] || "").toLowerCase();
    product.split(/\r?\n/).forEach((l, i) => {
      if (l.includes("check-docs: ok") || !PLANNED.test(l)) return;
      const low = l.toLowerCase();
      if (low.includes(`features/${f}`.toLowerCase()) || (title.split(/\s+/).length >= 2 && low.includes(title))) {
        warn(`docs/agent/product.md:${i + 1}`, `calls "${title || f}" planned or not built, but features/${f} exists`);
      }
    });
  }
}

// ---- tests named in the risk map must exist somewhere in the code
const criticalFiles = [];
const critical = path.join(root, "docs", "agent", "critical.md");
if (fs.existsSync(critical)) criticalFiles.push(critical);
walk(path.join(root, "docs", "agent", "critical"), criticalFiles, (p) => p.endsWith(".md"));
if (criticalFiles.length) {
  const sources = [];
  walk(root, sources, (p) => /\.(ts|tsx|js|jsx|mjs|cjs|rs|py|go|java|kt|rb|cs|php|swift)$/.test(p) && !rel(p).startsWith("docs/"));
  let haystack = null;
  const names = new Set(sources.map((s) => path.basename(s)));
  const exists = (name) => {
    if (/\.[a-z]{1,4}$/i.test(name)) return names.has(name); // a test file named without its folder
    if (haystack === null) haystack = sources.map((s) => fs.readFileSync(s, "utf8")).join("\n");
    return haystack.includes(name);
  };
  for (const file of criticalFiles) {
    const lines = fs.readFileSync(file, "utf8").split(/\r?\n/);
    let inTests = false;
    lines.forEach((line, i) => {
      if (/^#{1,4} /.test(line)) inTests = /test/i.test(line);
      const testLine = inTests || /tests? (that )?guard/i.test(line);
      if (!testLine || line.includes("check-docs: ok")) return;
      for (const m of line.matchAll(/`([^`\s]+)`/g)) {
        let name = m[1];
        if (name.includes("/") || /[<>*]/.test(name)) continue; // paths are checked above
        name = name.split("::").pop();
        if (name.length < 4) continue;
        if (!exists(name)) warn(`${rel(file)}:${i + 1}`, `test "${m[1]}" not found in the code`);
      }
    });
  }
}

return { root, docs: docs.length, errors, warnings };
}
