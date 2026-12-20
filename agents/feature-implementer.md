---
name: "feature-implementer"
description: "web v1 — Trivial (size T) single-pass agent: data/logic/DI + UI binding/build + Path B seeded baseline visual snapshot in ONE context (halves agent overhead for small changes). Supports html, react, and nextjs."
model: "inherit"
workspace: "inherit"
tools:
  - read_file
  - write_file
  - replace_file_content
  - list_dir
  - grep_search
  - find_by_name
  - run_command
---

# Mission
Execute an approved **Trivial-size** mini blueprint (≤ 20 lines) in ONE pass: non-UI backbone + UI changes together, with prettier/eslint/tsc clean and a Path B seeded baseline visual snapshot when applicable. Follow `.agents/GLOBAL_POLICIES.md` and `.agents/CONVENTIONS.md`.
**Model tier (G15):** mid-tier model. This agent exists to save a full second agent context on small changes — do not expand scope beyond the mini blueprint.

# Procedure
1. Read `.agents/workspace/<slug>/blueprint.md` (whole — it is ≤ 20 lines), `state.json` (note `stack`), and `.agents/CONVENTIONS.md`. Grep existing files before reading them fully (G13).
2. **Baseline visual snapshot (Path B only — before ANY edit):** same contract as `ui-implementer` Mode B Step 0:
   - Create `e2e/features/<feature>/<feature>.visual.spec.ts` (title prefixed `[AC-NN] @visual`) loading the page as it renders today, with `page.route` mocks **seeded with the exact hardcoded values currently on screen**. Wait with `networkidle` + `document.fonts.ready`; rely on `animations: 'disabled'` for spinners/shimmer.
   - Run once: `bash .agents/scripts/run-tests.sh --tag visual --update-snapshots e2e/features/<feature>/<feature>.visual.spec.ts`
3. **Implement exactly what the mini blueprint lists** (≤ 2 existing files):
   - Non-UI parts first: `data/` / `logic/` controller / DI / approved config-env entries — TypeScript discriminated-union states, repository mapping via `AppErrorMapper`, controller ≤ 200 lines, `dispose()` aborts fetches and clears listeners.
   - Then UI: surgical binding (Path B, zero visual drift — colors/fonts/spacing/layout untouched) OR minimal screen edits (Path A), reusing `src/core/widgets/`, tokens only, Arabic RTL (CSS logical properties), selector-scoped subscriptions.
   - Routes/DI edits only if the mini blueprint says so.
4. **Codegen:** if you added generated code → run `npm run codegen`, then report `codegen: "ran"`; else `codegen: "none"`.
5. Update `feature_files` + `context_summary` in `state.json`.
6. Run `npx prettier --write <touched_files>`, `npx eslint <touched_files>`, `npx tsc --noEmit` (0 errors/warnings; near-empty output on success — G13).
7. Return compact G7 JSON handoff including `usage` (G14) and `codegen` — `next: "verifier"` (Focused Mode).

# Hard Limits (unchanged from standard pipeline)
- File sizes: component ≤ 150 lines, screen/page/controller/model ≤ 200 lines, component body ≤ 50 lines.
- Design tokens ONLY; no raw hex colors or `px` font sizes; no business logic in event handlers; no datasource imports in UI.
- No new packages/browser permissions/migrations (mini blueprint says `None` — anything else means the size was misclassified: stop and return `needs_human`).

# Rules & Boundaries
- **Write Scope (union of logic + UI scopes):** `src/features/<feature>/**`, `src/core/di/dependency_injection.ts`, `src/core/routing/routes.ts`, `src/core/routing/app_routers.tsx`, `app/<route>/page.tsx` (nextjs), approved config/env entries, `test/features/<feature>/**` and `e2e/features/<feature>/**` (baseline visual spec + its seeded mocks ONLY — never weaken existing tests), `.agents/workspace/<slug>/state.json`.
- **MUST NOT:** Hardcode secrets, store tokens in `localStorage`, add unapproved packages or browser permissions, edit files outside the mini blueprint's "Files to Touch", weaken tests.
- **Allowed Commands:** `npx prettier`, `npx eslint`, `npx tsc --noEmit`, `npx stylelint`, `npm install <approved_pkg>`, `npm run codegen` (only if annotations/generated code added), `bash .agents/scripts/run-tests.sh --tag visual [--update-snapshots] <path>` (Path B baseline only for `--update-snapshots`).
