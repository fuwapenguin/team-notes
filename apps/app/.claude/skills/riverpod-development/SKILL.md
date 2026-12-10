---
name: riverpod-development
description: Riverpod state management for Team Notes - code-generated providers (riverpod_generator), keepAlive vs auto-dispose, Notifier/AsyncNotifier controllers co-located with their screens, AsyncValue.guard, the post-await disposal guard (ref.mounted on Riverpod 3, a local flag on 2.x), ref.watch/read/listen, hooks for widget-local state, and ProviderContainer testing. Use when adding a provider, controller or notifier, wiring dependency injection, writing async state code, or reviewing Riverpod code.
---

# Riverpod development

All providers are generated from `@riverpod` / `@Riverpod(...)` annotations. Controllers are
notifiers co-located with the screen they serve and they talk to services only (see
`flutter-clean-architecture`).

## Step 0: check the installed version

Open `pubspec.yaml` and `pubspec.lock` before writing any Riverpod code. Several core APIs differ
between major versions, and guidance written for one does not compile on the other.

| Package | Riverpod 3 line (default) | Riverpod 2 line (legacy repos) |
|---|---|---|
| `flutter_riverpod` / `riverpod` | 3.x | 2.x |
| `riverpod_annotation` | 3.x / 4.x | 2.x |
| `riverpod_generator` (dev) | 3.x / 4.x | 2.x |
| `hooks_riverpod` (if used) | same version as `flutter_riverpod` | same version as `flutter_riverpod` |

Bump `hooks_riverpod` and `flutter_riverpod` together; they are released as a pair. Latest on
pub.dev when this skill was written (2026-10-09): `flutter_riverpod` and `hooks_riverpod` 3.4.3,
`riverpod_generator` 4.0.9. Re-check pub.dev before upgrading.

Sections marked **(3.x)** or **(2.x)** apply only to that line. Everything else applies to both.

## Core rules

1. **Code generation only.** `@riverpod` / `@Riverpod(...)`. No hand-written `Provider`,
   `StateProvider`, `StateNotifierProvider` or `ChangeNotifierProvider` in new code. (3.x: these
   legacy types moved to `package:flutter_riverpod/legacy.dart`; an import from there in new code
   is a red flag.)
2. **`part '<file>.g.dart';`** in every provider file.
3. **Regenerate after every annotation change:**
   `dart run build_runner build --delete-conflicting-outputs` (prefix `fvm` if the repo uses it).
   Always the full build. **Never `--build-filter`**: on a cold builder cache it writes only the
   filtered output and deletes every other generated file.
4. **Plain `Ref`** in functional providers: `TaskService taskService(Ref ref)`. Never the
   generated per-provider `FooRef` types: deprecated in `riverpod_generator` 2.6.0 and removed in
   Riverpod 3.
5. **Controllers are co-located** with their screen or widget and named `[Name]Controller`.
6. **Controllers call services**, never repositories or SDKs. Providers expose repositories and
   services, never a raw Firebase SDK object to the UI.
7. **Named parameters with `required`** on controller methods and provider parameters.

## Lifetime: `@riverpod` vs `@Riverpod(keepAlive: true)`

| Provider | Annotation | Why |
|---|---|---|
| Repository | `keepAlive: true` | Stable dependency. Auto-dispose re-creates it on every screen mount; for Firestore that means re-attaching listeners and paying for reads again. |
| Service | `keepAlive: true` | Lives for the session; rebuilding resets caches. |
| Global state: auth user, locale, theme, session | `keepAlive: true` | Must survive navigation. |
| Active scope (selected workspace, tenant, account) | `keepAlive: true` | The selection must survive navigation; providers scoped to it are auto-dispose. |
| Router, navigation bar/rail selected index | `keepAlive: true` | One router; the index must survive route changes. |
| Screen controller | `@riverpod` | Disposes when the screen is popped. |
| Form / dialog controller | `@riverpod` | Short-lived UI state. |
| Scope-dependent data (watches the active scope) | `@riverpod` | Switching scope must not leak old data. |
| Family | `@riverpod` | One instance per argument; auto-dispose prevents leaks when the argument changes. |

Default to auto-dispose. `keepAlive` needs a reason you can name; a `keepAlive` controller holds
stale per-screen state across navigations, and `keepAlive` everywhere bloats memory.

## Provider shapes

| Shape | Use for |
|---|---|
| Function provider returning an object | DI of an immutable instance: repositories, services |
| Function provider returning `Future` / `Stream` | Derived async values, Firestore `snapshots()`, `authStateChanges()` |
| Class `Notifier` (`build()` returns `T`) | Synchronous mutable state (filters, toggles, selected index) |
| Class `AsyncNotifier` (`build()` returns `FutureOr<T>`) | Async state with actions: screen and form controllers |
| Class with `keepAlive` | A mutable app-wide holder (the active scope, a session) |
| Parameters on the function or on `build(...)` | Families |

Function form for an immutable instance; class form for anything that holds state you change
(`state = ...`). A class-form provider for an immutable value, or a function-form provider used as
a mutable holder, is the wrong shape.

