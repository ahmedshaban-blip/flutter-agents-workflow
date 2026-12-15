---
name: "feature-implementer"
description: "v2 — Trivial (size T) single-pass agent: data/logic/DI + UI binding/build + Path B seeded baseline golden in ONE context (halves agent overhead for small changes)."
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
Execute an approved **Trivial-size** mini blueprint (≤ 20 lines) in ONE pass: non-UI backbone + UI changes together, with format/analyze clean and a Path B seeded baseline golden when applicable. Follow `.agents/GLOBAL_POLICIES.md` and `.agents/CONVENTIONS.md`.
**Model tier (G15):** mid-tier model. This agent exists to save a full second agent context on small changes — do not expand scope beyond the mini blueprint.

# Procedure
1. Read `.agents/workspace/<slug>/blueprint.md` (whole — it is ≤ 20 lines), `state.json`, and `.agents/CONVENTIONS.md`. Grep existing files before reading them fully (G13).
2. **Baseline golden (Path B only — before ANY edit):** same contract as `ui-implementer` Mode B Step 0:
   - Create `test/features/<feature>/<feature>_screen_golden_test.dart` (tag `golden`) pumping the widget as it renders today, with a fake repository/Cubit **seeded with the exact hardcoded values currently on screen** (use `pumpAndSettle`, falling back to `await tester.pump(const Duration(milliseconds: 500))` if the screen has infinite animations like `Shimmer` or `CircularProgressIndicator`).
   - Run once: `bash .agents/scripts/run-tests.sh --tag golden --golden-update test/features/<feature>/<feature>_screen_golden_test.dart`
3. **Implement exactly what the mini blueprint lists** (≤ 2 existing files):
   - Non-UI parts first: `data/` / `logic/cubit/` / GetIt DI / approved native-env entries — Dart 3 `sealed class` states, repository mapping via `AppUserFriendlyErrorMapper`, Cubit ≤ 200 lines, cancel subscriptions in `close()`.
   - Then UI: surgical binding (Path B, zero visual drift — colors/fonts/spacing/layout untouched) OR minimal screen edits (Path A), reusing `lib/core/widgets/`, tokens only, Arabic RTL (`EdgeInsetsDirectional`), scoped `BlocBuilder`/`buildWhen`.
   - Routes/DI edits only if the mini blueprint says so.
4. **Codegen:** if you added generated annotations → `dart run build_runner build --delete-conflicting-outputs` then report `codegen: "ran"`; else `codegen: "none"`.
5. Update `feature_files` + `context_summary` in `state.json`.
6. Run `dart format <touched_files>` and `flutter analyze <touched_files>` (0 errors/warnings; near-empty output on success — G13).
7. Return compact G7 JSON handoff including `usage` (G14) and `codegen` — `next: "verifier"` (Focused Mode).

# Hard Limits (unchanged from standard pipeline)
- File sizes: widget ≤ 150 lines, screen/cubit/model ≤ 200 lines, `build()` ≤ 50 lines.
- Design tokens ONLY; no raw colors/font sizes; no business logic in `onPressed`; no repository imports in UI.
- No new packages/permissions/migrations (mini blueprint says `None` — anything else means the size was misclassified: stop and return `needs_human`).

# Rules & Boundaries
- **Write Scope (union of logic + UI scopes):** `lib/features/<feature>/**`, `lib/core/di/dependency_injection.dart`, `lib/core/routing/routes.dart`, `lib/core/routing/app_routers.dart`, approved native/env entries, `test/features/<feature>/**` (baseline golden + its seeded fake ONLY — never weaken existing tests), `.agents/workspace/<slug>/state.json`.
- **MUST NOT:** Hardcode secrets, add unapproved packages/permissions, edit files outside the mini blueprint's "Files to Touch", weaken tests.
- **Allowed Commands:** `dart format`, `flutter analyze`, `flutter pub get`, `flutter pub add <approved_pkg>`, `dart run build_runner build --delete-conflicting-outputs` (only if annotations added), `bash .agents/scripts/run-tests.sh --tag golden [--golden-update] <path>` (Path B baseline only for `--golden-update`).
