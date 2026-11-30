# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

9Router (`9router-app`) — a local AI routing gateway + Next.js dashboard. It exposes one OpenAI-compatible endpoint (`/v1/*`) and routes traffic across 40+ upstream providers with format translation, model-combo fallback, multi-account fallback, OAuth/API-key credential management, token refresh, quota/usage tracking, and optional cloud sync.

Two published artifacts live in this one repo:
- The **dashboard + gateway** (root `package.json`, `9router-app`) — the Next.js server that does the actual routing.
- The **CLI launcher** (`cli/`, published to npm as `9router`) — a separate package that installs/starts the server and manages the tray. It has its own `package.json`, version, and build.

The code lives in `src/` (Next.js app + dashboard/compat APIs), `open-sse/` (the provider-agnostic routing/translation engine), `cli/` (the launcher package), and `tests/`.

## Commands

Dashboard/gateway (run from repo root):
```bash
cp .env.example .env
npm install
PORT=20128 NEXT_PUBLIC_BASE_URL=http://localhost:20128 npm run dev   # dev (webpack, port 20127 by default via next dev)
npm run build && PORT=20128 HOSTNAME=0.0.0.0 npm run start           # production
```
- Bun variants: `npm run dev:bun` / `build:bun` / `start:bun`.
- Default runtime port is **20128** (dashboard at `/dashboard`, API at `/v1`).
- Lint: `npx eslint .` (config `eslint.config.mjs`, extends `eslint-config-next`).

CLI package (`cli/`):
```bash
npm run cli:pack       # build + npm pack from root
cd cli && npm run dev  # nodemon watch
```

Tests (vitest, in `tests/`, an **independent** ESM package — not wired into root `npm test`):
```bash
npm install                             # ROOT deps first — tests import from src/ which needs `open`, `undici`, etc.
cd tests && npm install                 # then tests' own deps (vitest) → tests/node_modules (allowed by tests/.gitignore)
npx vitest run                          # all tests; auto-discovers tests/vitest.config.js
npx vitest run unit/capabilities.test.js   # single file (path relative to tests/)
```
> The committed `tests/package.json` `test` script hardcodes Unix paths (`NODE_PATH=/tmp/node_modules …`) — a shared-install workaround from upstream. On Windows (or anywhere), ignore it and use the `npx vitest` form above; `vitest.config.js` resolves the `open-sse`/`@/` aliases from the repo root regardless of where vitest lives.
>
> **The suite is NOT expected to be all-green on a plain checkout.** ~938 pass, ~64 fail. Judge regressions with `tests/__baseline__/verify-no-regression.mjs`, not a raw run. Expected red:
> - 26 catalogued in `tests/__baseline__/known-fails.txt` (rtk, oauth-cursor-auto-import, translator-request-normalization, …).
> - `unit/embeddings.cloud.test.js` imports `cloud/src/handlers/embeddings.js` — the `cloud/` worker dir is **not in this repo**, so it always fails here.
> - `unit/xai-oauth-service.test.js` times out (5s) when the xAI endpoint-discovery fetch isn't reachable/mocked.
> - `real/*.real.test.js` make live provider calls — need credentials, skip otherwise.
- `*.real.test.js` under `tests/translator/real/` make live provider calls — skip unless credentials are set.
- Regression baselines: `tests/__baseline__/verify-*.mjs` compare against committed snapshots (providers, aliases, OAuth URLs). Run these after touching provider registry / alias logic.

## Architecture

Two authoritative docs already exist — read them before working in these areas rather than re-deriving:
- `docs/ARCHITECTURE.md` — full system: request lifecycle, combo/account fallback, OAuth + token refresh, cloud sync, data model.
- `open-sse/AGENTS.md` — the routing/translation engine's own conventions and "how to add a provider/executor/translator". **Read this before editing anything under `open-sse/`.**

### Request flow (the thing to understand first)
`src/app/api/v1/*` route (Next rewrite maps `/v1/*` → `/api/v1/*` in `next.config.mjs`)
→ `src/sse/handlers/chat.js` (parse, combo expansion, account-selection loop)
→ `open-sse/handlers/chatCore.js` (detect source format, translate request, dispatch to executor, retry/refresh, stream setup)
→ `open-sse/executors/*` (per-provider upstream call; `default.js` handles any OpenAI-compatible provider)
→ `open-sse/translator/*` (client format ↔ provider format)
→ SSE back to client.

