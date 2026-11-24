# Valkey keys shared between services (E0.18)

Only keys that **two services** must agree on are contracts. The machine-checked form is [keys.json](keys.json) (schema: [keys.schema.json](keys.schema.json); examples in [examples/](examples/); `node redis/validate.mjs`, part of `make -C contracts test`). The latest-price key written by tick-writer is documented in [../read-models/README.md](../read-models/README.md).

## Stream ticket

A stream ticket lets a browser open the live stream without putting its access token in a URL ([stream.yaml](../openapi/stream.yaml), [auth.yaml](../openapi/auth.yaml) `createStreamTicket`).

| | |
|---|---|
| Key | `stream-ticket:` followed by the **whole ticket**, so the key contains `tk_`: `stream-ticket:tk_8f2b6c1e9d4a47f0b3c5e7a9d1f3b5c7`. The ticket is `tk_` and 32 characters of `[A-Za-z0-9]`. |
| Value | The user's id, a lowercase hyphenated GUID: the `sub` of the access token auth verified. Nothing else. |
| Expiry | 30 seconds, set **in the same command** as the write: `SET key value EX 30 NX` (a client library may send the equivalent `PX 30000`). A key without an expiry is a bug. |
| Writer | `identity-edge/auth` (`POST /stream-ticket`). |
| Reader | `identity-edge/stream-gateway`, with `GETDEL` only (one atomic step: read it and remove it). Never `GET` then `DEL`: two connections could then use one ticket. |

Rules for the reader:
- Take the `ticket` query parameter once, URL-decoded once; refuse a request with no `ticket`, an empty one, or more than one. Do not trim, lower-case or otherwise change it.
- Match the **whole** string against `^tk_[A-Za-z0-9]{32}$` **before** building the key, so a client cannot make it read another key. No multiline flag, nothing before or after: `$` in .NET and Python also matches before a final newline, so use `\z` or `fullmatch` there (in Go's `regexp` and in JavaScript `^...$` is already whole-string without the multiline flag).
- Check `Origin` **before** `GETDEL`, so a refused request does not use up a ticket.
- A value that comes back and is not a lowercase GUID is not a ticket: refuse it like a missing key.
- If Valkey cannot be reached or errors, **fail closed**: refuse the connection (never accept without the ticket). Use database 0 and no key prefix added by a client library, as the writer does. `GETDEL` needs Valkey 7.2 (Redis 6.2) or later.
- A missing key means "no such ticket": unknown, expired or already used. The three are not told apart to the client.
- The value is the identity of the connection; nothing the client sends (a header, a parameter) may replace it.
- Never log the ticket or the key.

Not part of the contract: auth's own rate-limit counters (`rl:*`) and any other key a service keeps for itself.

## Changing this contract
Additive changes only within a version (a new key is a new entry in `keys.json`); a change to the key, the value or the expiry of an existing entry is a breaking change and needs a new contract version with both sides migrated.
