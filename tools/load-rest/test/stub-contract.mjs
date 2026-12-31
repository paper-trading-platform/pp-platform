// Checks the stub itself against the answers the scripts depend on (E13.4). Node's fetch,
// no packages. Usage: node stub-contract.mjs <origin>. Exits 1 at the first wrong answer.
const base = process.argv[2];
if (!base) {
  console.error('stub-contract: give the stub origin');
  process.exit(2);
}

let failures = 0;
function expect(label, res, status) {
  const ok = res.status === status;
  if (!ok) failures += 1;
  console.log(`${ok ? 'ok  ' : 'FAIL'} ${label}: ${res.status} (want ${status})`);
  return res;
}

async function post(path, body, headers = {}) {
  return fetch(base + path, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', ...headers },
    body: typeof body === 'string' ? body : JSON.stringify(body),
  });
}

const email = `stub-${Date.now()}@load.test`;
const password = 'stub-password-1';
expect('register', await post('/api/auth/register', { email, password }), 201);
expect('register again: 409', await post('/api/auth/register', { email, password }), 409);
const login = expect('login', await post('/api/auth/login', { email, password }), 200);
const { accessToken } = await login.json();
const auth = { Authorization: `Bearer ${accessToken}` };
const key = `key-${Date.now()}-abcdef`;
const order = (side, quantity) => JSON.stringify({ type: 'market', symbol: 'BTCUSDT', side, quantity });

expect('order without a token: 401', await post('/api/ledger/orders', order('buy', '0.00100000'), { 'Idempotency-Key': key }), 401);
expect('order without Idempotency-Key: 400', await post('/api/ledger/orders', order('buy', '0.00100000'), auth), 400);
expect('quantity 0.001 (not 8 decimals): 400', await post('/api/ledger/orders', order('buy', '0.001'), { ...auth, 'Idempotency-Key': `${key}-q` }), 400);
expect('zero quantity: 400', await post('/api/ledger/orders', order('buy', '0.00000000'), { ...auth, 'Idempotency-Key': `${key}-z` }), 400);
expect('sell with no position: 422', await post('/api/ledger/orders', order('sell', '0.00100000'), { ...auth, 'Idempotency-Key': `${key}-s` }), 422);
const buy = expect('buy: 201', await post('/api/ledger/orders', order('buy', '0.00100000'), { ...auth, 'Idempotency-Key': key }), 201);
const filled = await buy.json();
if (filled.quantity !== '0.00100000' || filled.status !== 'filled') {
  failures += 1;
  console.log(`FAIL buy body: quantity ${filled.quantity}, status ${filled.status}`);
}
const replay = expect('same key and body again: 200 replayed', await post('/api/ledger/orders', order('buy', '0.00100000'), { ...auth, 'Idempotency-Key': key }), 200);
if (replay.headers.get('idempotent-replayed') !== 'true') {
  failures += 1;
  console.log('FAIL replay has no Idempotent-Replayed: true');
}
expect('same key, other body: 422 key reused', await post('/api/ledger/orders', order('buy', '0.00200000'), { ...auth, 'Idempotency-Key': key }), 422);
expect('sell after the buy: 201', await post('/api/ledger/orders', order('sell', '0.00100000'), { ...auth, 'Idempotency-Key': `${key}-sell` }), 201);
expect('a bars read: 200', await fetch(`${base}/api/market/instruments/BTCUSDT/bars?interval=1m&limit=3`), 200);
expect('bars with a bad interval: 400', await fetch(`${base}/api/market/instruments/BTCUSDT/bars?interval=2m`), 400);

if (failures > 0) {
  console.log(`stub-contract: ${failures} wrong answer(s)`);
  process.exit(1);
}
console.log('stub-contract: ok');
