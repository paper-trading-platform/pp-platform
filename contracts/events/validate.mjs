import Ajv2020 from "ajv/dist/2020.js";
import addFormats from "ajv-formats";
import { promises as fs } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const root = path.dirname(fileURLToPath(import.meta.url));
const schemasDir = path.join(root, "schemas");
const examplesDir = path.join(root, "examples");
const schemaByExample = {
  common: "common.schema.json",
  "tick.v1": "tick.v1.schema.json",
  "order-events.v1": "order-events.v1.schema.json",
  "anomaly-flagged.v1": "anomaly-flagged.v1.schema.json",
  "market-clock.v1": "market-clock.v1.schema.json",
  "instrument-status.v1": "instrument-status.v1.schema.json",
  "dlq-envelope": "dlq-envelope.schema.json"
};

const files = async (directory) => (await fs.readdir(directory, { withFileTypes: true }))
  .filter((entry) => entry.isFile() && entry.name.endsWith(".json"))
  .map((entry) => path.join(directory, entry.name))
  .sort();

const ajv = new Ajv2020({ allErrors: true, strict: true });
addFormats(ajv);
for (const file of await files(schemasDir)) {
  const schema = JSON.parse(await fs.readFile(file, "utf8"));
  ajv.addSchema(schema);
}

let failures = 0;
for (const [exampleName, schemaName] of Object.entries(schemaByExample)) {
  const validate = ajv.getSchema(`https://pp-trade.local/contracts/events/schemas/${schemaName}`);
  if (!validate) throw new Error(`schema did not compile: ${schemaName}`);
  for (const outcome of ["valid", "invalid"]) {
    const directory = path.join(examplesDir, exampleName, outcome);
    const exampleFiles = await files(directory);
    if (exampleFiles.length < (outcome === "valid" ? 2 : 3)) {
      console.error(`${path.relative(root, directory)}: not enough ${outcome} examples`);
      failures += 1;
    }
    for (const file of exampleFiles) {
      const example = JSON.parse(await fs.readFile(file, "utf8"));
      const isValid = validate(example);
      const relative = path.relative(root, file).split(path.sep).join("/");
      if (outcome === "valid" && !isValid) {
        console.error(`${relative}: expected valid: ${ajv.errorsText(validate.errors)}`);
        failures += 1;
      }
      if (outcome === "invalid" && isValid) {
        console.error(`${relative}: expected invalid but passed`);
        failures += 1;
      }
    }
  }
}

if (failures > 0) process.exitCode = 1;
else console.log("all event schemas and examples validated");
