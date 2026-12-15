# Flutter Agents Workflow

A multi-agent workflow for implementing Flutter features using Clean Architecture (Data / Domain / State / UI), Cubit + GetIt, and test-driven verification. Each agent is a Markdown prompt definition (`v2`).

## Agents

| Agent | Role |
|-------|------|
| `orchestrator.md` | Central coordinator: sizes tasks (Trivial / Standard / Large), routes Path A (greenfield) or Path B (existing screen), manages `state.json`, human gates, codegen, golden rebaselines, and final QA. |
| `spec-architect.md` | Interrogates requirements, inspects existing code (Path B), designs the Clean Architecture solution, and writes a concise `blueprint.md` (max 120 lines). Standard/Large only. |
| `logic-builder.md` | Implements Data layer (models, datasources, repositories) and Domain/State layer (sealed Cubit states, Cubit, GetIt DI); runs `build_runner` when needed. |
| `ui-implementer.md` | Creates the seeded baseline golden (Path B), then builds greenfield UI (Path A) or surgical binding with zero visual drift (Path B). |
| `feature-implementer.md` | Single-pass agent for Trivial tasks: data/logic/DI + UI binding + baseline golden in one context. |
| `verifier.md` | Writes AC/EC-tagged tests and runs a unified QA / Security / Performance / Code Review audit. |
| `fixer-refactor.md` | Fix Mode (surgical TDD bug fixes), Refactor Mode (reversible cleanup), Rollback Mode (snapshot restoration). |

## Workflow

**Trivial tasks**
`orchestrator` → `feature-implementer` → `verifier` (Focused) → `orchestrator` final QA

**Standard / Large tasks**
`orchestrator` → `spec-architect` → `logic-builder` → `ui-implementer` → `verifier` (Full) → `orchestrator` final QA
(`fixer-refactor` is invoked on demand for fixes, refactors, or rollbacks.)

## Notes

- Agents inherit the host model and workspace (`model: inherit`, `workspace: inherit`).
- Test runs go through a slim `run-tests.sh` wrapper; final QA goes through `final-qa.sh`.
- These files are agent definitions and expect the project's supporting scripts and conventions described inside each file.
