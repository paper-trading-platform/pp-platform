# Stack profiles

Starting points, not rules. Before recommending one, read the owner's global agent notes for their machines, servers, cloud accounts and preferences, and adapt the deploy target to what they actually have. All listed tools are permissively licensed.

## Contents
1. Rust API + web frontend (single binary)
2. Python bot or worker (Docker Compose)
3. Next.js site or shop
4. TypeScript API service (Node)
5. Static site

---

## 1. Rust API + web frontend (single binary)
**Good for:** private dashboards and internal tools, low memory, one artifact to deploy.
**Costs:** Rust learning curve and compile times; two toolchains.
- Backend: axum + tokio; `thiserror`/`anyhow`; `tracing` JSON logs; `ts-rs` to generate TS types from Rust models; `rust-embed` to serve the web build.
- Frontend: React + Vite + TypeScript strict, TanStack Query; `vite-plugin-pwa` if installable.
- Design tokens: CSS custom properties in `web/src/shared/styles/tokens.css` (`:root` plus a dark set), imported once by the app.
- Layout: `backend/src/{main,app,config,error,auth}.rs` + `modules/<feature>/{model,port,service,routes,adapters}`; `web/src/{app,features,shared}`.
- Rules: `#![forbid(unsafe_code)]`; no `unwrap` outside tests; routes → service → port ← adapter.
- Tooling: `cargo clippy --all-targets -- -D warnings`, `rustfmt`, `cargo test`; `tsc --noEmit`, ESLint (typescript-eslint), Vitest; `cargo deny check licenses` for the license check.
- Deploy: on a self-hosted server as a systemd user service bound to `127.0.0.1`, published through a reverse proxy or a private-network proxy (VPN). Rollback: keep the previous binary.

## 2. Python bot or worker (Docker Compose)
**Good for:** chat bots, scrapers, schedulers, anything built around external APIs.
**Costs:** runtime typing discipline needed; container setup.
- Python 3.12+ with `uv` for dependencies; httpx; pydantic-settings for config (fails fast); structlog or stdlib logging as JSON; a bot framework for the chat platform (e.g. aiogram for Telegram).
- Storage/cache as needed: Postgres, Valkey (BSD; prefer over Redis' current license), a vector database.
- Layout (clean/layered): `src/<pkg>/{domain,services,infrastructure,presentation}`; frozen dataclasses for domain models; explicit type hints everywhere.
- Tooling: `ruff check` + `ruff format`, `mypy --strict` (or pyright), `pytest` (+ `pytest-asyncio`), `pip-licenses` for the license check; `pre-commit` hooks incl. gitleaks.
- Deploy: Docker Compose on a server, non-root user in images, `restart: unless-stopped`, ports bound to `127.0.0.1` unless public on purpose, log rotation (`json-file` max-size). Rollback: previous image tag.

## 3. Next.js site or shop
**Good for:** public websites, shops, content with SEO.
**Costs:** framework churn (read the installed version's docs); server/client boundary rules.
- Next.js (App Router), TypeScript strict, Tailwind; feature folders with one public entry (`features/<name>/index.ts`); `app/` is routing only.
- Secrets never under `NEXT_PUBLIC_*`; server-only code in route handlers.
- Design tokens: CSS custom properties in `app/tokens.css` mapped into the Tailwind theme (`theme.extend` reads the variables), so classes and raw CSS share one source.
- Tooling: ESLint (formatting via `@stylistic` or Prettier, pick one and record it), `tsc --noEmit`, Vitest for logic, Playwright for 3–5 critical paths; `license-checker` for licenses.
- Deploy: a container platform (staging + prod) or a server behind a reverse proxy. Rollback: previous revision or image.

## 4. TypeScript API service (Node)
**Good for:** JSON APIs and webhooks when the team works in TypeScript.
**Costs:** runtime validation needed at the edges.
- Node LTS; Fastify or NestJS; zod for config and request validation; pino logs; database driver behind repositories.
- Tooling: ESLint, `tsc --noEmit`, Vitest or Jest; integration tests against a real database (testcontainers or in-memory); `license-checker`.
- Deploy: a container platform (staging + prod; plain config in committed env files, secrets in the platform's secret store) or Compose on a server. Rollback: previous revision.

## 5. Static site
**Good for:** landing pages, docs, portfolios.
- Astro or plain Vite; TypeScript; Tailwind optional.
- Design tokens: CSS custom properties in `src/styles/tokens.css`.
- Tooling: ESLint, `tsc`, a link checker; Playwright smoke on the main page.
- Deploy: a static host (GitHub Pages, Cloudflare Pages) or any container platform; no server state.
