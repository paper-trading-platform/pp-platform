import { createHash } from "node:crypto";
import { existsSync, promises as fs } from "node:fs";
import path from "node:path";
import { gunzipSync, gzipSync } from "node:zlib";

const root = path.resolve("ticks/samples");
const header = "symbol,ts_us,seq,price,qty,side";
const symbols = ["BTCUSDT", "ETHUSDT"];
const dates = ["2026-01-02", "2026-01-03"];
const startUs = {
  "2026-01-02": 1_767_312_000_000_000n,
  "2026-01-03": 1_767_398_400_000_000n,
};

function relativePath(symbol, date) {
  return `${symbol}/${symbol}-${date}.csv.gz`;
}

function rowsFor(symbol, date, firstSeq) {
  const priceBase = symbol === "BTCUSDT" ? 9_500_000_000_000n : 320_000_000_000n;
  return Array.from({ length: 20 }, (_, index) => {
    const price = (priceBase + BigInt(index) * 1_000_000n).toString().replace(/(\d{8})$/, ".$1");
    const qty = (100_000_000n + BigInt(index) * 100_000n).toString().replace(/(\d{8})$/, ".$1");
    const side = index % 3 === 0 ? "unknown" : index % 2 === 0 ? "sell" : "buy";
    return `${symbol},${startUs[date] + BigInt(index * 1_000_000)},${firstSeq + index},${price},${qty},${side}`;
  });
}

async function writeGzip(directory, relative, text) {
  const file = path.join(directory, ...relative.split("/"));
  await fs.mkdir(path.dirname(file), { recursive: true });
  await fs.writeFile(file, gzipSync(Buffer.from(text, "utf8")));
}

async function manifestFor(directory) {
  const manifestSymbols = [];
  for (const symbol of symbols) {
    const files = [];
    for (const [dateIndex, date] of dates.entries()) {
      const relative = relativePath(symbol, date);
      const file = path.join(directory, ...relative.split("/"));
      if (!existsSync(file)) {
        files.push({
          path: relative, date, rows: 20, firstSeq: dateIndex * 20 + 1, lastSeq: dateIndex * 20 + 20,
          firstTsUs: Number(startUs[date]), lastTsUs: Number(startUs[date] + 19_000_000n), sha256: "0".repeat(64),
        });
        continue;
      }
      const bytes = await fs.readFile(file);
      const rows = gunzipSync(bytes).toString("utf8").trimEnd().split("\n").slice(1).map((line) => line.split(","));
      files.push({
        path: relative,
        date,
        rows: rows.length,
        firstSeq: Number(rows[0][2]),
        lastSeq: Number(rows.at(-1)[2]),
        firstTsUs: Number(rows[0][1]),
        lastTsUs: Number(rows.at(-1)[1]),
        sha256: createHash("sha256").update(bytes).digest("hex"),
      });
    }
    manifestSymbols.push({ symbol, files });
  }
  return {
    formatVersion: "1",
    datasetId: path.basename(directory),
    createdAt: "2026-01-04T00:00:00Z",
    source: "synthetic",
    synthetic: true,
    seed: 20260104,
    priceScale: 8,
    qtyScale: 8,
    symbols: manifestSymbols,
  };
}

async function writeManifest(directory, change) {
  const manifest = await manifestFor(directory);
  change?.(manifest);
  await fs.writeFile(path.join(directory, "manifest.json"), `${JSON.stringify(manifest, null, 2)}\n`);
}

async function replaceLines(directory, relative, change) {
  const file = path.join(directory, ...relative.split("/"));
  const lines = gunzipSync(await fs.readFile(file)).toString("utf8").trimEnd().split("\n");
  change(lines);
  await fs.writeFile(file, gzipSync(Buffer.from(`${lines.join("\n")}\n`, "utf8")));
}

async function copyValid(caseName) {
  const directory = path.join(root, "invalid", caseName);
  await fs.cp(path.join(root, "valid"), directory, { recursive: true });
  return directory;
}

function updateRow(lines, lineNumber, column, value) {
  const fields = lines[lineNumber].split(",");
  fields[column] = value;
  lines[lineNumber] = fields.join(",");
}

await fs.rm(root, { recursive: true, force: true });
const valid = path.join(root, "valid");
for (const symbol of symbols) {
  for (const [dateIndex, date] of dates.entries()) {
    await writeGzip(valid, relativePath(symbol, date), `${header}\n${rowsFor(symbol, date, dateIndex * 20 + 1).join("\n")}\n`);
  }
}
await writeManifest(valid);

