---
name: react-craft
description: Enforce clean component boundaries, minimal state, strict TypeScript/prop typing, and Arrange-Act-Assert testing for React applications.
license: MIT
compatibility: opencode
---

# React Craft Standards

Apply these rules whenever creating, editing, or reviewing `.tsx`, `.jsx`, hooks, or frontend state modules.

## 1. State & Component Discipline
- **Derive state, never mirror it:** Compute derived values during render (or via `useMemo` only when measurably expensive); never sync props or query state into `useState` via `useEffect`.
- **Keep components shallow:** Extract data fetching, parsing, and business logic into pure functions or custom hooks (`use*`). Components should only bind state to JSX.
- **Parse external data at boundaries:** Validate API responses, URL params, and `localStorage` payloads into typed domain objects before passing them into component trees.

## 2. Hard Bans
- **No magic literals:** Centralize API routes, query keys, storage keys, timeouts, and UI threshold constants in a dedicated constants/config module.
- **No `import.meta.env` / `process.env` outside config:** Read environment variables in a single validated config module, never inside components or hooks.
- **No `useEffect` for event chains:** Trigger side effects from user event handlers (`onClick`, `onSubmit`), not reactive `useEffect` cascades.
- **No `any` or unsafe type assertions:** Model discriminated unions for loading, error, and ready states so illegal UI states cannot render.

## 3. Testing Standards (Vitest / Testing Library)
- Follow strict Arrange-Act-Assert: extract rendered queries, user events, and mock payloads into named variables before `expect(...)`.
- Query elements by accessible role or label (`getByRole`, `getByLabelText`), never by CSS class or `data-testid` unless no semantic role exists.
