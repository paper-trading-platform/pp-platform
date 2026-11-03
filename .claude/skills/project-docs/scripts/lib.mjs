// agent-kit 1.7: script lib
// Shared by kit.mjs and check-docs.mjs: which template a project doc follows, and what a doc
// made from that template must contain.

// "<!-- agent-kit 1.7: template feature -->" under a doc's title; "skill"/"script" in kit files.
export const MARKER = /<!-- agent-kit (\S+): (skill|template|script) ([\w-]+) -->/;

const DOC_TEMPLATES = ["product", "glossary", "context", "architecture", "conventions", "testing", "release", "design", "design-system", "critical", "CURRENT_STATE", "ROADMAP"];
const CHANGE_TEMPLATES = ["brief", "spec", "report", "bug", "incident", "plan"];
// A plan folder's report.md is the milestone report, not a change report.

// Which template a doc follows, from its path. Living docs describe now and are upgraded with the
// structure; records (changes/, decisions/) are history and keep the template they were written with.
export function templateFor(relPath) {
  const r = relPath.replace(/\\/g, "/");
  let m;
  if ((m = r.match(/^docs\/agent\/([^/]+)\.md$/)) && DOC_TEMPLATES.includes(m[1])) return { name: m[1], living: true };
  if (/^docs\/agent\/features\/[^/]+\.md$/.test(r)) return { name: "feature", living: true };
  if (/^docs\/agent\/integrations\/[^/]+\.md$/.test(r)) return { name: "integration", living: true };
  if (/^docs\/agent\/critical\/[^/]+\.md$/.test(r)) return { name: "critical-area", living: true };
  if (/^docs\/agent\/decisions\/[^/]+\.md$/.test(r)) return { name: "adr", living: false };
  if (/^docs\/agent\/changes\/[^/]*-plan-[^/]*\/report\.md$/.test(r)) return { name: "plan-report", living: false };
  if ((m = r.match(/^docs\/agent\/changes\/[^/]+\/([a-z]+)[^/]*\.md$/)) && CHANGE_TEMPLATES.includes(m[1])) return { name: m[1], living: false };
  return null;
}

// Sections a doc must have, by template and the version it was written with. Only the sections
// that carry the structure's promises; everything else is the project's choice.
const REQUIRED = {
  product: { "1.4": ["What it does", "How it fits"] },
  architecture: { "1.4": ["Overview", "Modules", "Data model", "Main flows"] },
  feature: { "1.4": ["How it works", "Invariants", "Where to look"] },
  report: { "1.5": ["Docs updated"] },
  "design-system": { "1.6": ["Source", "Tokens", "Components"] },
  design: { "1.6": ["Design system", "Mockups"] },
  "plan-report": { "1.6": ["How it fits together now", "Status"] },
};
export const versionAtLeast = (v, min) => {
  if (!/^\d+\.\d+$/.test(v)) return false;
  const [a, b] = [v, min].map((x) => x.split(".").map(Number));
  return a[0] > b[0] || (a[0] === b[0] && a[1] >= b[1]);
};
export function requiredSections(template, version) {
  const byVersion = REQUIRED[template];
  if (!byVersion) return [];
  return Object.entries(byVersion).filter(([min]) => versionAtLeast(version, min)).flatMap(([, s]) => s);
}
