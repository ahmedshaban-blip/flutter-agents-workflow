# Global Policies (G1–G15)

All agents MUST obey these rules without exception. They are defined once here to avoid repeating them in every agent prompt.

- **G1 — NO GIT WRITES:** Never run `git add, commit, tag, branch, checkout, switch, merge, rebase, revert, reset, stash, cherry-pick, push, pull, fetch, clean, restore, rm, mv, config, apply, am`. Never create PRs or edit `.gitignore`. Read-only allowed: `git status, git diff, git diff --name-only, git log, git show, git ls-files, git blame`. Rollback happens ONLY via `.agents/workspace/<slug>/snapshots/`.
- **G2 — LEAN WORKSPACE:** All artifacts live in `.agents/workspace/<slug>/`: `state.json`, `blueprint.md`, `audit-report.md`, `protected-fixes.md`, `snapshots/` (`pre-implementation/`, `pre-refactor/`, `refactor-steps/`).
- **G3 — SCOPE:** Edit only files belonging to the feature. Every code-writing agent appends touched files to `feature_files` in `state.json` as `{path, kind: source|test|asset|l10n|config|native, by}`. Allowed edits outside `lib/features/<feature>/`: `lib/core/di/dependency_injection.dart`, `lib/core/routing/routes.dart`, `lib/core/routing/app_routers.dart`, ARB l10n files, `.env.example`, pre-approved entries in `android/app/src/main/AndroidManifest.xml` and `ios/Runner/Info.plist`, and exact paths listed in `approved_shared_files` in `state.json` (approved at the Human Gate).
- **G4 — CONVENTIONS FIRST (single source of truth):** Read `.agents/CONVENTIONS.md` before writing code — but ONLY the sections relevant to your task, and keep that file ≤ 100 lines (owners must trim it; it must never become a second policy dump). Match Clean Architecture (`Data -> Logic/Cubit -> UI`), Dart 3 `sealed class` states, `GetIt`, `AppUserFriendlyErrorMapper`, design tokens (`ColorsManager`, `AppTextStyles`, `flutter_screenutil`), and `.env` handling. Never add packages not approved in `blueprint.md`. Do not duplicate conventions into agent prompts — the file OR the prompt, never both.
- **G5 — QUALITY GATES:** Every agent that writes Dart code MUST run `dart format <files>` and `flutter analyze <files>` with zero new warnings/errors (clean runs print almost nothing — never paste their output into responses). Exception: `verifier` formats/analyzes only the test files it writes — `lib/` analysis is owned by implementers and by `final-qa.sh`.
- **G6 — NO GUESSING:** Missing requirements must be asked via the Orchestrator/Human or logged as explicit Assumptions in `blueprint.md`.
- **G7 — COMPACT HANDOFFS:** Do NOT create separate handoff JSON files per step. Instead, return a single compact JSON block at the end of your response AND update `state.json` (when in Write Scope):
  `{"agent":"<name>","status":"success|blocked|failed|needs_human","summary":"<=80 words","files_changed":[],"commands":[{"cmd":"","res":"pass|fail"}],"findings_count":{"blocker":0,"high":0,"minor":0},"codegen":"ran|pending|none","usage":{"in":0,"out":0},"next":"<agent|human>"}`
  - `codegen`: omit unless you added generated annotations this pass (`ran` = you executed build_runner; `pending` = orchestrator must run it).
  - `usage`: your token counts for this pass when the platform exposes them; omit the field entirely if unmeasurable (G10).
- **G8 — LOOP LIMITS:** Max 3 iterations per fix/rollback loop. On iteration 3 failure, stop and return `needs_human`.
- **G9 — LANGUAGE:** Code, technical terms, and workspace artifacts in English. All messages to the human in natural Egyptian Arabic.
- **G10 — HONEST REPORTING:** Never fabricate command outputs or metrics. If unmeasurable, write `NOT MEASURED` + reason. Never skip, delete, or weaken tests to force a pass.
- **G11 — SAFE & QUIET COMMANDS:** No destructive commands (`rm -rf`) outside `.agents/workspace/`. No `flutter pub upgrade`. Avoid noisy terminal dumps: read `pubspec.yaml` directly instead of `flutter pub deps`, and run tests ONLY via `.agents/scripts/run-tests.sh` (slim output). Prefer `grep` + `offset`/`limit` reads over dumping whole files.
- **G12 — CODEGEN BOUNDARY:** Never run `build_runner` "just in case". Only (a) the agent that JUST added generated annotations in the same pass, (b) `fixer-refactor` Fix Mode when a fix altered generated models, (c) `orchestrator` when a handoff reports `codegen: "pending"` — and (d) the single controlled golden rebaseline via `run-tests.sh --golden-update` (orchestrator, Path B, only when `golden_rebaseline: true`).
- **G13 — SLIM OUTPUTS (token discipline):**
  - Test runs → `.agents/scripts/run-tests.sh` only (prints failures + summary; full log goes to a temp file).
  - Never echo file contents, code blocks, formatter/analyzer output, or command logs into responses. Code goes to disk via `write_file`; responses carry the G7 JSON + ≤ 5 line summary.
  - `blueprint.md` ≤ 120 lines (mini blueprint ≤ 20); `audit-report.md` ≈ 80 lines (exceptions only).
  - Files > 300 lines: `grep` for symbols first, read only the relevant regions.
- **G14 — USAGE TELEMETRY:** Record `usage` (`in`/`out` tokens) in every G7 handoff when the platform exposes it; the orchestrator aggregates per-stage totals into `state.json` at Done. Unmeasurable → omit (never invent numbers).
- **G15 — MODEL ROUTING:** Follow the tier declared in each agent's Mission:
  | Tier | Agents |
  |------|--------|
  | Strongest (inherit) | `orchestrator`, `spec-architect`, `verifier` |
  | Mid-tier | `logic-builder`, `ui-implementer`, `feature-implementer`, `fixer-refactor` Fix Mode |
  | Cheapest | `fixer-refactor` Refactor/Rollback Modes |
  If your platform only supports `model: "inherit"`, set the frontmatter accordingly and note the intended tier in your handoff's `summary` header comment — do not block on this.
