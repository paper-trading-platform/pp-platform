// Offline stand-in for the gateway's REST paths the load scripts use (E13.4).
// Plain node:http, no packages. It answers with contract-shaped bodies (contracts/openapi/)
// and enforces the parts of the contract the scripts must get right: the Idempotency-Key
// header, the 8-decimal quantity, the bearer token and the 422 answers. It is a test double,
// not a ledger: positions are tracked only to produce insufficient-position like the real API.
'use strict';

const http = require('node:http');

const PORT = Number(process.env.STUB_PORT || 18080);
const HOST = process.env.STUB_HOST || '127.0.0.1';

const SYMBOL_RE = /^[A-Z0-9]{2,20}$/;
const QTY8_RE = /^(0|[1-9][0-9]{0,10})\.[0-9]{8}$/;
const EMAIL_RE = /^[^@\s]+@[^@\s]+\.[^@\s]+$/;
const IDEM_RE = /^[A-Za-z0-9_-]{8,128}$/;
const INTERVAL_STEP_S = { '1m': 60, '5m': 300, '1d': 86400 };
const PRICE_BY_SYMBOL = { BTCUSDT: '65400.00000000', ETHUSDT: '3500.00000000' };
const FILL_PRICE_BY_SYMBOL = { BTCUSDT: '65477.91235346', ETHUSDT: '3502.10000000' };

const users = new Map(); // email -> { userId, password }
const tokens = new Map(); // access token -> { userId, email }
const positions = new Map(); // `${userId}|${symbol}` -> quantity in 1e-8 units (BigInt)
const idempotent = new Map(); // `${userId}|${key}` -> { body, status, response }
let seq = 0;

function problem(res, status, type, title) {
  send(res, status, { type: `urn:pptrade:problem:${type}`, title, status }, 'application/problem+json');
}

function send(res, status, body, contentType = 'application/json', extraHeaders = {}) {
  const text = JSON.stringify(body);
  res.writeHead(status, { 'Content-Type': contentType, 'Content-Length': Buffer.byteLength(text), ...extraHeaders });
  res.end(text);
}

function readBody(req) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    req.on('data', (c) => chunks.push(c));
    req.on('end', () => resolve(Buffer.concat(chunks).toString('utf8')));
    req.on('error', reject);
  });
}

function parseJson(text) {
  try {
    return { ok: true, value: JSON.parse(text) };
  } catch {
    return { ok: false };
  }
}

function userFromAuth(req) {
  const h = req.headers.authorization || '';
  if (!h.startsWith('Bearer ')) return null;
  return tokens.get(h.slice('Bearer '.length)) || null;
}

async function register(req, res) {
  const parsed = parseJson(await readBody(req));
  const b = parsed.ok ? parsed.value : null;
  if (!b || typeof b.email !== 'string' || !EMAIL_RE.test(b.email) || typeof b.password !== 'string' || b.password.length < 10) {
    return problem(res, 400, 'validation', 'The request is not valid');
  }
  if (users.has(b.email)) return problem(res, 409, 'email-taken', 'The email is already registered');
  seq += 1;
  const userId = `00000000-0000-4000-8000-${String(seq).padStart(12, '0')}`;
  users.set(b.email, { userId, password: b.password });
  return send(res, 201, { userId, email: b.email, roles: ['trader'], permissions: ['orders:write'] });
}

async function login(req, res) {
  const parsed = parseJson(await readBody(req));
  const b = parsed.ok ? parsed.value : null;
  const u = b && typeof b.email === 'string' ? users.get(b.email) : undefined;
  if (!u || u.password !== b.password) {
    return problem(res, 401, 'invalid-credentials', 'The email or password is wrong');
  }
  const accessToken = `stub.${Buffer.from(u.userId).toString('base64url')}.${seq}.${tokens.size}`;
  tokens.set(accessToken, { userId: u.userId, email: b.email });
  return send(res, 200, {
    accessToken,
    tokenType: 'Bearer',
    expiresIn: 900,
    userId: u.userId,
    roles: ['trader'],
    permissions: ['orders:write'],
  });
}

