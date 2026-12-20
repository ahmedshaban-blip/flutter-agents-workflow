# Project Conventions (Template — Keep <= 100 Lines per G4)

Copy this file to `.agents/CONVENTIONS.md` in your target web project and adapt it to match your codebase. Supported stacks: `html` (vanilla HTML/CSS/JS), `react` (Vite + React + TypeScript), `nextjs` (App Router + TypeScript). Set `stack` in `state.json`.

## 0. Stack Matrix
| Concern | html | react | nextjs |
|---|---|---|---|
| Feature root | `src/features/<f>/` | `src/features/<f>/` | `src/features/<f>/` + thin `app/<route>/page.tsx` (≤ 50 lines) |
| Language | JS with JSDoc types (or TS) | TypeScript (`.ts`/`.tsx`) | TypeScript (`.ts`/`.tsx`) |
| Routing | `src/core/routing/routes.js` (path map) | `routes.ts` + `app_routers.tsx` (react-router) | App Router folders; path constants in `routes.ts` |
| Server calls | `fetch('/api/...')` (relative) | `fetch('/api/...')` (relative, dev-server proxy) | Route handlers `app/api/**/route.ts`; secrets server-only |

## 1. Architecture & Folder Layout
- **Pattern:** Feature-Based Clean Architecture under `src/features/<feature>/`:
  - `data/models/` (immutable types: `readonly` fields, `fromJson` / `toJson` parsers)
  - `data/datasources/` (HTTP via `fetch` + `AbortController`, IndexedDB, or API clients)
  - `data/repos/` (repository interface + implementation; optional if controller → datasource directly)
  - `logic/` (`<feature>-controller.ts` + `<feature>-state.ts`; framework-free TypeScript — NO DOM, React, or Next imports)
  - `ui/screens/`, `ui/widgets/`, `ui/hooks/` (`use<Feature>.ts` adapter) — presentation only, zero repository/datasource imports
- **Dependency Injection:** composition root `src/core/di/dependency_injection.ts` — memoized singleton factories for repos/services; a new controller per screen mount.
- **Routing:** path constants in `src/core/routing/routes.ts`; route wiring in `app_routers.tsx` (react) or App Router folders (nextjs).

## 2. State Management & Error Handling
- **States:** TypeScript discriminated unions: `type <Feature>State = { readonly kind: 'initial' } | { readonly kind: 'loading' } | ...`. Switch on `kind` with an exhaustive `assertNever` check.
- **Controller (Cubit equivalent):** `state`, `emit(next)`, `subscribe(listener)` returning an unsubscribe function. `dispose()` aborts in-flight fetches (`AbortController`), clears timers, and removes listeners; guard `emit` after dispose.
- **React adapter:** `useSyncExternalStore` with a selector so components re-render only on the slice they read (mirrors `buildWhen`).
- **Errors:** Catch all data-layer errors and map them via `AppErrorMapper.toUserMessage(error)` to localized Arabic `AppError` messages. Never render raw errors, stack traces, or PII to the UI or console.

## 3. UI, Design Tokens & Localization
- **Tokens Only:** CSS custom properties in `src/core/design/tokens.css` — `--color-*` (colors), `--text-*` typography classes, `--space-*`, `--radius-*`. No raw hex colors and no `px` font sizes in components; use `rem` or `clamp()` for fluid sizing.
- **Shared Widgets:** Reuse `src/core/widgets/` (`AppTextButton`, `AppTextField`, `AppHeader`, `AppLoadingIndicator`, `AppErrorView`) before creating new ones.
- **Arabic RTL & A11y:** Default `<html lang="ar" dir="rtl">`. Use CSS logical properties (`margin-inline-start`, `padding-inline`, `inset-inline-end`) instead of left/right. Wrap mixed English codes in `<bdi>` or `dir="ltr"`. Interactive targets ≥ `48x48 CSS px`; visible `:focus-visible`; semantic elements and labels; honor `prefers-reduced-motion`.
- **Localization:** `src/locales/ar.json` and `en.json` with message keys; no hardcoded user-visible strings.
- **Performance:** Select only needed state slices; virtualize long lists (`@tanstack/react-virtual`) or use `content-visibility`; `React.memo` for expensive pure widgets; `next/image` or explicit `width`/`height` + `loading="lazy"`; debounce input handlers; remove every listener and timer on unmount.

## 4. Security & Environment
- Never commit API keys, tokens, or secrets. Runtime secrets live in `.env.local` (server-only, nextjs) or `.env` (Vite: only `VITE_*` public values); document keys in `.env.example`.
- Browser code never contains secrets and never calls `localhost` or `127.0.0.1`; use relative URLs (`/api/...`) proxied by the dev server or framework.
- Session tokens: `HttpOnly` + `Secure` + `SameSite` cookies only — never `localStorage` or `sessionStorage`.
- HTTPS only; set a Content-Security-Policy; no `eval`; no `innerHTML` / `dangerouslySetInnerHTML` with unsanitized input. Avoid logging PII.

## 5. Testing & Runtime Performance Conventions
- Mirror `src/features/<feature>/` under `test/features/<feature>/` (Vitest + Testing Library, `*.test.ts` / `*.test.tsx`).
- Visual and e2e specs live under `e2e/features/<feature>/` (Playwright: `*.visual.spec.ts`, `*.perf.spec.ts`, `*.e2e.spec.ts`).
- Prefix every `test()` / `it()` title with `[AC-NN]` or `[EC-NN]` matching `blueprint.md`.
- Tag visual tests with `@visual` inside the title (e.g., `test('[AC-01] @visual renders the empty state', ...)`).
- Perf (`runtime_perf: true`): copy `test_driver/perf_helper.example.ts` → `e2e/perf/perf-helper.ts`. Budgets: `lcp_ms <= 2500`, `inp_ms <= 200`, `cls <= 0.1`, `tbt_ms <= 200`, `jank_frame_pct <= 5`, `heap_retained_ratio <= 1.10`.
- Coverage: Vitest with `@vitest/coverage-v8`; `coverage` lives under `test:` with reporter `lcovonly` → `coverage/lcov.info` (see `test_driver/vitest.config.example.ts`).
- Tooling baseline: `prettier`, `eslint`, `typescript`, `@types/node` (perf helper), `vitest`, `@vitest/coverage-v8`, `@testing-library/*`, `@playwright/test` (>= 1.46). Only packages approved in `blueprint.md`.
