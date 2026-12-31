// Load script: POST /api/ledger/orders, market orders (E13.4, WP item 2).
// setup() registers and logs in USERS throwaway users on @load.test (D3); the scenario then
// places market orders at a constant rate (D2) with a fresh Idempotency-Key each. Needs the
// ledger behind the gateway: the compose stack does not have one yet (README.md).
import http from 'k6/http';
import { check } from 'k6';
import exec from 'k6/execution';
import { Counter, Trend } from 'k6/metrics';
import {
  guardBaseUrl, envStr, envInt, durationSeconds, problemType, uuidv4, randomAlnum, summaryOutput, TREND_STATS,
} from './lib/common.js';

const BASE = guardBaseUrl(envStr('BASE_URL', 'http://localhost:8088'));
const USERS = envInt('USERS', 5, 1, 8); // auth allows 10 registrations and 10 logins a minute per address
const RATE = envInt('RATE', 5, 1, 1000);
const DURATION = envStr('DURATION', '60s');
// Tokens live 15 minutes; a run longer than 14 minutes would outlive them (WP item 2).
if (durationSeconds(DURATION) > 14 * 60) throw new Error('DURATION must be 14m or less: tokens live 15 minutes');
const PREALLOCATED_VUS = envInt('PREALLOCATED_VUS', 10, 1, 10000);
const MAX_VUS = envInt('MAX_VUS', 50, 1, 10000);
const SYMBOL = envStr('SYMBOL', 'BTCUSDT');
if (!/^[A-Z0-9]{2,20}$/.test(SYMBOL)) throw new Error('SYMBOL must be a symbol such as BTCUSDT');
// The quantity is sent as the string it is given as: an 8-decimal string, never a JS number.
const QTY = envStr('QTY', '0.00100000');

// Known refusals that are counted under their own tag, not as a tool failure (WP item 2).
const INSUFFICIENT_POSITION = 'urn:pptrade:problem:insufficient-position';
const NO_PRICE = 'urn:pptrade:problem:no-price';
const KNOWN_REFUSALS = [INSUFFICIENT_POSITION, NO_PRICE];

export const options = {
  scenarios: {
    orders: {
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
    'http_req_failed{name:orders}': ['rate<0.01'],
    'http_req_duration{name:orders}': ['p(95)<300'], // D4: a placeholder until E13.5 sets it from the design
    'checks{scenario:orders}': ['rate>0.99'], // a run where every order is refused fails
  },
};

const fillLatency = new Trend('orders_latency_fill', true);
const refusedLatency = new Trend('orders_latency_refused', true);
const otherLatency = new Trend('orders_latency_other', true);
const insufficientPosition = new Counter('orders_refused_insufficient_position');
const noPrice = new Counter('orders_refused_no_price');

const JSON_HEADERS = { 'Content-Type': 'application/json' };

function register(email, password) {
  const res = http.post(
    `${BASE}/api/auth/register`,
    JSON.stringify({ email, password }),
    { headers: JSON_HEADERS, tags: { name: 'register' } },
  );
  if (res.status !== 201) {
    throw new Error(`register returned ${res.status}; a 429 means auth's limit of 10 a minute: lower USERS or wait`);
  }
}

function login(email, password) {
  const res = http.post(
    `${BASE}/api/auth/login`,
    JSON.stringify({ email, password }),
    { headers: JSON_HEADERS, tags: { name: 'login' } },
  );
  if (res.status !== 200) {
    throw new Error(`login returned ${res.status}; a 429 means auth's limit of 10 a minute: lower USERS or wait`);
  }
  let token = '';
  try {
    token = res.json('accessToken');
  } catch (e) {
    token = '';
  }
  if (typeof token !== 'string' || token === '') throw new Error('login gave no access token');
  return token;
}

export function setup() {
  // Emails and passwords are made here and never printed (no secrets in logs or results).
  const run = Date.now().toString(36);
  const tokens = [];
  for (let i = 0; i < USERS; i += 1) {
    const email = `load-${run}-${i}-${randomAlnum(6).toLowerCase()}@load.test`;
    const password = `Lt-${randomAlnum(20)}-A1`;
    register(email, password);
    tokens.push(login(email, password));
  }
  return { tokens };
}

export default function (data) {
  const i = exec.scenario.iterationInTest;
  const token = data.tokens[i % data.tokens.length];
  // Per user the order is buy, sell, buy, sell, so a sell follows a buy of the same quantity.
  const side = Math.floor(i / data.tokens.length) % 2 === 0 ? 'buy' : 'sell';
  const body = JSON.stringify({ type: 'market', symbol: SYMBOL, side, quantity: QTY });
  const res = http.post(`${BASE}/api/ledger/orders`, body, {
    headers: {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${token}`,
      'Idempotency-Key': uuidv4(),
    },
    tags: { name: 'orders' },
    responseCallback: http.expectedStatuses({ min: 200, max: 299 }, 422),
  });

  if (res.status === 401) {
    exec.test.abort('the access token was refused (401): the run stops. Use a shorter DURATION or fewer users.');
  }

  const type = res.status === 422 ? problemType(res) : '';
  if (res.status === 201) {
    fillLatency.add(res.timings.duration);
  } else if (KNOWN_REFUSALS.includes(type)) {
    refusedLatency.add(res.timings.duration);
    if (type === INSUFFICIENT_POSITION) insufficientPosition.add(1);
    else noPrice.add(1);
  } else {
    otherLatency.add(res.timings.duration);
  }

  check(res, {
    'orders: 201 fill, or a known refusal (insufficient-position, no-price)': (r) =>
      r.status === 201 || KNOWN_REFUSALS.includes(type),
  });
}

export function handleSummary(data) {
  return summaryOutput(data, {
    script: 'orders',
    baseUrl: BASE,
    config: { users: USERS, rate: RATE, duration: DURATION, preAllocatedVUs: PREALLOCATED_VUS, maxVUs: MAX_VUS, symbol: SYMBOL, qty: QTY },
    outcomes: ['orders_latency_fill', 'orders_latency_refused', 'orders_latency_other'],
    counters: ['orders_refused_insufficient_position', 'orders_refused_no_price'],
    notMeasured: [
      'the fill itself: no price, slippage or cash is checked; the ledger is not inspected',
      'limit orders, cancels and reads of orders: market orders only',
      'the 409 busy answer on a repeated key: keys are never repeated',
      'idempotent replay (200): no request is sent twice',
      'the token refresh: a run is kept under the 15-minute token life instead',
      'the ledger itself, which the compose stack does not run yet',
    ],
  });
}
