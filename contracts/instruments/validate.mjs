// Validates an instruments.json seed file: JSON Schema, then the rules JSON Schema cannot say
// (sorted, unique symbols, tickSize > 0). With --manifest <manifest.json>, also checks that every
// symbol of that tick dataset has an entry. Exit 1 with one "<file>: <reason>" line per problem.
import Ajv2020 from "ajv/dist/2020.js";
import addFormats from "ajv-formats";
import { promises as fs } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const root = path.dirname(fileURLToPath(import.meta.url));
const args = process.argv.slice(2);
const manifestAt = args.indexOf("--manifest");
const manifestPath = manifestAt >= 0 ? args.splice(manifestAt, 2)[1] : null;
const [file] = args;
if (!file || (manifestAt >= 0 && !manifestPath)) {
  console.error("usage: node instruments/validate.mjs <instruments.json> [--manifest <manifest.json>]");
  process.exit(2);
}

const readJson = async (p) => JSON.parse(await fs.readFile(p, "utf8"));
const ajv = new Ajv2020({ allErrors: true, strict: true });
addFormats(ajv);
ajv.addSchema(await readJson(path.join(root, "..", "events", "schemas", "common.schema.json")));
const validate = ajv.compile(await readJson(path.join(root, "instruments.schema.json")));

const problems = [];
let doc;
try {
  doc = await readJson(file);
} catch (error) {
  console.error(`${file}: not readable JSON: ${error.message}`);
  process.exit(1);
}

if (!validate(doc)) {
  problems.push(`schema: ${ajv.errorsText(validate.errors)}`);
} else {
  const symbols = doc.instruments.map((item) => item.symbol);
  symbols.forEach((symbol, i) => {
    if (i > 0 && symbols[i - 1] === symbol) problems.push(`duplicate symbol ${symbol}`);
    else if (i > 0 && symbols[i - 1] > symbol) problems.push(`instruments not sorted by symbol at ${symbol}`);
  });
  for (const item of doc.instruments) {
    if (!/[1-9]/.test(item.tickSize)) problems.push(`tickSize must be > 0 for ${item.symbol}`);
  }
  if (manifestPath) {
    let manifest;
    try {
      manifest = await readJson(manifestPath);
    } catch (error) {
      console.error(`${file}: manifest not readable: ${error.message}`);
      process.exit(1);
    }
    if (!Array.isArray(manifest.symbols)) {
      console.error(`${file}: manifest has no symbols array`);
      process.exit(1);
    }
    const have = new Set(symbols);
    for (const { symbol } of manifest.symbols) {
      if (!have.has(symbol)) problems.push(`no instrument entry for manifest symbol ${symbol}`);
    }
  }
}

if (problems.length > 0) {
  for (const problem of problems) console.error(`${file}: ${problem}`);
  process.exit(1);
}
console.log(`${file}: ok (${doc.instruments.length} instruments)`);