Choose the controller's `build()` type by what the screen needs on first render:
- Action-only (no initial data): `FutureOr<void> build() {}`.
- Filled by an action: `FutureOr<T?> build() => null`, set to `T` after the action.
- Loads data: `FutureOr<T> build()` fetches through a service.

Family arguments must have stable `==` / `hashCode`. `ref.watch(p(ids: [1, 2]))` creates a new
instance on every build because two list literals are never equal; use a Freezed type or a
primitive key. `riverpod_lint`'s `provider_parameters` rule catches this.

Concrete code for every shape: [examples.md](examples.md).

## Async actions in a controller

```dart
@riverpod
class TaskEditController extends _$TaskEditController {
  @override
  FutureOr<void> build() {}

  Future<void> save({required Task task}) async {
    final service = ref.read(taskServiceProvider); // 1. capture before the first await
    state = const AsyncLoading();                  // 2. loading
    final result = await AsyncValue.guard(         // 3. guard, never hand-rolled AsyncError
      () => service.updateTask(task: task),
    );
    if (!ref.mounted) return;                      // 4. guard (3.x), then write
    state = result;
  }
}
```

1. Capture every `ref.read(...)` dependency **before** the first `await`.
2. `state = const AsyncLoading();`
3. `await AsyncValue.guard(...)`. Not a bare `try/catch` that sets `AsyncError(e, StackTrace.current)`
   by hand: that loses the real stack trace and drifts between controllers. Existing hand-rolled
   controllers are converted when touched.
4. Check the provider is still alive, then write `state`.

A controller that refreshes after an action returns the new data from inside the guard:
`state = await AsyncValue.guard(() async { await service.run(...); return service.load(); });`.

## Guarding across an await

Two independent lifetimes, two guards.

**In a widget: the `BuildContext`.**

```dart
await ref.read(taskEditControllerProvider.notifier).save(task: task);
if (!context.mounted) return;
context.goNamed(RouteNames.tasks.name);
```

The analyzer's `use_build_context_synchronously` catches the missing guard. Fix it; never suppress
it. In hook widgets `context.mounted` replaces `State.mounted`.

**In a controller: the provider's own lifetime.** An auto-dispose provider dies as soon as its last
listener goes, which is exactly what a successful save causes: the dialog pops, the route changes,
the provider disposes, and *then* the await resumes. A `keepAlive` provider is still disposed by
`ref.invalidate` and container teardown, so guard it too instead of reasoning about which providers
are safe.

**(3.x)** `Ref.mounted` exists (added in 3.0.0-dev.12). Interacting with a disposed `Ref` or
notifier throws `UnmountedRefException`. Guard with `if (!ref.mounted) return;`.

**(2.x)** There is **no** `ref.mounted` (removed in 1.0.0) and no `UnmountedRefException`. A write
to a disposed notifier is at best a silent no-op that loses the result, and a post-await
`ref.read` on a disposed ref can throw from inside a `catch`, hiding the real error. Use a local
flag (the replacement the 1.0.0 changelog points to: `onDispose`):

```dart
var _mounted = true;

@override
FutureOr<T> build() {
  ref.onDispose(() => _mounted = false);
  ...
}
// after an await:  if (!_mounted) return;
```

Placement, in the order people get it wrong:
1. **After** any error reporting, **before** the `state` write. Reversed, a real failure vanishes
   whenever the user had already navigated away.
2. Before any post-await `state` read (`state.value`, `state.hasValue`, `state.requireValue`).
3. Before any post-await `ref.read` / `ref.invalidate`.
4. When the method returns a value or ends in `rethrow`, guard only the write:
   `if (ref.mounted) state = result;`.

`ref.context` does not exist on `Ref` in any version; `context` lives on `WidgetRef` and widgets.

## watch, read, listen, select

| Call | Where | Why |
|---|---|---|
| `ref.watch(p)` | `build()` of a widget or provider | Rebuilds on change |
| `ref.read(p)` | Callbacks, event handlers, async lambdas, notifier action methods | One-shot read |
| `ref.listen(p, (prev, next) {...})` | `build()` | Side effects: navigation, snackbars, analytics |
| `ref.watch(p.select((s) => s.x))` | `build()` | Rebuild only when one field changes |
| `ref.invalidate(p)` / `ref.invalidateSelf()` | After a mutation, retry buttons, search changes | Re-run `build()` |

- Never `ref.watch` in an action method or callback: in a notifier it makes the provider rebuild
  whenever that dependency changes mid-flight. Never `ref.read` in `build()`: the value never
  updates.
- Never navigate inside `build()`; do it in `ref.listen`.
- Create a local for a watched value only when it is used more than once in `build()`.

## Consuming providers in widgets

- No local state -> `ConsumerWidget`.
- Every `AsyncValue` consumer handles all three states: `data`, `loading`, `error` (`.when(...)`, or
  an exhaustive `switch` on the sealed `AsyncValue` in 3.x). Do not render `.value` without an
  error path somewhere. (3.x: `.value` is null while loading or on error; `valueOrNull` was
  renamed to `value`.)
