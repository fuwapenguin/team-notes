---
name: error-handling
description: The end-to-end error contract for Team Notes — backend HttpsError with a typed error code in details, mirrored error-code constants, typed domain exceptions, repository catch-and-map, controller AsyncError, localized UI messages, report-once error reporting, and no-PII logging. Use when adding an error path or backend error code, writing any try/catch, wiring error reporting, or reviewing how a failure reaches the user.
---

# Error handling

One rule holds it together: **a user never sees a raw exception, a Firebase error code or
a stack trace, and no error is swallowed.** Everything below is the machinery that makes
that true. Every link is added in the same change; break one and the user gets "something
went wrong" for a failure the backend described precisely.

Read the project's actual mapper, exception files and error-code constants before
editing. The code wins over this skill on names and file locations. `details.code` is
the project's typed error-code field.

## The chain

```
Backend throws HttpsError(grpcCode, message, { code: <PREFIX>_X })
  -> client repository catches the SDK exception
  -> mapper turns details.code / code into a typed domain exception
  -> service lets it propagate (or adds business context, still typed)
  -> controller puts it in AsyncError (or handles it)
  -> UI translates the exception type to a localized string
  -> terminal catch reports it once to the error reporter
```

## Rules for every stack

1. **No silent catch.** Never `catch (_) {}`, `catch (e) {}`, `catch (e) { return null; }`
   or `catch (e) { return <fallback>; }` on a failure. Every catch logs and rethrows,
   throws a typed error, or is the terminal handler that shows the user something.
   Returning `null` is fine only for an *expected* absence (document does not exist), not
   for a failure.
2. **Typed errors only.** Never `throw Exception('...')` / `throw new Error('...')` across
   a layer boundary. Never return a bare `Exception()` from a mapper.
3. **Error codes are constants**, mirrored between backend and client, added on both sides
   in the same change. See the `constants-management` skill.
4. **Custom codes** use `<PREFIX>_UPPER_SNAKE_CASE` with one short project prefix
   (e.g. `APP_TASK_NOT_FOUND`), so they never clash with built-in Firebase codes. Follow
   the existing format if the project already has one.
5. **No PII in logs or reports.** Log identifiers (document IDs, error codes, operation
   names), never names, emails, phone numbers, dates of birth, raw uids where policy
   forbids them, tokens, credentials, request payloads or user-authored / generated
   content. That includes `e.message` from a validation error that echoes input.
6. **Report once.** An error goes to the error reporter exactly once, at the place that
   stops it (see "Error reporting"). Pass-through catches log and rethrow; they do not
   report.
7. **Never catch and return a success shape.**
8. **Never let a future drop its error.** An `unawaited` / un-awaited call must be
   self-guarding or have its own error handler.
9. **Tests assert the type or code**, not the message text
   (Dart: `throwsA(isA<TaskNotFoundException>())`; backend: the `HttpsError` code and
   `details.code`).

## Adding a new error (workflow)

1. Backend: add the code to the error-code constants and throw it (`HttpsError` with
   `details.code`) at the right place.
2. Client: add the mirrored constant to `BackendErrors`.
3. Client: add the exception class to `lib/domain/exceptions/<feature>_exceptions.dart`,
   extending the feature base class.
4. Client: add the case to the mapper.
5. Client: add the user-facing string in every locale (en, nl) and regenerate l10n.
6. Client: handle it in the UI translation (helper or `switch`), with its own string.
7. Test: the repository maps the code to the type; the UI shows the right string.

## Flutter

### Domain exceptions

Live in `lib/domain/exceptions/`, one file per feature, one base class per feature:

```dart
sealed class TaskException implements Exception {
  const TaskException([this.originalException]);
  final Object? originalException; // developer-facing, never shown to the user
}

class TaskNotFoundException extends TaskException {
  const TaskNotFoundException({required this.taskId, Object? original})
      : super(original);
  final String taskId;
}

class TaskRunFailedException extends TaskException {
  const TaskRunFailedException([super.originalException]);
}
```

- Names end in `Exception` and name the condition.
- A feature base class lets callers catch a group (`on TaskException`).
- `sealed` base classes give an exhaustive `switch` in the UI (subclasses must sit in the
  same library file).