`src/sse/` is the app-side entry glue; `open-sse/` is the provider-agnostic engine (also usable standalone). Cross that boundary consciously.

### Translator engine (`open-sse/translator/`)
- Pivots through **OpenAI as the intermediate format**. A translator registered on an exact `source:target` pair (e.g. `claude:kiro`) runs as a **direct route**, skipping the lossy double-hop. Prefer a direct route for fragile pairs (thinking blocks, tool ids, non-base64 images, `is_error`).
- Translators **self-register** via `register(from, to, reqFn, resFn)` as an import side effect — a new translator file MUST be imported in `open-sse/translator/index.js` or it never runs.
- Never hardcode role/block/model strings — use `open-sse/translator/schema/` and `open-sse/config/` constants. Config-driven and DRY is enforced by convention here.

### Provider registry (`open-sse/providers/registry/*`)
- One file per provider. `providers/registry/index.js` is an **auto-generated** static import list — regenerate it with `scripts/migrate-registry.mjs` / `injectDisplayToRegistry.mjs`, don't hand-edit.
- Add a provider: copy `providers/REGISTRY_TEMPLATE.js`, add models to `config/providerModels.js`. Only add an executor for non-OpenAI-compatible upstreams.

### Persistence — IMPORTANT (ARCHITECTURE.md is stale here)
State is **no longer `db.json`**. It's a SQLite layer under `src/lib/db/` with an adapter fallback chain (`driver.js`): `bun:sqlite` → `better-sqlite3` (optional native dep) → `node:sqlite` (Node ≥22.5) → `sql.js` (pure-JS fallback, always works). `better-sqlite3` is deliberately in `optionalDependencies` so install never fails without build tools.
- `src/lib/localDb.js` is a **backward-compat shim** re-exporting `src/lib/db/index.js`. New code should import from `@/lib/db/index.js`; per-entity logic lives in `src/lib/db/repos/*`. Schema/migrations in `src/lib/db/migrations/`.
- DB file location resolves via `src/lib/db/paths.js` (`DATA_DIR`, else `~/.9router/`).
- Usage/logs (`src/lib/usageDb.js`, `usage.json` + `log.txt`) still live under `~/.9router` and do **not** follow `DATA_DIR`.

### RTK token saver (`open-sse/rtk/`)
Pre-translate hooks that compress `tool_result` content in-place to cut tokens. **Fail-open**: any error returns null and leaves the body untouched — never throw out of them. Skips `is_error`/`status:"error"` results to preserve traces.

## Conventions & gotchas

- Plain JavaScript (ESM), no TypeScript. `@/*` path alias → `src/*` (`jsconfig.json`).
- `custom-server.js` wraps the Next standalone server to derive client IP from the TCP socket and strip attacker-controlled `X-Forwarded-For` — trusting forwarding headers only from a loopback reverse proxy. Preserve this when touching request/IP/rate-limit code.
- Security-sensitive env: `JWT_SECRET` (session cookie), `INITIAL_PASSWORD` (default `123456` — must override), `API_KEY_SECRET`, `MACHINE_ID_SALT`. Full env contract in `.env.example` and ARCHITECTURE.md's env matrix.
- Binary/protobuf upstreams (kiro EventStream, cursor protobuf, commandcode NDJSON) don't round-trip through OpenAI — they're handled inside their own executor, not the translator.
- **Security-first on PRs**: Security is the top priority when reviewing or creating PRs. Audit authentication, credential/token storage & leaks, header manipulation (`X-Forwarded-For`), and SSRF risks before functional logic. Always include explicit security warnings/notes when reporting PR reviews or changes to the user.
- Versioning: root and `cli/` are versioned independently; changes are logged in `CHANGELOG.md`. Commit style is Conventional Commits (`fix(translator): …`, `feat(...)`).

## Agent skills

### Issue tracker

