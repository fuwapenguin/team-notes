---
name: flutter-clean-architecture
description: Clean Architecture layer contract for Team Notes (Flutter + Riverpod + Freezed + Firebase) - the strict Widget -> Controller -> Service -> Repository flow, what each layer may import and call, naming, named-parameter signatures, folder layout and the new-feature workflow. Use when creating a feature, adding a data source, deciding where a piece of code belongs, moving code between layers, or reviewing a change for layer violations.
---

# Flutter Clean Architecture

```
Widget  ->  Controller  ->  Service  ->  Repository  ->  Firebase / API
 (UI)       (Riverpod)    (business       (one data
                           logic)          source)
```

**Never skip a layer.** A widget calling a service, or a controller calling a repository, is a
rejected change: an architectural violation, not a style preference. Dependencies point inward:
presentation and data depend on domain; domain depends on nothing.

**Verify before you describe.** Open the real `lib/` tree first. Folder names, class prefixes and
the DI style differ per repo; this skill gives the contract, the repo gives the spelling. Where the
codebase has known violations, say so and mark them; never describe the target shape as if it
already exists.

## The layers

### Presentation (`lib/presentation/`)

| Folder | Purpose |
|---|---|
| `screens/<feature>/` | Page-level layouts plus their **co-located** controllers |
| `widgets/` | Reusable UI components (the project's own button, text field, scaffold, ...) |
| `routing/` | GoRouter configuration and route names |
| `styling/` | Theme, colors, spacing, radius, elevation, typography |
| `helpers/` | Presentation-only helpers (exception-to-message translation, conditional-import helpers) |
| `hooks/` | Shared `use*` hooks, one per file (only in repos that use `flutter_hooks`) |

- **Widgets** render. They reach state only through a controller.
- **Controllers** are Riverpod notifiers that hold UI state and call services. They live **in the
  same folder as the screen or widget they serve**, named `[Name]Controller` in
  `[name]_controller.dart`. There is no shared `controllers/` folder.
- Every screen and every complex widget has a controller. Business logic inline in `build()` is
  the violation this rule exists to catch.
- `styling/` is shared by all of presentation and imports nothing from screens or widgets.
- `routing/` may import any screen; it is the only cross-screen dependency allowed.
- Presentation files never import `cloud_firestore`, `firebase_auth`, `cloud_functions`,
  `firebase_storage`, `firebase_messaging` or a repository class.

See the `riverpod-development` skill for controller and provider details.

### Domain (`lib/domain/`)

| Content | Purpose |
|---|---|
| Entities | Freezed models with business meaning (see `freezed-models`) |
| Repository interfaces | Abstract classes describing data operations |
| Exceptions | Typed, project-specific exception classes |
| Constants | Source-agnostic constants: collection names, function names, error codes, storage paths, asset paths (see `constants-management`) |

- Plain Dart. Imports nothing from `lib/data/` or `lib/presentation/`, no Firebase package, and no
  Flutter beyond `package:flutter/foundation.dart` (for `@immutable`, `debugPrint`). Never
  `material.dart` or `widgets.dart`.
- Repos organise domain either by feature (`domain/<feature>/<entity>.dart` +
  `<feature>_repository.dart`) or by kind (`domain/entities/`, `domain/repository_interfaces/`).
  Follow the one the repo already uses. If a repo has two historical conventions, put new files in
  the documented one and do not start a third.
- Plain helper types that need no serialisation or `copyWith` (for example a paginated result
  with `items`, `hasMore`, `cursor`) may be plain Dart classes instead of Freezed.

### Data (`lib/data/`)

| Folder | Purpose |
|---|---|
| `services/<feature>/` | Business logic orchestrating one or more repositories |
| `repositories/<source>/` | Implementations of domain interfaces, grouped by data source (`firebase_firestore/`, `firebase_functions/`, `firebase_storage/`, `firebase_messaging/`, `shared_preferences/`, ...) |
| `helpers/` | Data-layer utilities: Firebase error mapping, timestamp converters |
| `firebase/` | Generated per-flavor Firebase options (see `flutter-flavors`) |

- **Repositories** implement a domain interface and wrap **exactly one** low-level source. They are
  the **only** code allowed to touch a Firebase SDK. They catch data-source exceptions and throw
  domain exceptions. They hold no business logic.
- **Services** combine repositories, apply business rules and decide the order of operations.
  "An item in status X cannot be edited" belongs in the service, where it is testable without a
  fake Firestore.
- When an external system is the source of truth for some data, a repository may **cache** a read
  from it (with a TTL), but Firestore never becomes the authority for that data.

### Generated and entry-point files

- `lib/localization/` (or wherever `l10n.yaml` points) is generated by `flutter gen-l10n` from
  `.arb` files. It is not a layer and imports nothing from domain, data or presentation.
- Flavor entry points (`main_<flavor>.dart`, `flavor_config.dart`) are the only files outside the
  layers that reach into everything. See `flutter-flavors`.

## Layer-crossing rules

| From | May call | May NOT call |
|---|---|---|
| Widget | Controller (`ref.watch` / `ref.read`) | Service, Repository, Firebase |
| Controller | Service (`ref.read(xServiceProvider)`) | Repository, Firebase |
| Service | Repository (via its provider or constructor) | Firebase directly, presentation code |
| Repository | Firebase / API (one source) | Service, Controller, Widget |
| Domain | other domain files | data, presentation, Firebase, Flutter UI |

**Read-only data-layer providers.** A widget sometimes needs a read-only stream or value that is
declared next to a service or repository (a catalog stream, for example). Do not import the data
file from the widget and do not move the definition. Re-export it from a co-located presentation
file and import that:

```dart
// lib/presentation/screens/<feature>/<feature>_providers.dart
export 'package:team_notes/data/repositories/firebase_firestore/firebase_firestore_plan_repository.dart'
    show plansProvider;
```

| Situation | Fix |
|---|---|
| Widget reads a stream / value provider declared in a data file | Re-export it from a presentation file |
| Widget calls a **mutating** service method | Extract a thin controller |
| Widget reads a foundational provider used in many files (active user, active scope) | Leave it; move the logic that consumes it into a controller method |

**Device-local key-value store.** The default is no exception: shared preferences go through a
service like everything else. A repo may document one sanctioned exception for a device-local
key-value store with no business logic; if it does, that exception is listed in the repo's own
docs and never extends to Firestore, Storage or Functions repositories.

## Where does X go?

- Talks to exactly one data source -> **repository**.
- Combines sources, applies a rule, or decides order of operations -> **service**.
- Holds UI state, reacts to user input, calls a service -> **controller**.
- Pure value with behaviour, serialisable -> **domain entity**.
- Renders -> **widget / screen**.

## Naming

| Type | Pattern | Example |
|---|---|---|
| Controller | `[Name]Controller`, co-located | `TaskEditController` |
| Service | `[Name]Service`, with the repo's class prefix if it has one | `TaskService` |
| Repository interface (domain) | `[Name]Repository` | `TaskRepository` |
| Repository implementation (data) | `Firebase<Source><Name>Repository` | `FirebaseFirestoreTasksRepository` |
| Entity | no suffix | `Task` |
| Exception | `[Name]Exception` | `TaskNotFoundException` |

Many repos prefix their own classes (services, widgets, router, theme) with a short project prefix.
Check the existing files and reuse the prefix; do not invent one.

## Function signatures: named parameters with `required`

Every function, method, constructor and interface signature takes named parameters.

```dart
// Wrong
Future<Task?> getTask(String taskId);

// Right
Future<Task?> getTask({required String taskId});
```

Allowed positional:
- Framework overrides: `Widget build(BuildContext context)`.
- Single-argument factories: `fromJson(Map<String, dynamic> json)`.
- A service that takes Riverpod's `Ref` as its only constructor argument (`TaskService(this._ref)`),
  where the repo already uses that DI style.

Older signatures that predate the rule are the exception list, not the pattern: convert a
signature when you touch it.

## Service dependency injection

Two styles exist across repos. Follow the one the repo uses; for a new repo prefer constructor
injection.

```dart
// Constructor injection (preferred: testable without a ProviderContainer)
@Riverpod(keepAlive: true)
TaskService taskService(Ref ref) =>
    TaskService(taskRepository: ref.watch(taskRepositoryProvider));

class TaskService {
  TaskService({required TaskRepository taskRepository}) : _taskRepository = taskRepository;
  final TaskRepository _taskRepository;
}

// Ref-holding service (reads repositories lazily)
@Riverpod(keepAlive: true)
TaskService taskService(Ref ref) => TaskService(ref);

class TaskService {
  TaskService(this._ref);
  final Ref _ref;
  Future<Task?> getTask({required String taskId}) =>
      _ref.read(taskRepositoryProvider).getTask(taskId: taskId);
}
```

Repository providers return the **abstract interface** type, not the concrete class, so services
depend on the contract and tests can override it with a fake.

## Exceptions across layers

- **Repositories** catch the raw framework error **of the right type** and throw a domain exception,
  usually via the repo's Firebase error-mapping helper. Firestore throws `FirebaseException`,
  Functions throws `FirebaseFunctionsException`, Auth throws `FirebaseAuthException`. Catching
  `FirebaseAuthException` around a Firestore write lets permission errors fall through untyped; if
  you find that pattern, flag it rather than copy it. Log with `debugPrint` plus the stack trace.
- **Services** propagate. They catch only when there is a meaningful recovery.
- **Controllers** let `AsyncValue.guard` capture the error; the UI maps the domain exception to a
  localised message via `context.loc`.
- **Raw exceptions never reach the UI.** See `error-handling`.

## Cross-platform: no `dart:io` in shared code

If the app ships to the web, `dart:io` in shared logic or UI breaks the web build, and the
**import alone** does it; a `kIsWeb` guard around the usage does not help. Use `Uint8List` for
bytes, `XFile` for picked files, and the conditional-import pattern
(`x_helper.dart` + `x_helper_stub.dart` + `x_helper_web.dart`) for platform-divergent behaviour.
See `cross-platform-files`.

## Workflow for a new feature

1. **Entity** in domain: Freezed, with `fromJson`.
2. **Repository interface** in domain: abstract class, named parameters.
3. **Repository implementation** under `lib/data/repositories/<source>/`: collection and function
   names from constants, never hardcoded; data-source exceptions mapped to domain exceptions;
   exposed as a `@Riverpod(keepAlive: true)` provider returning the interface.
4. **Service** under `lib/data/services/<feature>/`, orchestrating one or more repositories.
5. **Controller** co-located with the UI it serves, `[Name]Controller`.
6. **Widget / screen** consuming the controller; add the route in `routing/`.
7. **Localization**: every user-facing string in all of en, nl, then `flutter gen-l10n`.
8. **Exception mapping**: domain exception -> translation helper -> ARB string.
9. **Codegen**: `dart run build_runner build --delete-conflicting-outputs` (full build; never
   `--build-filter`, see `riverpod-development`). Prefix with `fvm` if the repo uses it. Follow
   the repo's existing choice on whether generated `.g.dart` / `.freezed.dart` files are committed.
10. **Tests**: the happy path and at least one failure branch.

Steps 7 to 10 are not optional follow-ups. A feature missing any of them is unfinished.

## Reference layout

```
lib/
├── main_<flavor>.dart            # one per flavor in none (single emulator build)
├── flavor_config.dart
├── domain/                       # pure Dart
│   ├── <feature>/
│   │   ├── <entity>.dart         # Freezed entity
│   │   └── <feature>_repository.dart   # abstract interface
│   ├── constants/                # collection, function, error, storage, asset constants
│   └── exceptions/               # <feature>_exceptions.dart
├── data/                         # depends on domain, never on presentation
│   ├── services/<feature>/
│   ├── repositories/<source>/
│   ├── helpers/                  # firebase error mapping, timestamp converter
│   └── firebase/                 # generated per-flavor options
├── presentation/
│   ├── screens/<feature>/
│   │   ├── <feature>_screen.dart
│   │   └── <feature>_controller.dart   # co-located
│   ├── widgets/
│   ├── helpers/
│   ├── hooks/
│   ├── styling/
│   └── routing/
└── localization/                 # generated from .arb, not a layer
```

## Violations to flag in review

1. A Firebase SDK (`FirebaseFirestore.instance`, `FirebaseAuth.instance`, `FirebaseStorage.instance`,
   `FirebaseFunctions.instanceFor`) or its package import outside `lib/data/repositories/`.
   Quick check: grep `lib/data/services`, `lib/presentation` and `lib/domain` for them.
2. A controller calling a repository provider directly.
3. A widget calling a service or repository directly.
4. A domain file importing from `data/`, `presentation/`, Firebase or Flutter UI.
5. A controller in a different folder than its screen or widget.
6. A repository orchestrating more than one source, or holding business rules.
7. Positional parameters on a new signature.
8. Hardcoded collection names, function names, storage paths or asset paths.
9. A raw framework exception reaching the UI, or a catch of the wrong exception type.
10. `dart:io` imported in shared code of a web-targeting app.
11. A new feature missing localization, exception mapping, codegen or tests.

A demo or prototype is no excuse to skip layers; a believable codebase is part of the product.

## Checklist

- [ ] Presentation imports no SDK and no repository.
- [ ] Controller co-located, `[Name]Controller`, calls a service.
- [ ] Service orchestrates; each repository wraps one source and returns domain types.
- [ ] Domain imports only `foundation.dart` and other domain files.
- [ ] Named parameters with `required` on every new signature.
- [ ] Constants instead of hardcoded names; exceptions mapped to domain types.
- [ ] Localization, codegen and tests done.

## Related

- [examples.md](examples.md): a full feature walkthrough, entity to widget.
- `riverpod-development`: providers, lifetimes, controllers, async guards.
- `freezed-models`, `error-handling`, `constants-management`, `localization`, `flutter-flavors`,
  `cross-platform-files`, `unit-testing`.
