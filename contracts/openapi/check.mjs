// Structural checks on the OpenAPI contracts that the linter can't express (E0.5).
// Reads the bundles written by `make openapi` into openapi/.build/: <api>.json (dereferenced) and <api>.raw.json
// (refs kept, to check that errors reference the shared Problem). Node built-ins only.
//   node openapi/check.mjs
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const dir = path.join(path.dirname(fileURLToPath(import.meta.url)), ".build");
const PUBLIC = ["auth", "market-data", "ledger", "admin-replay", "admin-users", "admin-instruments", "stream"];
const INTERNAL = ["ledger-internal"];
const METHODS = ["get", "put", "post", "delete", "patch", "head", "options", "trace"];
const errors = [];

const load = (name) => {
  const f = path.join(dir, `${name}.json`);
  if (!fs.existsSync(f)) { errors.push(`${name}: bundle missing (${f}); run make openapi`); return null; }
  return JSON.parse(fs.readFileSync(f, "utf8"));
};

const ops = (doc) => Object.entries(doc.paths || {}).flatMap(([p, item]) =>
  METHODS.filter((m) => item[m]).map((m) => ({ path: p, method: m, op: item[m] })));

// Walk every schema-like object, reporting a path for each finding.
function walk(node, where, visit) {
  if (Array.isArray(node)) { node.forEach((n, i) => walk(n, `${where}[${i}]`, visit)); return; }
  if (node && typeof node === "object") {
    visit(node, where);
    for (const [k, v] of Object.entries(node)) if (k !== "example" && k !== "examples") walk(v, `${where}/${k}`, visit);
  }
}