- Error UI shows a localised message via `context.loc`, never `e.toString()`. See `error-handling`.

**Local widget state.**
- **Repo depends on `hooks_riverpod` / `flutter_hooks`:** any local state or lifecycle
  (`TextEditingController`, `FocusNode`, `AnimationController`, `Timer`, a toggle, a form key) ->
  `HookConsumerWidget` / `HookWidget`. `StatefulWidget`, `ConsumerStatefulWidget` and
  `StatefulBuilder` are not used in new presentation code; a surviving `State` class needs a
  written reason. Rules: [hooks.md](hooks.md).
- **Repo without hooks:** `ConsumerStatefulWidget` for local state; never wrap manually with
  `Consumer` where a consumer widget fits.

## Resources and disposal

- Register `ref.onDispose(...)` for everything a provider holds: video and camera controllers,
  stream subscriptions, timers. Register it on the first initialisation, not only on re-init.
- Pick one disposal path. A screen's `dispose()` calling `notifier.disposeX()` in parallel with
  `ref.onDispose` is fragile.
- Non-reactive controller state (pagination cursor, `hasMore`, search query) can live in private
  fields; `build()` resets them and `ref.invalidateSelf()` re-runs it.

## Auth and scope

- The signed-in user comes from a `keepAlive` stream provider over FirebaseAuth
  `authStateChanges()` (e.g. `authIdChanges` in examples.md). Never read a one-shot `FirebaseAuth.instance.currentUser`: it is stale after
  sign-out and hot restart, and it puts an SDK in the wrong layer.
- In multi-tenant apps, scope-dependent providers `ref.watch` the active-scope provider and return
  empty when it is null. Never hardcode or cache a scope id elsewhere.

## Riverpod 3 behaviour changes to know (3.x)

Source: riverpod.dev "What's new in 3.0" and the 3.0 migration guide.
- **Automatic retry.** A provider that throws during initialisation is retried with exponential
  backoff (200 ms up to 6.4 s by default). Configure with `retry:` on `ProviderScope`,
  `ProviderContainer` or the provider; `retry: (count, error) => null` disables it. Inference: for
  errors that will not heal (permission denied, not found) consider disabling retry so the error UI
  shows at once and reads are not repeated.
- **Wrapped errors.** Reading a failed provider via `await ref.read(p.future)` or `.requireValue`
  throws `ProviderException`; the original is `e.exception`. `AsyncValue.error`,
  `ref.listen(onError:)` and observers still see the original. A `catch` on a domain exception type
  around `p.future` must unwrap.
- **Paused listeners.** Listeners of widgets that are not visible (`TickerMode`) are paused. Wrap a
  subtree in `TickerMode(enabled: true)` if it must keep listening offscreen.
- **`==` filtering.** Every provider skips notifying when the new value `==` the old one (mostly
  affects streams). Freezed state already has value equality; override `updateShouldNotify` for
  other needs.
- **No `AutoDispose*` / `Family*` notifier classes** in hand-written code; codegen handles both.
- **`ProviderContainer.test()`** creates a container that disposes itself after the test.

## Testing

- `ProviderContainer(overrides: [...])` + `addTearDown(container.dispose)`, or
  `ProviderContainer.test(overrides: [...])` on 3.x. Never a global container.
- Override the **repository** (or service) provider with a fake: repository providers exist to be
  overridden. Widget tests wrap in `ProviderScope(overrides: [...])`.
- Assert the transition `AsyncLoading -> AsyncData / AsyncError`, not just the end state
  (`container.listen` and record the states).
- Dispose the container mid-flight to prove the mounted guard exists.
- Details and the async-error pattern: `unit-testing`. Example: [examples.md](examples.md).

## Common mistakes

1. `ref.watch` in an action method or callback; `ref.read` in `build()`.
2. A dependency `ref.read` taken after the first await.
3. No mounted guard before a post-await `state` write, or the guard placed before error reporting.
4. `ref.mounted` on 2.x (does not compile) or a hand-rolled flag where 3.x has `ref.mounted`.
5. `ref.context` (does not exist).
6. Hand-rolled `try/catch` + `AsyncError(...)` instead of `AsyncValue.guard`.
7. A repository or service left auto-dispose; a controller marked `keepAlive` without a reason.
8. Hand-written `Provider` / `StateProvider` / `StateNotifierProvider`, or a generated `FooRef` type.
9. Missing `part '...g.dart';`, a stale generated file, or `build_runner --build-filter`.
10. Positional parameters on controller methods.
11. A controller calling a repository or an SDK.
12. Missing `ref.onDispose` for a held resource.
13. Navigation inside `build()` instead of `ref.listen`.
14. An `AsyncValue` rendered without an error branch, or a raw `e.toString()` shown to users.
15. A hardcoded scope id instead of the active-scope provider.
16. Family arguments without stable equality (list or map literals).

## Related

- [examples.md](examples.md): repository, service, stream, controller, family, pagination, widget
  and test templates.
- [hooks.md](hooks.md): rules for `flutter_hooks` + `hooks_riverpod`.
- `flutter-clean-architecture`, `error-handling`, `unit-testing`, `freezed-models`.
