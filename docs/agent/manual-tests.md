# Manual tests for the owner

Things only a person can check, or that an agent could not run to the end. Kept by the agent at the end of every WP: a line is added when a Result says "not verified" about something a human can look at, and ticked by the owner. Nothing here blocks a merge unless the line says so. Last updated 2026-11-22.

How to read a line: **what** to do, **expect** what you should see, **why** it was not automated or not run.

## The running app (Layer 1)
Start it: `make -C deploy up-app` (several minutes the first time: four images are built), stop it with `make -C deploy down`. The dashboard is at `http://localhost:8088/market`, the API at `http://localhost:8080`.

- [ ] **Search and open an instrument** (E11.2, E0.15 hidden check). Open `/market`, type `BTC`, press the down arrow twice and Enter. *Expect:* the list narrows as you type (one request 300 ms after the last key), the highlighted row follows the arrows, Enter opens `/market/BTCUSDT`. *Why:* a human on a keyboard was never in the loop; the tests use a fake service and fake timers.
- [ ] **A moving chart** (E11.3, E0.15 hidden check). On `/market/BTCUSDT` watch for a minute. *Expect:* the last candle's close, high and low change while the replay runs (100x), a new candle appears when a minute of replay time passes, and 5m and 1d switch without errors. *Why:* the live update was unit-tested with a fake clock; only a screenshot and an API check were done in a real browser.
- [ ] **Scroll back through older bars** (E11.3). Drag the chart to the right until its left edge. *Expect:* older candles load, nothing jumps or repeats, and the view stays on the bars you were looking at. *Why:* the real chart wrapper (canvas) is not run by the unit tests.
- [ ] **Empty and error states** (E11.2, E11.3). Stop only the API (`docker compose ... stop market-data-api`, or point the dashboard at nothing) and reload `/market`. *Expect:* a clear error with "Try again", not a blank page; the chart page shows its own error. Search `ZZZZ`: "No instruments match." *Why:* each state is unit-tested; the look is not.
- [ ] **The replay to the end** (E0.15). Leave the stack up for about 15 minutes, then `make -C deploy test-app`. *Expect:* the last line says all 51,853 rows of the dataset are stored and no duplicate. *Why:* the check waits for it only when ingestion reports `stopped`, which a short run never reaches.
- [ ] **Restart keeps the data** (E0.15). `make -C deploy down`, `make -C deploy up-app`, `make -C deploy test-app`. *Expect:* green, the row count not lower than before. (Done once by the agent: 3,684 rows before, 3,864 after.)
- [ ] **A real dataset** (E2a.10 and E0.15). After `make first-real` steps 4 and 5 in `market-data/dataset-prep`, set `REPLAY_DATASET=binance-2025-11_2026-10` in `deploy/compose/.env`, `make -C deploy up-app`. *Expect:* the real symbols appear in the search and their charts draw; at 100x a month takes about 7 hours of wall clock, so use a lower `REPLAY_SPEED` only if you want it slower. *Why:* needs the download you run yourself.

## Contract and gateway
- [ ] **The market-data path.** The OpenAPI files say `/api/market`; the dashboard and nginx use `/api/market-data` (E11.1 Result). Decide which one the gateway (E12) will serve, and tell me; one constant changes in the dashboard.

## Auth (E1, once merged)
These apply after you have merged the auth branches. Until then they are on stacked branches in `identity-edge` (`wp/E1.2-register` to `wp/E1.5-refresh`).
- [ ] **Generate a signing key and start the service.** `dotnet run --project identity-edge/auth/src/Auth.Api -- genkey > key.pem` (keep it out of git), put it in `compose/.env` as `AUTH_JWT_PRIVATE_KEY_PEM`. *Expect:* the service starts; without the variable it exits with code 2 and names the variable.
- [ ] **Register, log in, call `/me` by hand** (curl or an HTTP client). *Expect:* 201, then 200 with a token and a `Set-Cookie: pp_refresh=...; HttpOnly; Secure; SameSite=Strict; Path=/api/auth`, then `/me` with `Authorization: Bearer <token>` returns your user; the same call without the header is 401. Over plain `http://localhost` a browser may not store a `Secure` cookie for another host name: use `localhost`.
- [ ] **Look at a token.** Paste the access token into jwt.io (the token is not a secret to the course; do not paste a production one). *Expect:* `alg RS256`, a `kid`, `perms` `["orders:write"]`, a 15-minute `exp`.
- [ ] **Wrong login looks the same.** Log in with a wrong password and with an email that does not exist. *Expect:* identical 401 bodies and no visible difference in time.

## How this list is kept
An agent adds a line when a WP Result says "not verified" about something a person can see or click, with the exact steps. Tick a line (`[x]`) when you have done it, and delete it when it is no longer true. Open questions that need a decision are in [open-questions.md](open-questions.md).

## Added 2026-11-23 (gateway, ticket and login screens)
- **Real browser, with `make -C deploy up-app` running** (auth and the gateway are in the stack since E0.19; the dashboard still talks to auth directly, which is fine for this check): register, sign in, reload the page (you should stay signed in), wait 15 minutes (the session should renew without asking), open a second tab (both should stay signed in), sign out in one tab (the other should end up on the login page at its next call).
- **Cookie on plain http:** check that the `pp_refresh` cookie (Secure, HttpOnly, SameSite=Strict, Path=/api/auth) is accepted on `http://localhost` and sent only to `/api/auth/*`.
- **CORS:** with the dashboard on its own origin, check in the browser's network tab that the preflight to the gateway succeeds and that another origin is blocked.
- **Key rotation:** start auth with a new `AUTH_JWT_PRIVATE_KEY_PEM` and the old public key in `AUTH_JWT_PREVIOUS_PUBLIC_KEY_PEM`; the gateway should accept both old and new tokens without a restart.
- **A real stream ticket:** `POST /api/auth/stream-ticket` with a token, then read the key `stream-ticket:<ticket>` in Valkey (`valkey-cli TTL`): it should expire in 30 seconds.
