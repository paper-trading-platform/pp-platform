// agent-kit 1.7: script render
// HTML to PDF or PNG with the Chrome, Edge or Chromium already installed on the machine,
// run headless with a throwaway profile. Node built-ins only; nothing is downloaded.
//   node render.mjs <input.html> <output.pdf|output.png> [--size 1080x1080] [--scale 2] [--wait 5000] [--browser <path>]
//   node render.mjs --which
// PDF page size comes from the page's CSS (@page { size: ... }). PNG needs --size.
// Exit codes: 0 written, 1 error, 2 no browser found.

import { spawnSync } from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { pathToFileURL } from "node:url";

const args = process.argv.slice(2);
const flags = {};
const pos = [];
for (let i = 0; i < args.length; i++) {
  if (args[i].startsWith("--")) {
    const k = args[i].slice(2);
    if (k === "which") flags.which = true;
    else flags[k] = args[++i];
  } else pos.push(args[i]);
}

const exists = (p) => { try { return fs.statSync(p).isFile(); } catch { return false; } };

function findBrowser(explicit) {
  const fromEnv = explicit || process.env.AGENT_KIT_BROWSER;
  // an explicit choice is never silently replaced; resolved so forward slashes work on Windows (Edge fails silently otherwise)
  if (fromEnv) return exists(fromEnv) ? path.resolve(fromEnv) : null;
  const cands = [];
  if (process.platform === "win32") {
    for (const base of [process.env["PROGRAMFILES"], process.env["PROGRAMFILES(X86)"], process.env["LOCALAPPDATA"]].filter(Boolean)) {
      cands.push(path.join(base, "Google", "Chrome", "Application", "chrome.exe"));
      cands.push(path.join(base, "Microsoft", "Edge", "Application", "msedge.exe"));
      cands.push(path.join(base, "Chromium", "Application", "chrome.exe"));
    }
  } else if (process.platform === "darwin") {
    for (const app of ["Google Chrome", "Microsoft Edge", "Chromium"]) cands.push(`/Applications/${app}.app/Contents/MacOS/${app}`);
  } else {
    const dirs = (process.env.PATH || "").split(path.delimiter).filter(Boolean);
    for (const name of ["google-chrome", "google-chrome-stable", "chromium", "chromium-browser", "microsoft-edge", "microsoft-edge-stable"]) {
      for (const d of dirs) cands.push(path.join(d, name));
    }
  }
  return cands.find(exists) || null;
}

const noBrowser = () => {
  console.error("No Chrome, Edge or Chromium found (set AGENT_KIT_BROWSER or pass --browser <path>).\nFallback: open the HTML file in a browser and use Print -> Save as PDF (or take a screenshot).");
  process.exit(2);
};

if (flags.which) {
  const b = findBrowser(flags.browser);
  if (!b) { console.log("none"); process.exit(2); }
  console.log(b);
  process.exit(0);
}

const fail = (msg) => { console.error(msg); process.exit(1); };
const [input, output] = pos;
if (!input || !output) fail("usage: render.mjs <input.html> <output.pdf|output.png> [--size WxH] [--scale N] [--wait ms] [--browser path]");
if (/^[a-z][a-z0-9+.-]*:\/\//i.test(input) && !/^file:\/\//i.test(input)) fail("only local files are rendered; got a remote URL");
if (!exists(input)) fail(`input not found: ${input}`);
const kind = path.extname(output).toLowerCase();
if (kind !== ".pdf" && kind !== ".png") fail("output must end in .pdf or .png");

let size = null;
if (flags.size) {
  const m = /^(\d{2,5})x(\d{2,5})$/.exec(flags.size);
  if (!m) fail("--size must look like 1080x1080");
  size = [Number(m[1]), Number(m[2])];
}
if (kind === ".png" && !size) fail("PNG output needs --size WxH");
const scale = Number(flags.scale || 2);
const wait = Number(flags.wait || 5000);
if (!(scale > 0 && scale <= 4) || !(wait >= 0 && wait <= 120000)) fail("--scale must be 0-4 and --wait 0-120000");

const browser = findBrowser(flags.browser);
if (!browser) noBrowser();

const outAbs = path.resolve(output);
fs.mkdirSync(path.dirname(outAbs), { recursive: true });
if (exists(outAbs)) fs.unlinkSync(outAbs);
const url = pathToFileURL(path.resolve(input)).href;
const profile = fs.mkdtempSync(path.join(os.tmpdir(), "agent-kit-render-"));

function run(headless) {
  const a = [
    headless, "--disable-gpu", "--no-first-run", "--no-default-browser-check", "--disable-extensions",
    "--allow-file-access-from-files", `--user-data-dir=${profile}`, `--virtual-time-budget=${wait}`, "--hide-scrollbars",
  ];
  if (kind === ".pdf") a.push("--no-pdf-header-footer", `--print-to-pdf=${outAbs}`);
  else a.push(`--screenshot=${outAbs}`, `--window-size=${size[0]},${size[1]}`, `--force-device-scale-factor=${scale}`);
  a.push(url);
  return spawnSync(browser, a, { encoding: "utf8", timeout: 120000, windowsHide: true });
}

const sleep = (ms) => Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, ms);

// Edge's launcher can exit before the browser has written the file: wait for it to appear and stop growing.
function settle(limitMs) {
  const until = Date.now() + limitMs;
  let last = -1;
  while (Date.now() < until) {
    const size = exists(outAbs) ? fs.statSync(outAbs).size : 0;
    if (size > 0 && size === last) return true;
    last = size;
    sleep(300);
  }
  return exists(outAbs) && fs.statSync(outAbs).size > 0;
}

let res;
try {
  res = run("--headless=new");
  if (!settle(15000 + wait)) { res = run("--headless"); settle(15000 + wait); }
} finally {
  // the browser may still be shutting down and holding the profile: retry for a few seconds
  try { fs.rmSync(profile, { recursive: true, force: true, maxRetries: 20, retryDelay: 300 }); } catch { /* temp profile left for the OS to clean */ }
}

if (!exists(outAbs) || fs.statSync(outAbs).size === 0) {
  fail(`browser produced no output (${browser}, exit ${res.status})\n${String(res.stderr || "").trim().split("\n").slice(-6).join("\n")}`);
}
const buf = fs.readFileSync(outAbs);
if (kind === ".pdf") {
  if (buf.subarray(0, 4).toString("latin1") !== "%PDF") fail("output is not a PDF");
  const pages = (buf.toString("latin1").match(/\/Type\s*\/Page[^s]/g) || []).length;
  console.log(`wrote ${output} (${pages} page${pages === 1 ? "" : "s"}, ${buf.length} bytes)`);
} else {
  if (buf.readUInt32BE(0) !== 0x89504e47) fail("output is not a PNG");
  console.log(`wrote ${output} (${buf.readUInt32BE(16)}x${buf.readUInt32BE(20)})`);
}