// Valid edge values: every positive 8-decimal price and quantity must pass, whatever the first fractional digit (E0.17).
const smallDirectory = path.join(root, "valid-small-decimals");
const smallValues = [
  ["0.00000001", "0.00000001"], ["0.10000000", "0.50000000"], ["0.50000000", "0.10000000"],
  ["0.99999999", "0.12345678"], ["1.00000000", "1.00000000"], ["10.50000000", "0.01000000"],
];
const smallRows = smallValues.map(([price, qty], index) => `BTCUSDT,${startUs[dates[0]] + BigInt(index * 1_000_000)},${index + 1},${price},${qty},${index % 2 === 0 ? "buy" : "sell"}`);
await writeGzip(smallDirectory, relativePath("BTCUSDT", dates[0]), [header, ...smallRows, ""].join("\n"));
const smallBytes = await fs.readFile(path.join(smallDirectory, ...relativePath("BTCUSDT", dates[0]).split("/")));
await fs.writeFile(path.join(smallDirectory, "manifest.json"), `${JSON.stringify({
  formatVersion: "1", datasetId: "valid-small-decimals", createdAt: "2026-01-04T00:00:00Z", source: "synthetic", synthetic: true, seed: 20260104,
  priceScale: 8, qtyScale: 8,
  symbols: [{ symbol: "BTCUSDT", files: [{
    path: relativePath("BTCUSDT", dates[0]), date: dates[0], rows: smallRows.length, firstSeq: 1, lastSeq: smallRows.length,
    firstTsUs: Number(startUs[dates[0]]), lastTsUs: Number(startUs[dates[0]] + BigInt((smallRows.length - 1) * 1_000_000)),
    sha256: createHash("sha256").update(smallBytes).digest("hex"),
  }] }],
}, null, 2)}${"\n"}`);

let dataset = await copyValid("wrong-header");
await replaceLines(dataset, relativePath("BTCUSDT", dates[0]), (lines) => { lines[0] = "symbol,ts_us,seq,price,qty"; });
await writeManifest(dataset);

dataset = await copyValid("unsorted-rows");
await replaceLines(dataset, relativePath("BTCUSDT", dates[0]), (lines) => updateRow(lines, 3, 1, (startUs[dates[0]] - 1n).toString()));
await writeManifest(dataset);

dataset = await copyValid("seq-gap");
await replaceLines(dataset, relativePath("BTCUSDT", dates[0]), (lines) => updateRow(lines, 3, 2, "4"));
await writeManifest(dataset);

dataset = await copyValid("seq-not-restart");
await replaceLines(dataset, relativePath("BTCUSDT", dates[0]), (lines) => updateRow(lines, 1, 2, "2"));
await writeManifest(dataset);

dataset = await copyValid("price-9-decimals");
await replaceLines(dataset, relativePath("BTCUSDT", dates[0]), (lines) => updateRow(lines, 1, 3, "95000.000000001"));
await writeManifest(dataset);

dataset = await copyValid("price-zero");
await replaceLines(dataset, relativePath("BTCUSDT", dates[0]), (lines) => updateRow(lines, 1, 3, "0.00000000"));
await writeManifest(dataset);

dataset = await copyValid("symbol-mismatch");
await replaceLines(dataset, relativePath("BTCUSDT", dates[0]), (lines) => updateRow(lines, 1, 0, "ETHUSDT"));
await writeManifest(dataset);

dataset = await copyValid("row-outside-day");
await replaceLines(dataset, relativePath("BTCUSDT", dates[0]), (lines) => updateRow(lines, 1, 1, startUs[dates[1]].toString()));
await writeManifest(dataset);

dataset = await copyValid("wrong-sha256");
await writeManifest(dataset, (manifest) => { manifest.symbols[0].files[0].sha256 = "0".repeat(64); });

dataset = await copyValid("manifest-row-count");
await writeManifest(dataset, (manifest) => { manifest.symbols[0].files[0].rows += 1; });

dataset = await copyValid("missing-file");
await fs.rm(path.join(dataset, ...relativePath("BTCUSDT", dates[0]).split("/")));
await writeManifest(dataset);

dataset = await copyValid("price-negative");
await replaceLines(dataset, relativePath("BTCUSDT", dates[0]), (lines) => updateRow(lines, 1, 3, "-1.00000000"));
await writeManifest(dataset);