- Carry `originalException` where the UI may need to tell a retryable failure from a real
  one (e.g. the backend's "overloaded" code vs "generation failed").
- A `message` field, if present, is for logs only and never reaches the user.
- Empty marker classes are fine when there is nothing to carry.

### Repository: catch the SDK type, throw the domain type

```dart
try {
  final result = await _functions
      .httpsCallable(BackendFunctions.runTask)
      .call<Map<String, dynamic>>({'taskId': taskId});
  return result.data['runId'] as String;
} on FirebaseFunctionsException catch (e, stackTrace) {
  debugPrint('Error in runTask: $e\n$stackTrace');
  throw ErrorMapper.fromCode(code: e.code, details: e.details);
} catch (e, stackTrace) {
  debugPrint('Error in runTask: $e\n$stackTrace');
  throw TaskRunFailedException(e);
}
```

- Catch the **right** SDK type: `FirebaseException` for Firestore and Storage,
  `FirebaseFunctionsException` for callables, `FirebaseAuthException` for Auth.
  `on FirebaseAuthException` in a Firestore repository never fires (Firestore throws
  `FirebaseException`), so errors fall through untyped. A common copy-paste bug.
- `debugPrint('Error in <method>: $e\n$stackTrace')` on every branch (some projects use
  `<Class>.<method>`; keep the project's exact format, agents grep for it). Use
  `debugPrint`, never `print`.
- The final catch-all still logs and throws a **typed** fallback; it never rethrows the
  raw error to the UI and never swallows it.
- If the `try` itself throws a domain exception (e.g. `TaskNotFoundException` when the doc
  is missing), add `on TaskException { rethrow; }` before the catch-all so it is not
  re-wrapped.
- Expected absence returns `null` / empty list; only real failures throw.
- Streams: a document that fails to deserialize must be logged and reported, not silently
  dropped with `return null` (a schema change then looks like "the item disappeared").

### The mapper

One function (often `FirebaseHelper.getExceptionFromErrorCode`) maps codes to exceptions:

```dart
static Exception fromCode({required String code, required Object? details}) {
  final effective = (details is Map && details['code'] != null)
      ? details['code'].toString()
      : code;
  return switch (effective) {
    BackendErrors.taskNotFound => const TaskNotFoundException(taskId: ''),
    BackendErrors.taskRunFailed => const TaskRunFailedException(),
    BackendErrors.permissionDenied => const PermissionDeniedException(),
    _ => UnknownBackendException(code: effective),
  };
}
```

- Read `details['code']` first: that is where custom backend codes live; the top-level
  `code` is the gRPC status (`failed-precondition`, `unknown`, ...).
- Cover the standard codes the app can hit, including Firestore `permission-denied` and
  `not-found`, not only Auth codes.
- Auth codes arrive in several spellings across platforms (`email-already-in-use`,
  `auth/email-already-exists`, `firebase_auth/...`, `ERROR_...`). Map every alias. Table:
  [reference.md](reference.md#firebase-auth-code-aliases).
- The fallback is a typed `UnknownBackendException(code)` (keep the code for logs), never
  a bare `Exception()`. A fallback hit means the mapper needs a new case.
- Use `BackendErrors.*` constants in the cases, never string literals.

### Services

Pass errors through. A service that catches must log and rethrow, or throw a typed
exception with added context. Never catch-and-continue.

### Controllers

Prefer `AsyncValue.guard`; it captures the stack trace and cannot forget a branch:

```dart
Future<void> save(Task task) async {
  state = const AsyncLoading();
  final result = await AsyncValue.guard(() => ref.read(taskServiceProvider).save(task));
  if (!ref.mounted) return; // or the project's _mounted guard on older Riverpod
  state = result;
}
```

- Keep the **typed exception** in `AsyncError`; translate in the UI. Do not throw
  `Exception(context.loc.x)` inside `guard` and do not pass `BuildContext` into a
  controller just to localize.
- A manual `try/catch` that sets `AsyncError(e, st)` is acceptable where the codebase
  already uses it; use the caught `st`, not `StackTrace.current`.
- Do not wrap `build()` in try/catch: let Riverpod turn the throw into `AsyncError`.
- Check mount state after every `await` before touching `state` or `context`. (Mount API
  differs by Riverpod version; see the `riverpod-development` skill.)

### UI: translate, then show

One translation point maps exception types to localized strings and ends in a generic
fallback:

```dart
String localizeError(AppLocalizations loc, Object error) => switch (error) {
      TaskNotFoundException() => loc.errorTaskNotFound,
      TaskRunFailedException() => loc.errorTaskRunFailed,
      PermissionDeniedException() => loc.errorPermissionDenied,
      TaskException() => loc.errorTaskGeneric,
      _ => loc.errorGeneric,
    };
```

- Never show `e.toString()` or an exception's `message`. A helper that returns
  `error.message` leaks an untranslated developer string: fix it.
- A new exception with no case here is not wired up.
- Every async view handles loading, empty, error and data explicitly
  (`AsyncValue.when`). A spinner that never resolves is a bug. Offer retry
  (`ref.invalidate(...)`) where it makes sense.
- Show snack bars from a `ref.listen` error branch in a post-frame callback, and check
  `context.mounted` first:

```dart
ref.listen(taskControllerProvider, (previous, next) {
  if (next.hasError && !next.isLoading) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted) return;
      AppSnackBar.showError(context: context, error: next.error!);
    });
  }
});
```

### Error reporting (Sentry or similar)

- Call sites go through an app-level `ErrorReporter` service (interface + provider), never
  the vendor SDK directly, so it is testable, swappable and scrubbed in one place.
  Unhandled errors are already caught by the global handlers set up at app start; you
  wire the **caught** ones.
- **Where to report.** Default: the terminal catch (the one that sets `AsyncError`,
  shows a snack bar or returns a fallback) reports once. Repository/service pass-through
  catches do not. Some projects instead report from repositories through a classifier
  that drops expected errors; then terminal catches must not report again. Pick the
  project's one place.
- **Never await the report.** `unawaited(errorReporter.report(e, st))`. Awaiting puts a
  network round-trip between the user and the error message (a dead network is often
  why the catch ran), and in a `build()`-fed notifier the extra microtask can flip the
  terminal state. The reporter itself must be self-guarding (try/catch inside).
- **Capture the reporter before the first `await`.** `ref.read(...)` inside a post-await
  catch throws on an unmounted ref/element and replaces the real error.

```dart
final errorReporter = ref.read(errorReporterProvider);
try {
  await ref.read(taskServiceProvider).delete(taskId);
} catch (e, st) {
  unawaited(errorReporter.report(e, st, severity: ErrorSeverity.error));
  if (context.mounted) AppSnackBar.showError(context: context, error: e);
}
```

- Classes without `ref` take the reporter as a constructor argument (optional with a
  no-op default keeps existing tests green).
- Severity: `fatal` only for crashes, `error` for failed data operations,
  `warning`/`info` for retryable or benign cases. Expected business errors shown to the
  user as a normal message (wrong password, name taken, validation) are not reported.
  Transient codes (`unavailable`, `deadline-exceeded`, `cancelled`) usually are not.
- Sign-out teardown makes in-flight reads fail with `permission-denied` /
  `unauthenticated`. Suppress only those codes, only for a short window after sign-out;
  a persistent rules problem must still report.
- User context is pseudonymous: role, tenant/scope ID, a hashed uid. Never name, email or
  raw uid. Keep `sendDefaultPii` off, print breadcrumbs off, and a central `beforeSend`
  scrubber; extend the scrubber and its tests rather than trusting call sites.
- Triage: [reference.md](reference.md#triaging-reported-issues).

Full code: [examples.md](examples.md).

## Checklist

- [ ] Backend throws `HttpsError` with a constant error code in `details` (the project's key); client constant mirrors it.
- [ ] Domain exception exists under the feature base class.
- [ ] Repository catches the right SDK type, logs, throws typed; mapper has the case.
- [ ] Controller keeps the typed exception in `AsyncError`; UI translation has a case.
- [ ] Strings in every locale; l10n regenerated.
- [ ] Reported exactly once, unawaited, no PII.
- [ ] No silent catch, no `e.toString()` in the UI.
- [ ] Test asserts the exception type.

## More

- Error-code alias table, standard gRPC codes, reporting/triage detail:
  [reference.md](reference.md)
- Full repository, controller, widget and backend examples: [examples.md](examples.md)
- Related skills: `constants-management`, `firebase-helper`, `localization`,
  `riverpod-development`, `privacy-and-compliance`.
