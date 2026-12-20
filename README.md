# Web Agents Workflow

A multi-agent workflow for implementing web features in **plain HTML/CSS/JS**, **React (Vite)**, and **Next.js (App Router)** using Clean Architecture (Data / Logic / UI), TypeScript discriminated-union states with a DI composition root, and test-driven verification (Vitest + Testing Library + Playwright). Each agent is a Markdown prompt definition (`v1 — web`). The repo is a template meant to be copied into a target web project's `.agents/` folder.

This is a conversion of the original Flutter workflow (`v2`, see git history at commit `add6f23`). Every role, gate, loop limit, and policy was carried over; only the platform-specific mechanics changed.

## Repository Structure

```
.
├── README.md
├── GLOBAL_POLICIES.md        # Shared rules G1–G15 every agent must obey
├── CONVENTIONS.example.md    # Template conventions (copy to .agents/CONVENTIONS.md)
├── CONVENTIONS.md            # Same content as the template for this repo
├── agents/
│   ├── orchestrator.md
│   ├── spec-architect.md
│   ├── logic-builder.md
│   ├── ui-implementer.md
│   ├── feature-implementer.md
│   ├── verifier.md
│   └── fixer-refactor.md
├── scripts/
│   ├── install.sh            # Copies the workflow into a target project's .agents/
│   ├── run-tests.sh          # Slim Vitest/Playwright runner (failures + summary only)
│   └── final-qa.sh           # Zero-token deterministic final QA gate
└── test_driver/
    ├── perf_helper.example.ts        # Web Vitals + jank harness for --perf
    ├── playwright.config.example.ts  # visual / perf / e2e Playwright projects
    └── vitest.config.example.ts      # Vitest + lcovonly coverage config
```

## Stack Mapping (Flutter → Web)

| Flutter concept (original) | Web equivalent (this workflow) |
|---|---|
| `pubspec.yaml` / `flutter pub add` | `package.json` / `npm install <approved-pkg>` |
| Dart 3 `sealed class` states | TypeScript discriminated unions (`kind`) + `assertNever` |
| Cubit | Framework-free `<feature>-controller.ts` + `use<Feature>` hook (React) |
| GetIt | `src/core/di/dependency_injection.ts` composition root |
| Widgets / Screens | Components (`.tsx`), pages, or HTML + JS view modules |
| ARB l10n | `src/locales/ar.json`, `en.json` |
| Design tokens (`ColorsManager`, `AppTextStyles`, …) | CSS custom properties in `src/core/design/tokens.css` |
| `flutter_screenutil` | `rem`, `clamp()`, and fluid CSS |
| Golden tests (`matchesGoldenFile`) | Playwright visual snapshots (`toHaveScreenshot`, tag `@visual`) |
| `flutter test --coverage` | Vitest + `@vitest/coverage-v8` (`lcovonly` → `coverage/lcov.info`) |
| `dart format` / `flutter analyze` | Prettier / ESLint / `tsc --noEmit` / Stylelint |
| `build_runner` | Project codegen script (`npm run codegen`) when the project defines one |
| `integration_test` + `traceAction` profile perf | Playwright `perf` project + Web Vitals (LCP, INP, CLS, TBT, jank, heap) |
| `AndroidManifest.xml` / `Info.plist` | CSP & security headers, `manifest.webmanifest`, service worker |
| Local DB `onUpgrade` migrations | IndexedDB `onupgradeneeded` or Prisma/Drizzle migrations |
| Routes (`routes.dart`, `app_routers.dart`) | `routes.ts` + `app_routers.tsx` (react) or App Router folders (nextjs) |

## Agents

| Agent | Role |
|-------|------|
| `agents/orchestrator.md` | Central coordinator: detects the stack (`html`/`react`/`nextjs`), sizes tasks (Trivial / Standard / Large), routes Path A (greenfield) or Path B (existing UI), manages `state.json`, human gates, codegen, visual baseline updates, and final QA. |
| `agents/spec-architect.md` | Interrogates requirements, inspects existing code (Path B), designs the Clean Architecture solution, and writes a concise `blueprint.md` (max 120 lines). Standard/Large only. |
| `agents/logic-builder.md` | Implements Data layer (models, datasources, repositories) and Logic layer (discriminated-union states, controller, DI); runs the codegen script when it adds generated code. |
| `agents/ui-implementer.md` | Creates the seeded baseline visual snapshot (Path B), then builds greenfield UI (Path A) or surgical binding with zero visual drift (Path B). |
| `agents/feature-implementer.md` | Single-pass agent for Trivial tasks: data/logic/DI + UI binding + baseline visual snapshot in one context. |
| `agents/verifier.md` | Writes AC/EC-tagged tests and runs a unified QA / Security / Performance / Code Review audit. |
| `agents/fixer-refactor.md` | Fix Mode (surgical TDD bug fixes), Refactor Mode (reversible cleanup), Rollback Mode (snapshot restoration). |

## Workflow

**Trivial tasks**
`orchestrator` → `feature-implementer` → `verifier` (Focused) → `orchestrator` final QA

**Standard / Large tasks**
`orchestrator` → `spec-architect` → `logic-builder` → `ui-implementer` → `verifier` (Full) → `orchestrator` final QA
(`fixer-refactor` is invoked on demand for fixes, refactors, or rollbacks.)

## Global Policies (`GLOBAL_POLICIES.md`)

Shared rules defined once and referenced by all agents:

- No git writes (read-only git commands only); rollbacks use workspace snapshots.
- All artifacts live in `.agents/workspace/<slug>/` and agents report back with a compact JSON handoff.
- Conventions come from the target project's `.agents/CONVENTIONS.md`; every code-writing agent runs Prettier, ESLint, and `tsc --noEmit`.
- Loop limits (max 3 fix/rollback iterations), honest reporting, token-lean outputs, and strict codegen boundaries.

## Scripts

- `scripts/run-tests.sh` — runs Vitest (or Playwright for `e2e/`, `--tag`, `--perf`) and prints only failures + summary, saving the full log to a temp file. Supports `--coverage`, `--tag visual`, `--update-snapshots`, `--perf`, `--log`.
- `scripts/final-qa.sh <feature-slug>` — deterministic final gate: test/snapshot SHA256 parity, Prettier, ESLint + tsc (+ Stylelint for feature CSS), Vitest, ≥ 80% line coverage on `src/features/<slug>/`, visual parity, AC/EC traceability, and file size limits.

At runtime these are expected under a project's `.agents/scripts/` directory.

## Installing into a Web Project

```bash
# from the root of your project (package.json must exist)
bash /path/to/flutter-agents-workflow/scripts/install.sh
```

Then add the dev tooling your stack needs (see `install.sh` output): `typescript`, `@types/node`, `vitest`, `@vitest/coverage-v8`, `@testing-library/react`, `@playwright/test`, `prettier`, `eslint`, and `stylelint` for CSS. `vitest.config.ts` and `playwright.config.ts` are created from the examples in `test_driver/` if missing; make sure the Playwright server runs a production build.

## Notes

- Agents inherit the host model and workspace (`model: inherit`, `workspace: inherit`).
- Visual snapshots are OS/browser sensitive: create and compare baselines on the same OS and browser (e.g., the same CI image).
- Browser performance numbers are only meaningful on a stable machine; without an installed browser the perf step reports `SKIP` and the audit records `NOT MEASURED`.
- These files are agent definitions and expect the project conventions, scripts, and workspace layout described inside each file.
