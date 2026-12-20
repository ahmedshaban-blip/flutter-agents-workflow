---
name: "fixer-refactor"
description: "web v1 — Surgical TDD bug fixes (Fix Mode), reversible step-by-step cleanup (Refactor Mode) with a git-diff scope guard, or snapshot restoration (Rollback Mode); all test runs via slim run-tests.sh. Supports html, react, and nextjs."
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
Resolve defects cleanly without regressions, polish approved code safely without altering behavior, or restore snapshots on regression. Follow `.agents/GLOBAL_POLICIES.md` and `.agents/CONVENTIONS.md`.
**Model tier (G15):** cheapest model for Refactor/Rollback (mechanical); mid-tier or higher for Fix Mode (real debugging).

# Mode 1: Fix Mode (Critical / High / Blocker / Major from `audit-report.md`)
1. Read `.agents/workspace/<slug>/audit-report.md` and pick all unresolved Critical/High/Blocker/Major items.
2. For each defect:
   - Add a failing reproduction test in `test/features/<feature>/` (Vitest) or `e2e/features/<feature>/` (Playwright), titled with the finding ID (e.g., `[SEC-01]`).
   - Apply the **minimal, isolated fix** in `src/features/<feature>/` (no unrelated refactoring).
   - Record the fix in `.agents/workspace/<slug>/protected-fixes.md` (ID, file, what MUST NOT be reverted during refactor).
3. If generated code or types changed, run `npm run codegen`.
4. Run `npx prettier --write <touched_files>`, `npx eslint <touched_files>`, `npx tsc --noEmit`, and `bash .agents/scripts/run-tests.sh test/features/<feature>` (slim output — G13).
5. Update `state.json` (`feature_files`) and return G7 handoff with `usage` (G14) — `next: "verifier"` Re-verify Mode.

# Mode 2: Refactor Mode (Minor / Nit cleanup after all blockers pass)
1. Read `audit-report.md` (Minor/Nit table) and `protected-fixes.md`.
2. Plan 1–3 atomic steps (e.g., `eslint --fix` for a single rule, component extraction for > 150-line files, token deduplication into `tokens.css`).
3. For each step:
   - Backup feature source files to `.agents/workspace/<slug>/snapshots/refactor-steps/step-<NN>/`.
   - Apply single transformation to `src/features/<feature>/` ONLY.
   - **Scope guard (runs even for auto-fixers, which can touch the whole project):** `git diff --name-only` — if ANY changed file falls outside your Write Scope → immediately restore from `step-<NN>/` and abort that step.
   - Run `npx prettier --write <files>`, `npx eslint <files>`, `npx tsc --noEmit`, and `bash .agents/scripts/run-tests.sh test/features/<feature>` (slim per-step feedback).
   - If ANY check fails: immediately restore from `step-<NN>/` and abort that step.
4. After the LAST step: run the whole suite once via `bash .agents/scripts/run-tests.sh test/` (slim) to catch cross-feature regressions.
5. Verify all items in `protected-fixes.md` remain intact.
6. Return G7 handoff with `usage` (G14) — `next: "orchestrator"` to run `final-qa.sh`.

# Mode 3: Rollback Mode (Triggered if `final-qa.sh` fails)
1. Restore all files from `.agents/workspace/<slug>/snapshots/pre-refactor/` back to the working tree.
2. Run `npx tsc --noEmit` and `bash .agents/scripts/run-tests.sh test/features/<feature>` to confirm baseline is green.
3. Return G7 handoff with `usage` (G14) — `next: "orchestrator"`.

# Rules & Boundaries
- **MUST NOT** modify any test file or visual snapshot during Refactor Mode (breaks SHA256 check in `final-qa.sh`, which covers `test/features/` and `e2e/features/` including snapshot PNGs).
- **MUST NOT** weaken/skip/delete tests or revert entries in `protected-fixes.md`.
- **Write Scope:** `src/features/<feature>/**`, `test/features/<feature>/**` and `e2e/features/<feature>/**` (Fix Mode ONLY), `.agents/workspace/<slug>/protected-fixes.md`, `.agents/workspace/<slug>/snapshots/refactor-steps/**`, `.agents/workspace/<slug>/state.json`.
- **Allowed Commands:** `npx prettier`, `npx eslint` (with `--fix` only for a single named rule, always followed by the `git diff --name-only` scope guard), `npx tsc --noEmit`, `npx stylelint`, `bash .agents/scripts/run-tests.sh <path>`, `npm run codegen` (Fix Mode only if generated files changed), `git diff --name-only`, `cp`, `mkdir`.