Issues and specs live as GitHub issues in `audioscavenger/9router-reborn` (this fork), operated through the official GitHub MCP server (`issue_read`, `issue_write`, `label_read`, `label_write`, `pulls_read`, `pulls_write`, `repos_read`, `repos_write`, `milestone_read`, `milestone_write`). See `docs/agents/issue-tracker.md`.

### Triage labels

Five canonical state labels (`needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`) plus category labels (`bug`, `enhancement`) and terminal labels (`spec`, `implement`, `done`). See `docs/agents/triage-labels.md`.

### Domain docs

Single-context layout: `GLOSSARY.md` at the repo root plus `docs/adr/` for architecture decision records. See `docs/agents/domain.md`.

- `changelog/` is read-only: a fix, feature, or merged PR lands without a changelog line. Release notes are written only when the maintainer asks, through the `update-changelog` skill.
- Load the `communication-style` skill once, at the start of the session, before your first reply.

## Engineering Principles, Coder Pool & Stack Craft Routing

Before planning, writing, or reviewing code in this repository, read the applicable skills in `.agents/skills/`:

### Phase 1: Planning & Architecture (`to-spec`, `to-tickets`, `chief-of-staff`)
- `.agents/skills/principle-subtract-before-you-add/SKILL.md` — delete or simplify existing layers before adding anything new.
- `.agents/skills/principle-outcome-oriented-execution/SKILL.md` & `.agents/skills/principle-model-the-domain/SKILL.md` — define domain types, interfaces, and invariants first.
- `.agents/skills/principle-type-system-discipline/SKILL.md` & `.agents/skills/principle-boundary-discipline/SKILL.md` — parse external data at boundaries and make illegal states unrepresentable.
- `.agents/skills/principle-foundational-thinking/SKILL.md` — design around core data structures and change seams.

### Phase 2: Implementation (`implement-spec`, `chief-of-staff` & Coder Pool `coder-heavy-1..3`, `coder-standard-1..2`)

- **Coder Pool Rotation:** Always dispatch implementation tickets across the 5 general-purpose coder subagents (`coder-heavy-1`, `coder-heavy-2`, `coder-heavy-3`, `coder-standard-1`, `coder-standard-2`) using strict round-robin slot assignment.
- **Heavy or standard:** `coder-heavy-*` hold Models with a million tokens of context; `coder-standard-*` hold 200k and up. Use a heavy coder when the ticket reads or writes enough to strain a 200k window: several large files, a repo-wide sweep, a long session that accumulates context. Use a standard coder for everything else; the work is the same, the context is smaller, and the Models behind it are cheaper and quicker. When in doubt, start standard and move the ticket to a heavy coder if it runs out of room.
- **Why the rotation matters:** each bin is a different set of Models over four or five providers, so a parallel batch that gives every ticket a different bin spreads the requests instead of queueing them behind one provider's rate limit. Two tickets in the same batch never share a bin, and a batch never reuses a bin it already used for a running ticket.
- **Load, not technology:** never pick a coder by the language or stack of the ticket; the stack is the craft skill's job. Pick by context need and by which bin is free.

- `.agents/skills/principle-minimize-reader-load/SKILL.md` & `.agents/skills/principle-fix-root-causes/SKILL.md` — keep functions shallow, state local, and fix root causes instead of adding silent guards.
- For stateful scripts, retries, or shared state: `.agents/skills/principle-make-operations-idempotent/SKILL.md` & `.agents/skills/principle-separate-before-serializing-shared-state/SKILL.md`.
- Load the matching stack craft skill for the ticket's target stack tag:
  - `.agents/skills/node-commonjs-craft/SKILL.md` (`[node]`)
  - `.agents/skills/shell-craft/SKILL.md` (`[shell]`)
  - `.agents/skills/react-craft/SKILL.md` (`[react]`)
  - `.agents/skills/ecs-craft/SKILL.md` (`[ecs]`)

### Phase 3: Review & Final Audit
- `.agents/skills/no-comments/SKILL.md` — strip redundant/narrating comments and enforce stack craft Hard Bans (no hardcoded literals, no scattered `process.env`, no chained test assertions).
