import Ajv2020 from "ajv/dist/2020.js";
import { promises as fs } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

// Checks contracts/redis/keys.json (the Valkey keys shared between services, E0.18): the file against its schema, every valid example
// against the key's patterns and TTL, every invalid example for exactly the one reason it states, that the ticket pattern is the one
// the OpenAPI files state (read from the bundles `make openapi` builds), and that the README says what the data says.
const root = path.dirname(fileURLToPath(import.meta.url));
const read = async (file) => JSON.parse(await fs.readFile(path.join(root, file), "utf8"));

const ajv = new Ajv2020({ allErrors: true, strict: true });
const validateFile = ajv.compile(await read("keys.schema.json"));
const contract = await read("keys.json");
let failures = 0;
const fail = (message) => {
  console.error(message);
  failures += 1;
};

if (!validateFile(contract)) fail(`keys.json: ${ajv.errorsText(validateFile.errors)}`);
for (const key of contract.keys ?? []) {
  for (const field of ["keyPattern", "valuePattern"]) {
    try {
      new RegExp(key[field]);
    } catch {
      fail(`keys.json: ${key.name}.${field} is not a regular expression`);
    }
  }
}

const TICKET_FORM = /^tk_\[A-Za-z0-9\]\{(\d+)\}$/;

/** The reasons an example breaks the contract, each a short code; an empty list means the example is valid. */
function problems(definition, example) {
  const found = [];
  if (!new RegExp(definition.keyPattern).test(example.key)) {
    const prefix = definition.keyPattern.slice(1, definition.keyPattern.indexOf(":") + 1); // `stream-ticket:`
    const ticketRule = TICKET_FORM.exec(definition.keyPattern.slice(1 + prefix.length, -1));
    const ticket = String(example.key).startsWith(prefix) ? String(example.key).slice(prefix.length) : "";
    if (!String(example.key).startsWith(prefix)) found.push("key-name");
    else if (!ticket.startsWith("tk_")) found.push("ticket-prefix");
    else if (ticketRule && ticket.slice(3).length !== Number(ticketRule[1])) found.push("ticket-length");
    else if (/[^A-Za-z0-9]/.test(ticket.slice(3))) found.push("ticket-alphabet");
    else found.push("key-other");
  }
  if (!new RegExp(definition.valuePattern).test(example.value)) found.push(/^[0-9a-f-]{36}$/i.test(example.value) ? "value-case" : "value-format");
  if (example.ttlSeconds !== definition.ttlSeconds) found.push("ttl");
  return found;
}

const definitions = new Map((contract.keys ?? []).map((k) => [k.name, k]));
for (const outcome of ["valid", "invalid"]) {
  const directory = path.join(root, "examples", outcome);
  const files = (await fs.readdir(directory)).filter((f) => f.endsWith(".json")).sort();
  if (files.length === 0) fail(`examples/${outcome}: no examples`);
  for (const file of files) {
    const example = await read(`examples/${outcome}/${file}`);
    const definition = definitions.get(example.name);
    if (!definition) {
      fail(`examples/${outcome}/${file}: unknown key name ${example.name}`);
      continue;
    }
    const found = problems(definition, example);
    if (outcome === "valid" && found.length > 0) fail(`examples/${outcome}/${file}: expected valid: ${found.join(", ")}`);
    if (outcome === "invalid" && JSON.stringify(found) !== JSON.stringify([example.expect])) {
      fail(`examples/${outcome}/${file}: expected exactly [${example.expect}] but found [${found.join(", ")}]`);
    }
  }
}
// every reason the validator can name has an invalid example, so no check can be removed unnoticed
const covered = new Set();
for (const file of (await fs.readdir(path.join(root, "examples", "invalid"))).filter((f) => f.endsWith(".json"))) covered.add((await read(`examples/invalid/${file}`)).expect);
for (const code of ["key-name", "ticket-prefix", "ticket-length", "ticket-alphabet", "value-format", "value-case", "ttl"]) {
  if (!covered.has(code)) fail(`examples/invalid: nothing covers the reason ${code}`);
}

// The ticket in the key is the ticket of the API: the same pattern in auth.yaml (StreamTicket) and stream.yaml (the `ticket` parameter).
const ticket = definitions.get("stream-ticket");
if (ticket) {
  const tail = ticket.keyPattern.replace("^stream-ticket:", "^");
  try {
    const auth = await read("../openapi/.build/auth.json");
    const stream = await read("../openapi/.build/stream.json");
    const fromAuth = auth.components?.schemas?.StreamTicket?.properties?.ticket?.pattern;
    const fromStream = stream.paths?.["/stream"]?.get?.parameters?.find((p) => p.name === "ticket")?.schema?.pattern;
    for (const [where, pattern] of [["auth.yaml StreamTicket.ticket", fromAuth], ["stream.yaml /stream ticket parameter", fromStream]]) {
      if (pattern === undefined) fail(`${where}: no pattern found in the bundle`);
      else if (pattern !== tail) fail(`${where}: the pattern ${pattern} differs from the key contract's ${tail}`);
    }
  } catch (error) {
    if (error.code === "ENOENT") fail("openapi/.build is missing: run `make openapi` first (make test does)");
    else throw error;
  }
}

// The README says what the data says: the key prefix, the expiry and the one command the reader may use.
const readme = await fs.readFile(path.join(root, "README.md"), "utf8");
for (const key of contract.keys ?? []) {
  const prefix = key.keyPattern.slice(1, key.keyPattern.indexOf(":") + 1);
  for (const needle of [prefix, `${key.ttlSeconds} seconds`, key.readerCommand]) {
    if (!readme.includes(needle)) fail(`README.md does not mention "${needle}" for ${key.name}`);
  }
}

if (failures > 0) process.exitCode = 1;
else console.log("valkey key contract and examples validated");
