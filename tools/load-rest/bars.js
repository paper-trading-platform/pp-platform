// Load script: GET /api/market/instruments/{symbol}/bars (E13.4, WP item 1).
// Constant arrival rate (open model, D2): a slow server shows as latency and dropped
// iterations, not as a lower request rate. Public endpoint, no users, no token.
import http from 'k6/http';
import { check } from 'k6';
import exec from 'k6/execution';
import { Trend } from 'k6/metrics';
import {
  guardBaseUrl, envStr, envInt, durationSeconds, hasItems, summaryOutput, TREND_STATS,
} from './lib/common.js';

const BASE = guardBaseUrl(envStr('BASE_URL', 'http://localhost:8088'));
const RATE = envInt('RATE', 50, 1, 5000);
const DURATION = envStr('DURATION', '60s');
durationSeconds(DURATION); // refuses a malformed duration at start
const PREALLOCATED_VUS = envInt('PREALLOCATED_VUS', 50, 1, 10000);
const MAX_VUS = envInt('MAX_VUS', 200, 1, 10000);
const SYMBOLS = envStr('SYMBOLS', 'BTCUSDT,ETHUSDT').split(',').map((s) => s.trim()).filter((s) => s !== '');
for (const s of SYMBOLS) {
  if (!/^[A-Z0-9]{2,20}$/.test(s)) throw new Error(`SYMBOLS has a value that is not a symbol: ${s}`);
}
if (SYMBOLS.length === 0) throw new Error('SYMBOLS must name at least one symbol');
const INTERVALS = ['1m', '5m', '1d'];
// Bars keep their historical times (the replay clock, ADR-017), so a wall-clock window would ask for days with no data and
// time an empty query. Without `from` and `to` the API answers the newest LIMIT bars before the replay clock: what a chart
// asks first. An empty page is counted apart and never as a good answer.
const LIMIT = envInt('LIMIT', 200, 1, 1000);

export const options = {
  scenarios: {
    bars: {
      executor: 'constant-arrival-rate',
      rate: RATE,
      timeUnit: '1s',
      duration: DURATION,
      preAllocatedVUs: PREALLOCATED_VUS,
      maxVUs: MAX_VUS,
    },
  },
  summaryTrendStats: TREND_STATS,
  thresholds: {
    'http_req_failed{name:bars}': ['rate<0.01'],
    'http_req_duration{name:bars}': ['p(95)<200'], // D4: a placeholder until E13.5 sets it from the design
    'checks{scenario:bars}': ['rate>0.99'], // a run where the answers are wrong fails, not only one where they are slow
  },
};

const okLatency = new Trend('bars_latency_ok', true);
const emptyLatency = new Trend('bars_latency_empty', true);
const otherLatency = new Trend('bars_latency_other', true);

export default function () {
  const i = exec.scenario.iterationInTest;
  const symbol = SYMBOLS[i % SYMBOLS.length];
  const interval = INTERVALS[Math.floor(i / SYMBOLS.length) % INTERVALS.length];
  const query = `interval=${interval}&limit=${LIMIT}`;
  const res = http.get(`${BASE}/api/market/instruments/${symbol}/bars?${query}`, { tags: { name: 'bars' } });
  const ok = check(res, {
    'bars: status 200': (r) => r.status === 200,
    'bars: body has an items array': (r) => hasItems(r),
    'bars: the page is not empty': (r) => itemCount(r) > 0,
  });
  if (ok) okLatency.add(res.timings.duration);
  else if (res.status === 200 && itemCount(res) === 0) emptyLatency.add(res.timings.duration);
  else otherLatency.add(res.timings.duration);
}

function itemCount(r) {
  try {
    const items = r.json('items');
    return Array.isArray(items) ? items.length : 0;
  } catch (_) {
    return 0;
  }
}

export function handleSummary(data) {
  return summaryOutput(data, {
    script: 'bars',
    baseUrl: BASE,
    config: { rate: RATE, duration: DURATION, preAllocatedVUs: PREALLOCATED_VUS, maxVUs: MAX_VUS, symbols: SYMBOLS, intervals: INTERVALS, limit: LIMIT },
    outcomes: ['bars_latency_ok', 'bars_latency_empty', 'bars_latency_other'],
    counters: [],
    notMeasured: [
      'the server under a page of bars only: no cursors are followed (prevCursor, nextCursor)',
      'the stream, the stream gateway and the replay: this reads REST only',
      'correctness of the bar values: only the status and the shape are checked',
      'latency per interval or per symbol: the outcome trends are by check result only',
      'behaviour behind the dashboard proxy beyond what BASE_URL reaches',
    ],
  });
}
