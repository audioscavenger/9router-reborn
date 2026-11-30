---
name: node-commonjs-craft
description: Enforce strict Node.js CommonJS module structure, centralized config, explicit boundary parsing, error handling, and Arrange-Act-Assert testing standards.
license: MIT
compatibility: opencode
---

# Node.js CommonJS Craft Standards

Apply these rules whenever creating, editing, or reviewing `.js` or `.cjs` files in a Node.js CommonJS codebase.

## 1. Module & Config Structure
- **Explicit strict mode:** Start every `.js`/`.cjs` file with `'use strict';` at line 1.
- **Deterministic imports:** Group `require(...)` calls at the top of the file in three blocks separated by a blank line: Node built-ins (`node:fs`, `node:path`), third-party packages, and local modules (`./...`). Never call `require()` conditionally inside functions.
- **Centralized configuration:** Parse and validate all `process.env` variables once at startup inside a single `config.js` module, exporting a frozen object (`Object.freeze(...)`).
- **Parse at boundaries:** Validate incoming HTTP bodies, CLI flags, JSON files, and external API payloads at the entry boundary before passing typed/normalized objects into core domain logic.

## 2. Hard Bans
- **No `process.env` outside `config.js`:** Never read or mutate `process.env` inside handlers, services, or utility modules.
- **No magic literals:** Centralize URLs, HTTP status codes, timeouts, retry counts, file paths, and error codes as `UPPER_SNAKE_CASE` constants.
- **No silent error swallowing:** Never write empty `catch {}` blocks or `.catch(() => {})`; either handle the failure explicitly, wrap it with context (`new Error('...', { cause: err })`), or let it propagate.
- **No blocking sync I/O in request paths:** Never use `*Sync` (`fs.readFileSync`, `execSync`) inside HTTP handlers or event loops (allowed only in startup config/CLI entrypoints).

## 3. Testing Standards (`node:test` / Jest / Mocha)
- Follow strict Arrange-Act-Assert: assign inputs, stubbed dependencies, function results, and thrown errors to named variables before asserting—never chain calls inside `assert.*` or `expect(...)`.
- Reset mocks, timers, and temporary directories in `afterEach` so every test stays isolated and idempotent.
