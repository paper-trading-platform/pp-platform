#!/usr/bin/env node
// agent-kit 1.7: script check-docs
// Mechanical checks for a project's agent docs (AGENTS.md, CLAUDE.md, docs/agent/**).
// It catches what reviewing by eye misses: machine-specific paths, broken links, files that
// don't exist, personal emails, missing tests named in the risk map, an outdated kit stamp,
// docs missing the sections their template requires, features the overview docs never mention.
// It does not judge whether a sentence is true; /docs-check does that.
//
//   node <kit>/project-docs/scripts/check-docs.mjs [repo-root]
//
// Exit code 1 when there are errors (fix them), 0 with only warnings (read them).
// Silence a deliberate exception by putting <!-- check-docs: ok --> on that line.

import { checkDocs } from "./check-docs-core.mjs";

const { root, docs, errors, warnings } = checkDocs(process.argv[2] || ".");
if (docs === 0) {
  console.log(`No AGENTS.md or docs/agent/ found under ${root}.`);
  process.exit(0);
}
// ---- report
const show = (title, list) => {
  if (!list.length) return;
  console.log(`\n${title} (${list.length})`);
  for (const x of list) console.log(`  ${x}`);
};
console.log(`check-docs: ${docs} docs in ${root}`);
show("Errors", errors);
show("Warnings", warnings);
if (!errors.length && !warnings.length) console.log("No problems found.");
process.exit(errors.length ? 1 : 0);
