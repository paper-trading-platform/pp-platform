// Tests for check-pins.mjs (E0.10). Run with: node --test release/*.test.mjs
import { test } from "node:test";
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { pinFormatError, checkPin, checkRepos } from "./check-pins.mjs";

const bytes = (s) => Buffer.from(s, "utf8");

// ---- format ---------------------------------------------------------------

test("a one-line exact tag with one LF is valid", () => {
  assert.equal(pinFormatError(bytes("contracts/v0.1.0\n")), null);
  assert.equal(pinFormatError(bytes("contracts/v12.0.345\n")), null);
});

const invalid = {
  "no contracts/ prefix": "v0.1.0\n",
  "two version parts": "contracts/v0.1\n",
  "four version parts": "contracts/v0.1.0.1\n",
  "a branch name": "main\n",
  "a range": "contracts/v0.1.x\n",
  "a pre-release suffix": "contracts/v0.1.0-rc1\n",
  "empty file": "",
  "only a newline": "\n",
  "two lines": "contracts/v0.1.0\ncontracts/v0.2.0\n",
  "CRLF": "contracts/v0.1.0\r\n",
  "trailing space": "contracts/v0.1.0 \n",
  "leading space": " contracts/v0.1.0\n",
  "no trailing newline": "contracts/v0.1.0",
  "two trailing newlines": "contracts/v0.1.0\n\n",
  "a byte order mark": "\uFEFFcontracts/v0.1.0\n",
  "a checksum token (not accepted)": "contracts/v0.1.0 sha256:" + "a".repeat(64) + "\n",
};
for (const [name, content] of Object.entries(invalid)) {
  test(`format: rejects ${name}`, () => {
    const reason = pinFormatError(bytes(content));
    assert.equal(typeof reason, "string");
    assert.ok(reason.length > 0, "a reason is given");
  });
}

// ---- existence in a throwaway git repo ------------------------------------

function git(cwd, ...args) {
  return execFileSync(
    "git",
    ["-c", "user.name=t", "-c", "user.email=t@example.com", "-c", "commit.gpgsign=false", ...args],
    { cwd, encoding: "utf8" },
  );
}

function makeUmbrella() {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "e010-"));
  git(root, "init", "-q", "-b", "main");
  git(root, "commit", "-q", "--allow-empty", "-m", "base");
  git(root, "tag", "contracts/v1.0.0");
  git(root, "branch", "contracts/v2.0.0"); // a branch, not a tag
  return root;
}

function writePin(root, folder, content) {
  fs.mkdirSync(path.join(root, folder), { recursive: true });
  fs.writeFileSync(path.join(root, folder, "contracts.version"), content);
}

test("existence: a pin naming an existing tag passes", () => {
  const root = makeUmbrella();
  writePin(root, "svc", "contracts/v1.0.0\n");
  assert.deepEqual(checkPin(path.join(root, "svc", "contracts.version"), root), { ok: true, tag: "contracts/v1.0.0" });
});

test("existence: a missing tag fails with a reason", () => {
  const root = makeUmbrella();
  writePin(root, "svc", "contracts/v9.9.9\n");
  const r = checkPin(path.join(root, "svc", "contracts.version"), root);
  assert.equal(r.ok, false);
  assert.match(r.reason, /no such tag/);
});

test("existence: a branch with a tag-like name does not count", () => {
  const root = makeUmbrella();
  writePin(root, "svc", "contracts/v2.0.0\n");
  const r = checkPin(path.join(root, "svc", "contracts.version"), root);
  assert.equal(r.ok, false);
  assert.match(r.reason, /no such tag/);
});

test("existence: a missing file fails with a reason", () => {
  const root = makeUmbrella();
  const r = checkPin(path.join(root, "nowhere", "contracts.version"), root);
  assert.equal(r.ok, false);
  assert.match(r.reason, /missing|cannot read/);
});

test("a malformed pin fails before git is asked", () => {
  const root = makeUmbrella();
  writePin(root, "svc", "main\n");
  const r = checkPin(path.join(root, "svc", "contracts.version"), root);
  assert.equal(r.ok, false);
  assert.match(r.reason, /format/);
});

// ---- all repos from repos.json --------------------------------------------

test("checkRepos reports every repo and does not crash on a missing one", () => {
  const root = makeUmbrella();
  fs.writeFileSync(
    path.join(root, "repos.json"),
    JSON.stringify({ repos: [{ name: "pp-a", folder: "a" }, { name: "pp-b", folder: "b" }, { name: "pp-c", folder: "c" }] }),
  );
  writePin(root, "a", "contracts/v1.0.0\n");
  writePin(root, "b", "contracts/v9.9.9\n");
  // folder c is not cloned
  const results = checkRepos(root);
  assert.deepEqual(results.map((r) => [r.repo, r.ok]), [["pp-a", true], ["pp-b", false], ["pp-c", false]]);
  assert.match(results[2].reason, /not cloned|missing|cannot read/);
});
