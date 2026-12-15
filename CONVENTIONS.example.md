# Project Conventions (Template — Keep <= 100 Lines per G4)

Copy this file to `.agents/CONVENTIONS.md` in your target Flutter project and adapt it to match your codebase.

## 1. Architecture & Folder Layout
- **Pattern:** Feature-Based Clean Architecture under `lib/features/<feature>/`:
  - `data/models/` (immutable DTOs with `fromJson` / `toJson`, `const` constructors, `final` fields)
  - `data/datasources/` (remote/local data sources using Dio / Supabase / SecureStorage)
  - `data/repos/` (repository interface + implementation; optional if project uses `Cubit -> DataSource` directly)
  - `logic/cubit/` (`<feature>_cubit.dart` + `<feature>_state.dart` using Dart 3 `sealed class`)
  - `ui/screens/` and `ui/widgets/` (pure presentation; zero repository/datasource imports)
- **Dependency Injection:** `GetIt` in `lib/core/di/dependency_injection.dart` (`registerLazySingleton` for repos/services, `registerFactory` for Cubits).
- **Routing:** Named constants in `lib/core/routing/routes.dart` and route builders in `lib/core/routing/app_routers.dart`.

## 2. State Management & Error Handling
- **States:** Use Dart 3 `sealed class <Feature>State` with `final class` variants (`Initial`, `Loading`, `Success`, `Error`, plus `Empty`/`Offline` when applicable).
- **Lifecycle:** Cancel all `StreamSubscription`s and `Timer`s inside `Cubit.close()`; guard `emit()` with `if (!isClosed)`.
- **Errors:** Catch all data-layer exceptions and map them via `AppUserFriendlyErrorMapper` to localized user-facing `AppError` messages. Never leak raw exceptions or stack traces to UI.

## 3. UI, Design Tokens & Localization
- **Tokens Only:** Use `ColorsManager`, `AppTextStyles`, `AppSpacing`, `AppRadius`, and `flutter_screenutil` (`.w`, `.h`, `.r`, `.sp`). Never hardcode `Color(0x...)` or literal font sizes.
- **Shared Widgets:** Reuse components in `lib/core/widgets/` (`AppTextButton`, `AppTextFormField`, `AppHeader`, `AppLoadingIndicator`, `AppErrorView`) before creating new ones.
- **Arabic RTL & A11y:** Use `EdgeInsetsDirectional` / `AlignmentDirectional` instead of `Left`/`Right`; ensure interactive tap targets are at least `48x48 dp`.
- **Performance:** Scope `BlocBuilder`/`BlocConsumer` with `buildWhen`; use `ListView.builder` or `SliverList` for dynamic lists; prefer `const` constructors; dispose `TextEditingController`s and `ScrollController`s.

## 4. Security & Environment
- Never commit API keys, tokens, or secrets; store runtime secrets in `.env` (document keys in `.env.example`) and sensitive user tokens in `flutter_secure_storage`.
- Enforce HTTPS for all network endpoints and avoid logging PII.

## 5. Testing & Runtime Performance Conventions
- Mirror `lib/features/<feature>/` under `test/features/<feature>/`.
- Prefix every `test()` and `testWidgets()` description with `[AC-NN]` or `[EC-NN]` matching `blueprint.md`.
- Tag golden tests with `tags: 'golden'`.
- For profile-mode runtime performance tests (`runtime_perf: true`), copy `test_driver/perf_driver.example.dart` to `test_driver/perf_driver.dart` and place tests at `integration_test/features/<feature>/<feature>_perf_test.dart` (targets: `avg_frame_build_ms <= 10ms`, `p99_frame_build_ms <= 16ms`).
