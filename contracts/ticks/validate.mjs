import { createHash } from "node:crypto";
import { createReadStream, existsSync, promises as fs } from "node:fs";
import path from "node:path";
import readline from "node:readline";
import { createGunzip } from "node:zlib";

const HEADER = "symbol,ts_us,seq,price,qty,side";
const SYMBOL = /^[A-Z0-9]{2,20}$/;
const DECIMAL_8 = /^\d+\.\d{8}$/;
const POSITIVE_DECIMAL_8 = /^(?:0\.0{7}[1-9]|0\.(?:0{0,6}[1-9]\d{0,6})|[1-9]\d*\.\d{8})$/;
const POSITIVE_INTEGER = /^[1-9]\d*$/;
const INTEGER = /^\d+$/;
const SOURCES = new Set(["binance-aggtrades", "bars-bridge", "synthetic"]);

function error(errors, file, line, reason) {
  errors.count += 1;
  console.error(`${file}:${line}: ${reason}`);
}

function isObject(value) {
  return value !== null && typeof value === "object" && !Array.isArray(value);
}

function integerField(value) {
  return typeof value === "number" && Number.isSafeInteger(value);
}

function metadataValueEquals(value, actual) {
  return integerField(value) && BigInt(value) === actual;
}

function utcDayBounds(date) {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(date)) return null;
  const startMs = Date.parse(`${date}T00:00:00.000Z`);
  if (Number.isNaN(startMs) || new Date(startMs).toISOString().slice(0, 10) !== date) return null;
  return [BigInt(startMs) * 1000n, BigInt(startMs + 86_400_000) * 1000n];
}

async function tickFilesIn(directory) {
  const files = [];
  async function visit(current) {
    for (const entry of await fs.readdir(current, { withFileTypes: true })) {
      const fullPath = path.join(current, entry.name);
      if (entry.isDirectory()) await visit(fullPath);
      else if (entry.isFile() && entry.name.endsWith(".csv.gz")) files.push(fullPath);
    }
  }
  await visit(directory);
  return files;
}

function validateManifest(manifest, errors) {
  if (!isObject(manifest)) {
    error(errors, "manifest.json", 1, "manifest must be an object");
    return false;
  }

  const required = ["formatVersion", "datasetId", "createdAt", "source", "synthetic", "seed", "priceScale", "qtyScale", "symbols"];
  for (const key of required) {
    if (!(key in manifest)) error(errors, "manifest.json", 1, `missing required property "${key}"`);
  }
  if (manifest.formatVersion !== "1") error(errors, "manifest.json", 1, 'formatVersion must be "1"');
  if (typeof manifest.datasetId !== "string" || manifest.datasetId.length === 0) error(errors, "manifest.json", 1, "datasetId must be a non-empty string");
  if (typeof manifest.createdAt !== "string" || Number.isNaN(Date.parse(manifest.createdAt))) error(errors, "manifest.json", 1, "createdAt must be RFC 3339");
  if (!SOURCES.has(manifest.source)) error(errors, "manifest.json", 1, "source is invalid");
  if (typeof manifest.synthetic !== "boolean") error(errors, "manifest.json", 1, "synthetic must be boolean");
  if (manifest.seed !== null && !Number.isSafeInteger(manifest.seed)) error(errors, "manifest.json", 1, "seed must be an integer or null");
  if (manifest.priceScale !== 8 || manifest.qtyScale !== 8) error(errors, "manifest.json", 1, "priceScale and qtyScale must be 8");
  if (!Array.isArray(manifest.symbols)) error(errors, "manifest.json", 1, "symbols must be an array");
  return Array.isArray(manifest.symbols);
}

