# Flutter Agents Workflow

A multi-agent workflow for implementing Flutter features using Clean Architecture (Data / Domain / State / UI), Cubit + GetIt, and test-driven verification. Each agent is a Markdown prompt definition (`v2`). The repo is a template meant to be copied into a target Flutter project's `.agents/` folder.

## Repository Structure

```
.
├── README.md
├── GLOBAL_POLICIES.md        # Shared rules G1–G15 every agent must obey
├── CONVENTIONS.example.md    # Starter <=100-line project conventions template (copy to .agents/CONVENTIONS.md)
├── agents/
│   ├── orchestrator.md
│   ├── spec-architect.md
│   ├── logic-builder.md
│   ├── ui-implementer.md
│   ├── feature-implementer.md
│   ├── verifier.md
│   └── fixer-refactor.md
├── scripts/
│   ├── install.sh            # One-command setup script for a target Flutter project
│   ├── run-tests.sh          # Slim flutter test & profile-mode perf runner (failures/metrics + summary only)
│   └── final-qa.sh           # Zero-token deterministic final QA gate
└── test_driver/
    └── perf_driver.example.dart # Profile-mode integration_test driver template (copy to test_driver/perf_driver.dart)
```

## Quick Setup in a Flutter Project

1. Copy or clone this repo into your Flutter project's `.agents/` directory (or run `install.sh` directly from an external clone).
2. Run the setup script from your Flutter project root:
   ```bash
   bash .agents/scripts/install.sh
   ```
   This automatically:
   - Creates `.agents/CONVENTIONS.md` from `CONVENTIONS.example.md` (if not already present).
   - Creates `test_driver/perf_driver.dart` at the project root from `test_driver/perf_driver.example.dart` (if not already present).
   - Makes all `.agents/scripts/*.sh` executable and creates `.agents/workspace/`.
3. Customize `.agents/CONVENTIONS.md` (keep it ≤ 100 lines per `G4`) to match your project's design tokens and error mapper.

## Agents

| Agent | Role |
|-------|------|
| `agents/orchestrator.md` | Central coordinator: sizes tasks (Trivial / Standard / Large), routes Path A (greenfield) or Path B (existing screen), manages `state.json`, human gates, codegen, golden rebaselines, `runtime_perf` toggle, and final QA. |
| `agents/spec-architect.md` | Interrogates requirements, inspects existing code (Path B), designs the Clean Architecture solution, and writes a concise `blueprint.md` (max 120 lines). Standard/Large only. |
| `agents/logic-builder.md` | Implements Data layer (models, datasources, repositories) and Domain/State layer (sealed Cubit states, Cubit, GetIt DI); runs `build_runner` when needed. |
| `agents/ui-implementer.md` | Creates the seeded baseline golden (Path B), then builds greenfield UI (Path A) or surgical binding with zero visual drift (Path B). |
| `agents/feature-implementer.md` | Single-pass agent for Trivial tasks: data/logic/DI + UI binding + baseline golden in one context. |
| `agents/verifier.md` | Writes AC/EC-tagged tests (plus optional profile-mode runtime perf tests) and runs a unified QA / Security / Performance / Code Review audit. |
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
- Conventions come from the target project's `.agents/CONVENTIONS.md` (see `CONVENTIONS.example.md`); every Dart-writing agent runs `dart format` + `flutter analyze`.
- Loop limits (max 3 fix/rollback iterations), honest reporting, token-lean outputs, and strict `build_runner` boundaries.

## Scripts

- `scripts/install.sh` — initializes `.agents/CONVENTIONS.md`, `test_driver/perf_driver.dart`, `.agents/workspace/`, and script permissions in a Flutter project.
- `scripts/run-tests.sh` — runs `flutter test` and prints only failures + summary, saving the full log to a temp file. Supports `--coverage`, `--tag`, `--golden-update`, `--perf` (profile-mode `flutter drive` frame profiling with graceful skip if no device is connected), `--log`.
- `scripts/final-qa.sh <feature-slug>` — deterministic final gate: test/golden SHA256 parity, `dart format`, `flutter analyze`, `flutter test`, ≥ 80% line coverage on the feature, AC/EC traceability, and hybrid content+path file size limits.

## Notes

- Agents inherit the host model and workspace (`model: inherit`, `workspace: inherit`).
- These files are agent definitions and expect the project conventions, scripts, and workspace layout described inside each file.
