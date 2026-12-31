// Shared helpers of the two load scripts (E13.4). k6 modules only; no npm packages.
// Money and quantities never pass through a JS number here: they stay strings.

// Percentile and summary stats every latency metric reports (D6, the summary JSON).
export const TREND_STATS = ['avg', 'min', 'med', 'max', 'p(50)', 'p(90)', 'p(95)', 'p(99)', 'count'];

const SWITCH = 'I_UNDERSTAND_THIS_LOADS_A_STACK';

// The safety guard (WP item 6). A script that is not pointed at a loopback address, localhost
// or a single-label compose service name refuses to start, unless the switch is set to 1.
export function guardBaseUrl(raw) {
  const m = /^(https?):\/\/([^/:?#]+|\[[^\]]+\])(:[0-9]{1,5})?\/?$/.exec(raw || '');
  if (!m) {
    throw new Error('BASE_URL must be an origin such as http://localhost:8088 (no path, query or fragment)');
  }
  const host = m[2].replace(/^\[|\]$/g, '').toLowerCase();
  const local = host === 'localhost' || host === '::1' || /^127\.[0-9]+\.[0-9]+\.[0-9]+$/.test(host);
  const composeService = /^[a-z][a-z0-9-]*$/.test(host); // a name, never digits or hex (which resolve as addresses)
  if (local || composeService) return raw.replace(/\/$/, '');
  if (__ENV[SWITCH] === '1') return raw.replace(/\/$/, '');
  throw new Error(
    `refusing to load host "${host}": BASE_URL must be localhost, a loopback address or a compose ` +
      `service name. Set ${SWITCH}=1 only for a dev or throwaway stack you own.`,
  );
}

export function envStr(name, fallback) {
  const v = __ENV[name];
  return v === undefined || v === '' ? fallback : String(v);
}

export function envInt(name, fallback, min, max) {
  const raw = envStr(name, String(fallback));
  if (!/^[0-9]+$/.test(raw)) throw new Error(`${name} must be a whole number, got a value that is not one`);
  const n = Number(raw);
  if (n < min || n > max) throw new Error(`${name} must be between ${min} and ${max}`);
  return n;
}

// Seconds of a k6 duration written as 30s or 5m (the only forms the scripts accept).
export function durationSeconds(raw) {
  const m = /^([0-9]+)(s|m)$/.exec(raw);
  if (!m) throw new Error(`DURATION must look like 60s or 5m, got a value that does not`);
  return m[2] === 'm' ? Number(m[1]) * 60 : Number(m[1]);
}

export function uuidv4() {
  const hex = '0123456789abcdef';
  let out = '';
  for (let i = 0; i < 36; i += 1) {
    if (i === 8 || i === 13 || i === 18 || i === 23) out += '-';
    else if (i === 14) out += '4';
    else if (i === 19) out += hex[8 + Math.floor(Math.random() * 4)];
    else out += hex[Math.floor(Math.random() * 16)];
  }
  return out;
}

const ALNUM = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
export function randomAlnum(n) {
  let out = '';
  for (let i = 0; i < n; i += 1) out += ALNUM[Math.floor(Math.random() * ALNUM.length)];
  return out;
}

// RFC 3339 UTC without milliseconds, as the contracts' Timestamp.
export function isoSeconds(d) {
  return d.toISOString().replace(/\.[0-9]{3}Z$/, 'Z');
}

export function hasItems(res) {
  try {
    return Array.isArray(res.json('items'));
  } catch (e) {
    return false;
  }
}

export function problemType(res) {
  try {
    const t = res.json('type');
    return typeof t === 'string' ? t : '';
  } catch (e) {
    return '';
  }
}

function pick(values, key) {
  return values && values[key] !== undefined ? values[key] : null;
}

function latency(metrics, name) {
  const v = metrics[name] && metrics[name].values;
  return {
    count: pick(v, 'count'),
    p50: pick(v, 'p(50)'),
    p95: pick(v, 'p(95)'),
    p99: pick(v, 'p(99)'),
    max: pick(v, 'max'),
    avg: pick(v, 'avg'),
  };
}

// Builds the summary object written to results/ (D6). meta: { script, baseUrl, config,
// outcomes: [trend metric names], counters: [counter metric names], notMeasured: [strings] }.
export function buildSummary(data, meta) {
  const metrics = data.metrics || {};
  const reqs = metrics.http_reqs ? metrics.http_reqs.values : {};
  const failed = metrics.http_req_failed ? metrics.http_req_failed.values : {};
  const dropped = metrics.dropped_iterations ? metrics.dropped_iterations.values : {};

  const outcomes = {};
  for (const name of meta.outcomes) outcomes[name] = latency(metrics, name);
  const counters = {};
  for (const name of meta.counters) counters[name] = pick(metrics[name] && metrics[name].values, 'count') || 0;

  const checks = {};
  const rootChecks = (data.root_group && data.root_group.checks) || [];
  for (const c of rootChecks) checks[c.name] = { passes: c.passes, fails: c.fails };

  const thresholds = {};
  for (const [metric, body] of Object.entries(metrics)) {
    for (const [expr, t] of Object.entries(body.thresholds || {})) {
      thresholds[`${metric} ${expr}`] = t.ok === true ? 'ok' : 'missed';
    }
  }

  const durationS = data.state && data.state.testRunDurationMs ? data.state.testRunDurationMs / 1000 : null;
  return {
    tool: 'load-rest',
    script: meta.script,
    generatedAt: new Date().toISOString(),
    baseUrl: meta.baseUrl,
    config: meta.config,
    requests: {
      count: pick(reqs, 'count'),
      ratePerSecond: pick(reqs, 'rate'),
      testSeconds: durationS,
    },
    droppedIterations: pick(dropped, 'count') || 0,
    errorRate: { rate: pick(failed, 'rate'), failed: pick(failed, 'passes') },
    // the scenario's own requests only: register and login in setup() are slow (password hashing) and are not the load
    latencyMs: latency(metrics, `http_req_duration{name:${meta.script}}`),
    latencyAllRequestsMs: latency(metrics, 'http_req_duration'),
    outcomes,
    counters,
    checks,
    thresholds,
    notMeasured: meta.notMeasured,
  };
}

// The handleSummary result: the JSON file under RESULTS_DIR and a short text for stdout.
export function summaryOutput(data, meta) {
  const summary = buildSummary(data, meta);
  const dir = envStr('RESULTS_DIR', 'results').replace(/\/$/, '');
  const stamp = summary.generatedAt.replace(/[:.]/g, '-');
  const path = `${dir}/${meta.script}-${stamp}.json`;
  const l = summary.latencyMs;
  const text =
    `${meta.script}: ${summary.requests.count} requests at ${summary.requests.ratePerSecond} /s, ` +
    `error rate ${summary.errorRate.rate}, dropped ${summary.droppedIterations}, ` +
    `p50 ${l.p50} ms, p95 ${l.p95} ms, p99 ${l.p99} ms, max ${l.max} ms\n` +
    `summary: ${path}\n`;
  return { [path]: JSON.stringify(summary, null, 2) + '\n', stdout: text };
}