async function validateFile(root, entry, state, errors) {
  const { symbol, expectedSeq } = state;
  const relativePath = entry.path;
  const displayPath = relativePath ?? `${symbol}/unknown.csv.gz`;
  if (!isObject(entry)) {
    error(errors, displayPath, 1, "file entry must be an object");
    return expectedSeq;
  }
  if (typeof relativePath !== "string" || relativePath.includes("\\") || path.posix.isAbsolute(relativePath) || relativePath.split("/").includes("..")) {
    error(errors, "manifest.json", 1, "file path must be a relative forward-slash path");
    return expectedSeq;
  }
  const expectedPath = `${symbol}/${symbol}-${entry.date}.csv.gz`;
  if (relativePath !== expectedPath) error(errors, displayPath, 1, `path must be ${expectedPath}`);
  const day = utcDayBounds(entry.date);
  if (!day) error(errors, displayPath, 1, "date must be a valid UTC YYYY-MM-DD day");

  const fullPath = path.join(root, ...relativePath.split("/"));
  if (!existsSync(fullPath)) {
    error(errors, displayPath, 1, "file is missing");
    return expectedSeq;
  }

  const hash = createHash("sha256");
  await new Promise((resolve, reject) => {
    const input = createReadStream(fullPath);
    input.on("data", (chunk) => hash.update(chunk));
    input.on("error", reject);
    input.on("end", resolve);
  });
  if (typeof entry.sha256 !== "string" || hash.digest("hex") !== entry.sha256) error(errors, displayPath, 1, "sha256 does not match compressed bytes");

  let rows = 0;
  let firstSeq;
  let lastSeq;
  let firstTsUs;
  let lastTsUs;
  let previousTsUs;
  let sequence = expectedSeq;
  let lineNumber = 0;
  let hasCrLf = false;
  const input = createReadStream(fullPath);
  const gunzip = createGunzip();
  input.pipe(gunzip);
  gunzip.on("data", (chunk) => {
    if (chunk.includes(13)) hasCrLf = true;
  });
  const lines = readline.createInterface({ input: gunzip, crlfDelay: Infinity });

  try {
    for await (const line of lines) {
      lineNumber += 1;
      if (lineNumber === 1) {
        if (line !== HEADER) error(errors, displayPath, lineNumber, "header must be symbol,ts_us,seq,price,qty,side");
        continue;
      }
      const fields = line.split(",");
      if (fields.length !== 6) {
        error(errors, displayPath, lineNumber, "row must contain exactly 6 comma-separated fields");
        continue;
      }
      const [rowSymbol, tsText, seqText, price, qty, side] = fields;
      if (rowSymbol !== symbol) error(errors, displayPath, lineNumber, `symbol must be ${symbol}`);
      if (!INTEGER.test(tsText)) error(errors, displayPath, lineNumber, "ts_us must be a decimal integer");
      if (!POSITIVE_INTEGER.test(seqText)) error(errors, displayPath, lineNumber, "seq must be a positive integer");
      if (!DECIMAL_8.test(price) || !POSITIVE_DECIMAL_8.test(price)) error(errors, displayPath, lineNumber, "price must be greater than 0 with exactly 8 decimals");
      if (!DECIMAL_8.test(qty) || !POSITIVE_DECIMAL_8.test(qty)) error(errors, displayPath, lineNumber, "qty must be greater than 0 with exactly 8 decimals");
      if (!["buy", "sell", "unknown"].includes(side)) error(errors, displayPath, lineNumber, "side must be buy, sell or unknown");
      if (!INTEGER.test(tsText) || !POSITIVE_INTEGER.test(seqText)) continue;

      const tsUs = BigInt(tsText);
      const seq = BigInt(seqText);
      if (day && (tsUs < day[0] || tsUs >= day[1])) error(errors, displayPath, lineNumber, "ts_us is outside the file's UTC day");
      if (seq !== sequence) error(errors, displayPath, lineNumber, `seq gap: expected ${sequence}, got ${seq}`);
      if (previousTsUs !== undefined && tsUs < previousTsUs) error(errors, displayPath, lineNumber, "rows are not sorted by ts_us");
      previousTsUs = tsUs;
      sequence = seq + 1n;
      rows += 1;
      firstSeq ??= seq;
      firstTsUs ??= tsUs;
      lastSeq = seq;
      lastTsUs = tsUs;
    }
  } catch {
    error(errors, displayPath, lineNumber || 1, "invalid gzip content");
    return expectedSeq;
  }

  if (hasCrLf) error(errors, displayPath, 1, "CRLF line endings are not allowed");
  if (lineNumber === 0) error(errors, displayPath, 1, "file is empty");
  if (rows === 0) error(errors, displayPath, 1, "file must contain at least one row");
  for (const [property, actual] of [["rows", BigInt(rows)], ["firstSeq", firstSeq], ["lastSeq", lastSeq], ["firstTsUs", firstTsUs], ["lastTsUs", lastTsUs]]) {
    if (actual === undefined || !metadataValueEquals(entry[property], actual)) error(errors, displayPath, 1, `${property} does not match file contents`);
  }
  return sequence;
}

async function validate(root) {
  const errors = { count: 0 };
  const manifestPath = path.join(root, "manifest.json");
  let manifest;
  try {
    manifest = JSON.parse(await fs.readFile(manifestPath, "utf8"));
  } catch {
    error(errors, "manifest.json", 1, "manifest is missing or invalid JSON");
    return { errors, rows: 0 };
  }
  if (!validateManifest(manifest, errors)) return { errors, rows: 0 };

  const listedPaths = new Set();
  const symbols = new Set();
  let totalRows = 0;
  for (const symbolEntry of manifest.symbols) {
    if (!isObject(symbolEntry) || !SYMBOL.test(symbolEntry.symbol)) {
      error(errors, "manifest.json", 1, "symbol entry must have an upper-case symbol");
      continue;
    }
    if (symbols.has(symbolEntry.symbol)) error(errors, "manifest.json", 1, `duplicate symbol ${symbolEntry.symbol}`);
    symbols.add(symbolEntry.symbol);
    if (!Array.isArray(symbolEntry.files) || symbolEntry.files.length === 0) {
      error(errors, "manifest.json", 1, `symbol ${symbolEntry.symbol} must have files`);
      continue;
    }
    const files = [...symbolEntry.files].sort((a, b) => String(a.date).localeCompare(String(b.date)));
    let expectedSeq = 1n;
    for (const entry of files) {
      if (isObject(entry) && typeof entry.path === "string") listedPaths.add(entry.path);
      expectedSeq = await validateFile(root, entry, { symbol: symbolEntry.symbol, expectedSeq }, errors);
      if (isObject(entry) && integerField(entry.rows)) totalRows += Number(entry.rows);
    }
  }

  for (const fullPath of await tickFilesIn(root)) {
    const relativePath = path.relative(root, fullPath).split(path.sep).join("/");
    if (!listedPaths.has(relativePath)) error(errors, relativePath, 1, "tick file is not listed in manifest.json");
  }
  return { errors, rows: totalRows };
}

const dataset = process.argv[2];
if (!dataset || process.argv.length !== 3) {
  console.error("usage: node ticks/validate.mjs <dataset-dir>");
  process.exitCode = 1;
} else {
  const result = await validate(path.resolve(dataset));
  if (result.errors.count > 0) {
    process.exitCode = 1;
  } else {
    console.log(`OK ${result.rows} rows`);
  }
}
