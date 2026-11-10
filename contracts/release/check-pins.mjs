// Checks every domain repo's contracts.version pin (E0.10, ADR-015).
// A pin is one line, `contracts/vX.Y.Z`, exact, with one LF, naming an existing tag of this repo.
// Run: node release/check-pins.mjs   (or: make -C contracts check-pins)
import { execFileSync } from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const PIN = /^contracts\/v[0-9]+\.[0-9]+\.[0-9]+\n$/;
const FORMAT_HINT = "expected one line `contracts/vX.Y.Z` (exact version, no range or suffix) ending in one LF";

// Returns null when the bytes are a valid pin, otherwise a reason.
export function pinFormatError(bytes) {
  const text = bytes.toString("utf8");
  if (text.length === 0) return `pin format: the file is empty; ${FORMAT_HINT}`;
  if (text.startsWith("\uFEFF")) return `pin format: the file starts with a byte order mark; ${FORMAT_HINT}`;
  if (text.includes("\r")) return `pin format: CRLF line endings; ${FORMAT_HINT}`;
  if (!text.endsWith("\n")) return `pin format: no newline at the end; ${FORMAT_HINT}`;
  if (text.slice(0, -1).includes("\n")) return `pin format: more than one line; ${FORMAT_HINT}`;
  if (!PIN.test(text)) return `pin format: ${JSON.stringify(text.slice(0, -1))} is not valid; ${FORMAT_HINT}`;
  return null;
}

function tagExists(tag, gitDir) {
  try {
    // The tag is validated by pinFormatError first, and passed as an argument (no shell).
    execFileSync("git", ["rev-parse", "-q", "--verify", `refs/tags/${tag}`], { cwd: gitDir, stdio: "ignore" });
    return true;
  } catch {
    return false;
  }
}

// Checks one pin file against the tags of the git repo at gitDir.
export function checkPin(pinPath, gitDir) {
  let bytes;
  try {
    bytes = fs.readFileSync(pinPath);
  } catch {
    return { ok: false, reason: `cannot read ${pinPath} (missing?)` };
  }
  const formatError = pinFormatError(bytes);
  if (formatError) return { ok: false, reason: formatError };
  const tag = bytes.toString("utf8").slice(0, -1);
  if (!tagExists(tag, gitDir)) return { ok: false, reason: `no such tag ${tag} in this repo` };
  return { ok: true, tag };
}

// Checks the pin of every domain repo listed in root/repos.json.
export function checkRepos(root) {
  const manifest = JSON.parse(fs.readFileSync(path.join(root, "repos.json"), "utf8"));
  return manifest.repos.map((repo) => {
    const folder = path.join(root, repo.folder);
    if (!fs.existsSync(folder)) {
      return { repo: repo.name, ok: false, reason: `${repo.folder}/ is not cloned (run make clone)` };
    }
    return { repo: repo.name, ...checkPin(path.join(folder, "contracts.version"), root) };
  });
}

const isMain = process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url);
if (isMain) {
  const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..", "..");
  let failed = false;
  for (const r of checkRepos(root)) {
    if (r.ok) {
      console.log(`OK   ${r.repo}: ${r.tag}`);
    } else {
      failed = true;
      console.error(`FAIL ${r.repo}: ${r.reason}`);
    }
  }
  process.exit(failed ? 1 : 0);
}
