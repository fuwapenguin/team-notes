# Team Notes App - Project Configuration

The Flutter app of Team Notes. The backend lives in `../backend`; shared docs are in `../../docs`. The repo-wide discipline is in [`../../CLAUDE.md`](../../CLAUDE.md).

## No shortcuts — production-ready or stop
If the robust solution is out of scope, stop and ask. Forbidden without explicit approval:
- `TODO` / `FIXME` / placeholder return values in production code.
- Empty `catch` blocks. Every catch logs with `debugPrint` and rethrows a typed exception or maps to a localized message.
- Unawaited futures without a reason.
- Async UI without loading, empty and error states.
- New code paths without tests for the happy path and at least one failure or boundary branch.
- A user-facing string missing from `app_en.arb` or `app_nl.arb`.
- Weakening a check or validation to make a test pass.

## Completeness checklist — before ending a turn that touched code
- [ ] `dart analyze --fatal-infos` clean, run unscoped (`flutter analyze` and `dart analyze <path>` drop riverpod_lint findings).
- [ ] `flutter test` green.
- [ ] New async boundaries have error handling and loading / empty / error states.
- [ ] New strings in both arb files, used via `context.loc`, `flutter gen-l10n` re-run.
- [ ] New `DateTime` fields on Freezed models use `@TimestampConverter()` / `@NullableTimestampConverter()`.
- [ ] Generated code (`build_runner`, `gen-l10n`) regenerated and committed with the source.

State which items applied and which passed.

## "Run the sub agents" means all of them — never a subset
Dispatch in parallel, in one message, scoped to the same change:
1. `code-reviewer` — conventions in this file, layering, `Tn*` widgets, named parameters, constants, converters, localization.
2. `bug-hunter` — async gaps, races, leaks, Firestore query traps, GoRouter edges.
3. `security` — callable use, auth state, secrets, personal data in logs.
4. `data-architect` (review mode) — only when a data path changed (`DATA_PATHS` in `.claude/library.lock.json`).

Re-run them after applying their fixes and ask for a CLOSED / still-open verdict per finding. Treat their output as claims: verify each finding in the code before acting on it.

## Architecture Overview
- **Backend:** Firestore and Cloud Functions in `../backend`, called through repositories only. Emulators: Auth 9099, Firestore 8080, Functions 5001.
- **State management:** Riverpod with code generation. `@riverpod` / `@Riverpod(keepAlive: true)`. Controllers are `[Feature]Controller` classes (`Notifier` / `AsyncNotifier`).
- **Widget-local state:** `flutter_hooks` via `hooks_riverpod` (`HookConsumerWidget`).
- **Routing:** GoRouter in `lib/presentation/routing`.
- **Loaders:** the in-house `TnSkeleton` / loading widgets; no third-party shimmer package.

## UI Standards
Details live in [`.claude/rules/ui.md`](.claude/rules/ui.md) and the `ui-components` / `styling-theming` skills. The non-negotiables:
- Never use a raw Material widget where a `Tn*` wrapper exists (`TnButton`, `TnTextField`, `TnDialog`, `TnCard`, …), except inside the wrapper itself.
- Never hardcode a design value: spacing, radius, elevation, colour, typography and motion come from their tokens (`SpacingStyles`, `RadiusStyles`, `ElevationStyles`, `context.color`, `context.textStyle`, `MotionDurations`).
- Never hardcode user-facing text: `context.loc`, entries in `app_en.arb` and `app_nl.arb`.
  - One deliberate exception: `FlavorConfig.appTitle` (`MaterialApp.title`) stays per flavor in `lib/flavor_config.dart`, because it must equal the Android launcher label; screens use the arb `appTitle`.
- Never write a `StatefulWidget`: `ConsumerWidget` / `StatelessWidget`, or `HookConsumerWidget` / `HookWidget` for local state.
- `IconButton` is allowed unwrapped and always has a `tooltip:`.

## Clean Architecture
Strict flow: **Widget → Controller → Service → Repository** (ADR 0007).
- Controllers talk to services, never to repositories, and sit next to the screen they serve.
- Repository interfaces live in `lib/domain/repository_interfaces`, implementations in `lib/data/repositories/<kind>`. Entities are Freezed classes in `lib/domain/<entity>`.

## Coding Standards
- **Naming:** `snake_case` files, `PascalCase` classes. Suffixes `[Name]Controller`, `[Name]Service`, `[Name]Repository`.
- **Named parameters with `required`**, always. Exceptions: framework overrides (`build(BuildContext context)`) and single-parameter factories (`fromJson`).
- **Trailing commas** on parameters, arguments and collection literals.
- **Format:** `dart format` after every change; page width 160 (`analysis_options.yaml`).
- **Generated files:** always the full `dart run build_runner build --delete-conflicting-outputs`. Never `--build-filter` (a hook blocks it).
- **Serialization:** enum values, collection and field names are camelCase (ADR 0008).
- **DateTime fields:** `@TimestampConverter()` / `@NullableTimestampConverter()` from `lib/data/helpers/timestamp_converter.dart` (ADR 0009).
- **No hardcoded identifiers:** collections via `DatabaseConstants`, functions via `BackendFunctions`, error codes via `BackendErrors`.
- **Comments:** none by default. Only a short line for a non-obvious why. Never mention a task, phase, PR or caller.

## Development Workflow
1. **Entity:** Freezed model in `lib/domain/<entity>`.
2. **Repository:** interface in `lib/domain/repository_interfaces`, implementation in `lib/data/repositories/<kind>`. Every `catch` calls `debugPrint('Error in [MethodName]: $e\n$stackTrace');` before throwing a typed exception, and may report through the injected `ErrorReportingService` (default `ErrorReportingService.noop()`).
3. **Service** in `lib/data/services/<area>`.
4. **Controller** next to the screen.
5. **UI** consuming the controller.

## Skills
Specialised knowledge lives in `.claude/skills/` and is listed in every session. Read the relevant skill before changing related architecture, especially `privacy-and-compliance` before touching personal data, deletion or logging.

## Automation
- **Hooks** (`.claude/hooks/`, wired in `.claude/settings.json`) run automatically: protect secrets and prod actions, block `--build-filter` and work-context comments, format Dart after edits, run the analyzer at the end of a turn, require a test for a new controller, service, repository or screen, and check arb parity. A blocking hook prints its one-time override sentinel.
- **Path-scoped rules** (`.claude/rules/`) load automatically for the folders they name.
- **Agents** (`.claude/agents/`) and **slash commands** (`.claude/commands/`) are listed in every session.
- The Claude setup comes from a shared library; `.claude/library.lock.json` records the version and the project values.
