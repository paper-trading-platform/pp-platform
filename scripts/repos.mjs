#!/usr/bin/env node
// Multi-repo helper for the pp-platform umbrella (ADR-014). Node built-ins only.
//
//   node scripts/repos.mjs folders        component folders of the umbrella and of every cloned repo (one per line)
//   node scripts/repos.mjs clone          clone every repo whose folder is missing (needs its url in repos.json)
//   node scripts/repos.mjs pull           git pull --ff-only in every repo that has an upstream
//   node scripts/repos.mjs status         branch, dirty or clean, ahead/behind, for the umbrella and every repo
//   node scripts/repos.mjs hooks          set core.hooksPath=.githooks in the umbrella and every repo
//   node scripts/repos.mjs lock           write repos.lock.json: folder -> current commit of each repo
//   node scripts/repos.mjs checkout-lock  check out the locked commit in every repo (detached HEAD; for comparisons and e2e)
//   node scripts/repos.mjs repo-of <path> print the git folder (umbrella "." or a repo folder) that owns a path
import { execFileSync } from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const manifest = JSON.parse(fs.readFileSync(path.join(root, "repos.json"), "utf8"));
const lockFile = path.join(root, "repos.lock.json");

const git = (cwd, ...args) => execFileSync("git", args, { cwd, encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] }).trim();
const tryGit = (cwd, ...args) => { try { return git(cwd, ...args); } catch { return null; } };
const isRepo = (dir) => fs.existsSync(path.join(dir, ".git"));
const repoDir = (r) => path.join(root, r.folder);

function folders() {
  const out = manifest.umbrella.components.filter((c) => fs.existsSync(path.join(root, c)));
  for (const r of manifest.repos) {
    if (!isRepo(repoDir(r))) { console.error(`(not cloned: ${r.folder}, run make clone)`); continue; }
    for (const c of r.components) if (fs.existsSync(path.join(repoDir(r), c))) out.push(`${r.folder}/${c}`);
  }
  console.log(out.join("\n"));
}

function clone() {
  let failed = 0;
  for (const r of manifest.repos) {
    const dir = repoDir(r);
    if (isRepo(dir)) { console.log(`ok      ${r.folder} (present)`); continue; }
    if (!r.url) { console.error(`missing ${r.folder}: no url in repos.json yet`); failed++; continue; }
    execFileSync("git", ["clone", "--branch", r.branch, r.url, dir], { stdio: "inherit" });
    console.log(`cloned  ${r.folder}`);
  }
  process.exitCode = failed ? 1 : 0;
}

function pull() {
  for (const dir of [root, ...manifest.repos.map(repoDir)]) {
    const name = path.relative(root, dir) || ".";
    if (!isRepo(dir)) { console.log(`skip    ${name} (not cloned)`); continue; }
    if (!tryGit(dir, "rev-parse", "--abbrev-ref", "@{upstream}")) { console.log(`skip    ${name} (no upstream)`); continue; }
    console.log(`pull    ${name}: ${git(dir, "pull", "--ff-only")}`);
  }
}

function status() {
  for (const dir of [root, ...manifest.repos.map(repoDir)]) {
    const name = (path.relative(root, dir) || ".").padEnd(14);
    if (!isRepo(dir)) { console.log(`${name} not cloned`); continue; }
    const branch = tryGit(dir, "symbolic-ref", "--short", "-q", "HEAD") || `detached@${git(dir, "rev-parse", "--short", "HEAD")}`;
    const dirty = git(dir, "status", "--porcelain") ? "dirty" : "clean";
    const ab = tryGit(dir, "rev-list", "--left-right", "--count", "HEAD...@{upstream}");
    const track = ab ? `ahead ${ab.split(/\s+/)[0]} behind ${ab.split(/\s+/)[1]}` : "no upstream";
    console.log(`${name} ${branch.padEnd(28)} ${dirty.padEnd(6)} ${track}`);
  }
}

function hooks() {
  for (const dir of [root, ...manifest.repos.map(repoDir)]) {
    const name = path.relative(root, dir) || ".";
    if (!isRepo(dir)) { console.log(`skip    ${name} (not cloned)`); continue; }
    git(dir, "config", "core.hooksPath", ".githooks");
    console.log(`hooks   ${name}`);
  }
}

function lock() {
  const locked = {};
  for (const r of manifest.repos) {
    if (!isRepo(repoDir(r))) { console.error(`cannot lock: ${r.folder} not cloned`); process.exit(1); }
    if (git(repoDir(r), "status", "--porcelain")) { console.error(`cannot lock: ${r.folder} has uncommitted changes`); process.exit(1); }
    locked[r.folder] = git(repoDir(r), "rev-parse", "HEAD");
  }
  fs.writeFileSync(lockFile, JSON.stringify(locked, null, 2) + "\n");
  console.log(`wrote repos.lock.json (${Object.keys(locked).length} repos)`);
}

function checkoutLock() {
  const locked = JSON.parse(fs.readFileSync(lockFile, "utf8"));
  for (const [folder, sha] of Object.entries(locked)) {
    const dir = path.join(root, folder);
    if (git(dir, "status", "--porcelain")) { console.error(`stop: ${folder} has uncommitted changes`); process.exit(1); }
    git(dir, "checkout", "-q", sha);
    console.log(`${folder.padEnd(14)} at ${sha.slice(0, 7)} (detached; git -C ${folder} switch main to return)`);
  }
}

function repoOf(p) {
  const rel = path.relative(root, path.resolve(root, p)).split(path.sep).join("/");
  const r = manifest.repos.find((x) => rel === x.folder || rel.startsWith(x.folder + "/"));
  console.log(r ? r.folder : ".");
}

const [cmd, arg] = process.argv.slice(2);
const commands = { folders, clone, pull, status, hooks, lock, "checkout-lock": checkoutLock, "repo-of": () => repoOf(arg || ".") };
if (!commands[cmd]) { console.error(`usage: node scripts/repos.mjs ${Object.keys(commands).join("|")}`); process.exit(2); }
commands[cmd]();