// Operations that are public on purpose (security: []). Anything else must require a credential.
const PUBLIC_OPS = new Set(["register", "login", "getJwks", "searchInstruments", "getInstrument", "getBars", "getLatestPrices", "openStream"]);
// Property names that hold money, prices or quantities; each must be a fixed-scale decimal string.
const MONEY_FIELDS = new Set([
  "price", "limitPrice", "tickPrice", "latestPrice", "marketPrice", "averageCost", "tickSize", "dayChange",
  "open", "high", "low", "close", "volume", "quantity", "reservedQuantity", "availableQuantity",
  "notional", "cash", "reservedCash", "positionsValue", "equity", "marketValue", "unrealizedPnl", "realized", "total",
]);
const DECIMAL_PATTERNS = new Set([
  "^(0|[1-9][0-9]{0,10})\\.[0-9]{8}$", "^-?(0|[1-9][0-9]{0,10})\\.[0-9]{8}$", "^-?(0|[1-9][0-9]{0,12})\\.[0-9]{6}$",
]);
// A schema is decimal when it has a decimal pattern, every non-null oneOf/anyOf branch is decimal,
// or one allOf member is decimal (PositivePrice8 = Price8 and not zero).
function decimalOk(s) {
  if (!s || typeof s !== "object") return false;
  if (DECIMAL_PATTERNS.has(s.pattern)) return true;
  for (const k of ["oneOf", "anyOf"]) if (Array.isArray(s[k])) {
    const branches = s[k].filter((b) => b.type !== "null");
    return branches.length > 0 && branches.every(decimalOk);
  }
  return Array.isArray(s.allOf) && s.allOf.some(decimalOk);
}
const resolve = (doc, ref) => ref.replace(/^#\//, "").split("/").reduce((o, k) => o?.[k.replace(/~1/g, "/").replace(/~0/g, "~")], doc);

const docs = Object.fromEntries([...PUBLIC, ...INTERNAL].map((n) => [n, load(n)]).filter(([, d]) => d));
const raws = Object.fromEntries([...PUBLIC, ...INTERNAL].map((n) => [n, load(`${n}.raw`)]).filter(([, d]) => d));

for (const [name, doc] of Object.entries(docs)) {
  // 1. No JSON numbers for anything: money, price and quantity are decimal strings; counts are integers.
  walk(doc, name, (n, where) => {
    const t = n.type;
    if (t === "number" || (Array.isArray(t) && t.includes("number"))) errors.push(`${where}: type number (use a decimal string or integer)`);
  });

  // 2. Money, price and quantity fields use a fixed-scale decimal pattern (ADR-010), whatever their wrapper.
  walk(doc, name, (n, where) => {
    for (const [prop, schema] of Object.entries(n.properties || {})) {
      if (MONEY_FIELDS.has(prop) && !decimalOk(schema)) errors.push(`${where}/properties/${prop}: not a Price8, Qty8 or MoneyMicro decimal string`);
    }
  });

  for (const { path: p, method, op } of ops(doc)) {
    const id = `${name} ${method.toUpperCase()} ${p}`;
    // 3. Every 4xx and 5xx response is problem+json whose schema is a $ref to the shared Problem
    //    (checked on the non-dereferenced bundle, so a locally copied look-alike fails).
    const rawOp = raws[name]?.paths?.[p]?.[method];
    for (const code of Object.keys(op.responses || {})) {
      if (!/^[45]/.test(code)) continue;
      let resp = rawOp?.responses?.[code];
      if (resp?.$ref) resp = resolve(raws[name], resp.$ref);
      const ref = resp?.content?.["application/problem+json"]?.schema?.$ref;
      if (ref !== "#/components/schemas/Problem") errors.push(`${id} ${code}: schema is not a $ref to the shared Problem`);
    }
    // 4. Only the operations listed as public may opt out of security.
    const sec = "security" in op ? op.security : doc.security;
    // an empty alternative (`{}`) means "no credential", so an operation that offers one is public too
    const isPublic = !sec || sec.length === 0 || sec.some((req) => Object.keys(req).length === 0);
    if (isPublic && !PUBLIC_OPS.has(op.operationId)) errors.push(`${id}: public (no security) but not in the public allowlist`);
    if (!isPublic && PUBLIC_OPS.has(op.operationId)) errors.push(`${id}: expected public, but security is required`);
  }
}

// 4. POST /orders requires the Idempotency-Key header (E6.4).
const placeOrder = docs.ledger?.paths?.["/orders"]?.post;
const key = placeOrder?.parameters?.find((p) => p.in === "header" && p.name === "Idempotency-Key");
if (!key || key.required !== true) errors.push("ledger POST /orders: required Idempotency-Key header missing");

// 5. Internal paths never appear in a public API.
const internalPaths = INTERNAL.flatMap((n) => Object.keys(docs[n]?.paths || {}));
for (const n of PUBLIC) for (const p of Object.keys(docs[n]?.paths || {})) {
  if (p.startsWith("/internal") || internalPaths.includes(p)) errors.push(`${n}: exposes internal path ${p}`);
}

// 6. Permissions (ADR-016): every bearer scope is a catalogued Permission, never a role name; every
//    operation that needs a permission documents its 403; admin replay and order writes need theirs.
const catalogue = docs.auth?.components?.schemas?.User?.properties?.permissions?.items?.enum;
if (!Array.isArray(catalogue) || catalogue.length === 0) errors.push("auth: User.permissions must reference the Permission enum");
const ROLES = new Set(["trader", "admin"]);
const scopesOf = (doc, op) => ("security" in op ? op.security : doc.security || []).flatMap((req) => req.bearer || []);
for (const [name, doc] of Object.entries(docs)) {
  for (const { path: p, method, op } of ops(doc)) {
    const id = `${name} ${method.toUpperCase()} ${p}`;
    const scopes = scopesOf(doc, op);
    for (const s of scopes) {
      if (ROLES.has(s)) errors.push(`${id}: security lists the role name "${s}"; use a permission (ADR-016)`);
      else if (catalogue && !catalogue.includes(s)) errors.push(`${id}: permission "${s}" is not in the Permission enum`);
    }
    if (scopes.length > 0 && !op.responses?.["403"]) errors.push(`${id}: needs a permission but has no 403 response`);
  }
}
const needs = (name, opId, perm) => {
  const found = docs[name] && ops(docs[name]).find((o) => o.op.operationId === opId);
  if (!found) { errors.push(`${name}: operation ${opId} missing`); return; }
  if (!scopesOf(docs[name], found.op).includes(perm)) errors.push(`${name} ${opId}: must require ${perm}`);
};
// 7. Admin APIs (ADR-016, ADR-018): every operation requires exactly one permission, and it is the API's
//    own. `security: []`, a token without a permission, a second permission or another API's permission fails.
const ADMIN_APIS = { "admin-users": "users:manage", "admin-instruments": "instruments:manage", "admin-replay": "replay:control" };
//    The security is exactly one alternative, `{ bearer: [perm] }`: a second alternative (`{}`, another scheme)
//    would be another way in. Every `admin-*` API must be listed here, so a new one cannot skip this rule.
for (const name of Object.keys(docs)) if (name.startsWith("admin-") && !(name in ADMIN_APIS)) errors.push(`${name}: admin API without its permission in ADMIN_APIS (check.mjs)`);
for (const [name, perm] of Object.entries(ADMIN_APIS)) {
  if (!docs[name]) { errors.push(`${name}: admin API missing`); continue; }
  for (const { path: p, method, op } of ops(docs[name])) {
    const sec = "security" in op ? op.security : docs[name].security || [];
    const only = sec.length === 1 && Object.keys(sec[0]).length === 1 && Array.isArray(sec[0].bearer)
      && sec[0].bearer.length === 1 && sec[0].bearer[0] === perm;
    if (!only) {
      errors.push(`${name} ${method.toUpperCase()} ${p} (${op.operationId}): security must be exactly [{ bearer: [${perm}] }], found ${JSON.stringify(sec)}`);
    }
  }
}
// 8. What an admin sees about another user is identity only (E17.1 D2, ADR-016 point 5 as amended):
//    AdminUser has exactly these fields; a new one is a contract decision, not an accident.
const ADMIN_USER_FIELDS = ["bannedAt", "createdAt", "email", "id", "roles", "status"];
const adminUser = docs["admin-users"]?.components?.schemas?.AdminUser;
const adminUserFields = Object.keys(adminUser?.properties || {}).sort();
if (adminUser?.additionalProperties !== false || adminUserFields.join() !== ADMIN_USER_FIELDS.join()) {
  errors.push(`admin-users AdminUser: must be closed with exactly [${ADMIN_USER_FIELDS.join(", ")}], found [${adminUserFields.join(", ")}]`);
}
needs("ledger", "placeOrder", "orders:write");
needs("ledger", "cancelOrder", "orders:write");

if (errors.length) { for (const e of errors) console.error(`openapi check: ${e}`); process.exit(1); }
console.log(`openapi check: ${Object.keys(docs).length} APIs, all structural checks passed`);
