// Checks the summary JSON files the scripts write (E13.4). Plain node, no packages.
// Usage: node check-summary.mjs <file.json>...
// Fails if a file lacks p50/p95/p99 of the latency, has no requests, or has a failed check.
import { readFileSync } from 'node:fs';

const files = process.argv.slice(2);
if (files.length === 0) {
  console.error('check-summary: no summary files given');
  process.exit(2);
}

let failures = 0;
const fail = (file, why) => {
  failures += 1;
  console.error(`FAIL ${file}: ${why}`);
};

for (const file of files) {
  const before = failures;
  let s;
  try {
    s = JSON.parse(readFileSync(file, 'utf8'));
  } catch (e) {
    fail(file, `not readable JSON (${e.message})`);
    continue;
  }
  for (const p of ['p50', 'p95', 'p99']) {
    const v = s.latencyMs?.[p];
    if (typeof v !== 'number' || !Number.isFinite(v)) fail(file, `latencyMs.${p} is missing`);
  }
  if (!(s.requests?.count > 0)) fail(file, 'no requests were made');
  for (const [name, c] of Object.entries(s.checks ?? {})) {
    if (c.fails !== 0) fail(file, `check "${name}" failed ${c.fails} time(s)`);
  }
  if (Object.keys(s.checks ?? {}).length === 0) fail(file, 'no checks were recorded');
  // a run where every order was refused, or every page was empty, still "passes" its checks: require the good outcome itself
  const good = { bars: 'bars_latency_ok', orders: 'orders_latency_fill' }[s.script];
  if (good && !(s.outcomes?.[good]?.count > 0)) fail(file, `no ${good} samples: nothing got the answer the run is meant to time`);
  if (failures === before) {
    console.log(`ok ${file}: ${s.requests.count} requests, p50 ${s.latencyMs.p50} ms, p95 ${s.latencyMs.p95} ms, p99 ${s.latencyMs.p99} ms`);
  }
}

process.exit(failures === 0 ? 0 : 1);