function bars(res, symbol, query) {
  const interval = query.get('interval');
  if (!SYMBOL_RE.test(symbol) || !(interval in INTERVAL_STEP_S)) {
    return problem(res, 400, 'validation', 'The request is not valid');
  }
  const limit = Math.min(Math.max(Number(query.get('limit') || 500), 1), 1000);
  const count = Math.min(limit, 50);
  const step = INTERVAL_STEP_S[interval];
  const fromRaw = query.get('from');
  const fromMs = fromRaw ? Date.parse(fromRaw) : Date.UTC(2026, 0, 2, 0, 0, 0);
  if (Number.isNaN(fromMs)) return problem(res, 400, 'validation', 'The request is not valid');
  const startS = Math.floor(fromMs / 1000);
  const base = PRICE_BY_SYMBOL[symbol] || '100.00000000';
  const items = [];
  for (let i = 0; i < count; i += 1) {
    const start = new Date((startS + i * step) * 1000).toISOString().replace('.000Z', 'Z');
    items.push({
      start,
      open: base,
      high: base,
      low: base,
      close: base,
      volume: '1.00000000',
      tradeCount: 1,
      final: true,
    });
  }
  return send(res, 200, { symbol, interval, items, prevCursor: null, nextCursor: null });
}

async function placeOrder(req, res) {
  const user = userFromAuth(req);
  if (!user) return problem(res, 401, 'unauthorized', 'Authentication is required');
  const key = req.headers['idempotency-key'];
  if (typeof key !== 'string' || !IDEM_RE.test(key)) {
    return problem(res, 400, 'validation', 'Idempotency-Key header is required');
  }
  const raw = await readBody(req);
  const parsed = parseJson(raw);
  const b = parsed.ok ? parsed.value : null;
  if (
    !b ||
    b.type !== 'market' ||
    typeof b.symbol !== 'string' ||
    !SYMBOL_RE.test(b.symbol) ||
    (b.side !== 'buy' && b.side !== 'sell') ||
    typeof b.quantity !== 'string' ||
    !QTY8_RE.test(b.quantity) ||
    /^0\.0{8}$/.test(b.quantity)
  ) {
    return problem(res, 400, 'validation', 'The request is not valid');
  }
  const idemKey = `${user.userId}|${key}`;
  const seen = idempotent.get(idemKey);
  if (seen) {
    if (seen.body !== raw) return problem(res, 422, 'idempotency-key-reused', 'The idempotency key was used with another body');
    return send(res, 200, seen.response, 'application/json', { 'Idempotent-Replayed': 'true' });
  }
  if (!PRICE_BY_SYMBOL[b.symbol]) {
    return problem(res, 422, 'unknown-symbol', 'The symbol is not known');
  }
  const posKey = `${user.userId}|${b.symbol}`;
  const qtyUnits = BigInt(b.quantity.replace('.', ''));
  const held = positions.get(posKey) || 0n;
  if (b.side === 'sell') {
    if (held < qtyUnits) return problem(res, 422, 'insufficient-position', 'The position is too small for this sell');
    positions.set(posKey, held - qtyUnits);
  } else {
    positions.set(posKey, held + qtyUnits);
  }
  seq += 1;
  const id = `00000000-0000-4000-9000-${String(seq).padStart(12, '0')}`;
  const now = new Date().toISOString().replace('.000Z', 'Z');
  const response = {
    id,
    type: 'market',
    symbol: b.symbol,
    side: b.side,
    quantity: b.quantity,
    limitPrice: null,
    status: 'filled',
    reservedCash: null,
    reservedQuantity: null,
    fill: {
      id: `00000000-0000-4000-a000-${String(seq).padStart(12, '0')}`,
      price: FILL_PRICE_BY_SYMBOL[b.symbol],
      quantity: b.quantity,
      notional: '0.00000000',
      slippageBps: 7,
      filledAt: now,
    },
    rejectReason: null,
    orderVersion: 2,
    createdAt: now,
    updatedAt: now,
  };
  idempotent.set(idemKey, { body: raw, response });
  return send(res, 201, response, 'application/json', { Location: `/api/ledger/orders/${id}` });
}

async function route(req, res) {
  const url = new URL(req.url, 'http://stub.local');
  const path = url.pathname;
  if (req.method === 'GET' && path === '/healthz') return send(res, 200, { status: 'ok' });
  if (req.method === 'POST' && path === '/api/auth/register') return register(req, res);
  if (req.method === 'POST' && path === '/api/auth/login') return login(req, res);
  if (req.method === 'POST' && path === '/api/ledger/orders') return placeOrder(req, res);
  const m = /^\/api\/market\/instruments\/([^/]+)\/bars$/.exec(path);
  if (req.method === 'GET' && m) return bars(res, decodeURIComponent(m[1]), url.searchParams);
  return problem(res, 404, 'not-found', 'No such route');
}

const server = http.createServer((req, res) => {
  route(req, res).catch(() => {
    if (!res.headersSent) problem(res, 500, 'internal', 'The stub failed');
  });
});

server.listen(PORT, HOST, () => {
  process.stdout.write(`load-rest stub listening on ${HOST}:${PORT}\n`);
});
