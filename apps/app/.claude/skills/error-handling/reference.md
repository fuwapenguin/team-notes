# Error handling reference

Verify against the project's own mapper, `BackendErrors` and backend error-code file
before quoting anything here.

## Firebase Auth code aliases

The same Auth condition arrives under several spellings (native, web, legacy, Admin SDK).
Map every alias in the group to one exception.

| Codes | Exception |
|---|---|
| `email-already-in-use`, `auth/email-already-exists`, `firebase_auth/email-already-exists`, `ERROR_EMAIL_ALREADY_IN_USE`, `account-exists-with-different-credential` | `EmailAlreadyInUseException` |
| `wrong-password`, `ERROR_WRONG_PASSWORD` | `WrongPasswordException` |
| `invalid-credential` | `InvalidCredentialException` |
| `user-not-found`, `auth/user-not-found`, `firebase_auth/user-not-found`, `ERROR_USER_NOT_FOUND` | `UserNotFoundException` |
| `user-disabled`, `auth/user-disabled`, `firebase_auth/user-disabled`, `ERROR_USER_DISABLED` | `UserDisabledException` |
| `too-many-requests`, `ERROR_TOO_MANY_REQUESTS` | `TooManyRequestsException` |
| `invalid-email`, `auth/invalid-email`, `firebase_auth/invalid-email`, `ERROR_INVALID_EMAIL` | `InvalidEmailException` |
| `operation-not-allowed`, `auth/operation-not-allowed`, `firebase_auth/operation-not-allowed`, `ERROR_OPERATION_NOT_ALLOWED` | `OperationNotAllowedException` |
| `popup-closed-by-user`, `canceled` (sign-in provider) | `SignInCancelledException` |

Some projects map `unauthenticated` / `firebase_functions/unauthenticated` to
`UserNotFoundException`. That conflates "not signed in" with "account missing"; prefer a
separate `UnauthenticatedException` with its own message.

Exceptions thrown from client logic rather than mapped from codes typically include
`UserNotLoggedInException` and `CouldNotRetrieveUserDataException`.

## Standard gRPC codes (HttpsError first argument)

`unknown`, `cancelled`, `invalid-argument`, `deadline-exceeded`, `not-found`,
`already-exists`, `permission-denied`, `resource-exhausted`, `failed-precondition`,
`aborted`, `out-of-range`, `unimplemented`, `internal`, `unavailable`, `data-loss`,
`unauthenticated`.

Suggested client mapping when no custom `details.code` is present:

| Code | Exception | Message key |
|---|---|---|
| `unauthenticated` | `UnauthenticatedException` | `errorUnauthenticated` |
| `permission-denied` | `PermissionDeniedException` | `errorPermissionDenied` |
| `not-found` | `NotFoundException` | `errorNotFound` |
| `already-exists` | `AlreadyExistsException` | `errorAlreadyExists` |
| `invalid-argument` | `InvalidArgumentException` | `errorInvalidInput` |
| `resource-exhausted` | `RateLimitedException` | `errorRateLimited` |
| `unavailable`, `deadline-exceeded` | `ServiceUnavailableException` | `errorTryAgain` |
| anything else | `UnknownBackendException(code)` | `errorGeneric` |

## Custom code table (fill per project)

| Backend constant | Value | Dart constant | Exception | Message key |
|---|---|---|---|---|
| `APP_TASK_NOT_FOUND` | `'APP_TASK_NOT_FOUND'` | `taskNotFound` | `TaskNotFoundException` | `errorTaskNotFound` |
| `APP_TASK_RUN_FAILED` | `'APP_TASK_RUN_FAILED'` | `taskRunFailed` | `TaskRunFailedException` | `errorTaskRunFailed` |
| `APP_UNKNOWN_INTERNAL` | `'APP_UNKNOWN_INTERNAL'` | `unknownInternal` | `UnknownBackendException` | `errorGeneric` |

Every row exists on both sides; a code only on the backend degrades to the generic message.

## Alternative exception style: one Freezed union

Some projects use a single sealed union instead of per-feature class hierarchies:

```dart
@freezed
sealed class AppException with _$AppException implements Exception {
  const factory AppException.unauthenticated() = AppUnauthenticated;
  const factory AppException.permissionDenied() = AppPermissionDenied;
  const factory AppException.notFound() = AppNotFound;
  const factory AppException.network() = AppNetwork;
  const factory AppException.rateLimited() = AppRateLimited;
  const factory AppException.backend({required String code}) = AppBackend;
  const factory AppException.unknown() = AppUnknown;
}
```

The UI switches on the case and maps `AppBackend(:final code)` through a
code-to-message table. Do not show a backend-provided `message` to the user. Either
style is fine; do not mix them in one project.

## Error reporter interface (shape)

```dart
enum ErrorSeverity { fatal, error, warning, info }

abstract interface class ErrorReporter {
  Future<void> report(Object error, StackTrace stackTrace,
      {ErrorSeverity severity = ErrorSeverity.error, String? operation});
  void setUserContext({String? role, String? scopeId, String? hashedUid});
  void clearUserContext();
}
```

- The implementation catches its own errors (so `unawaited` calls never surface).
- `operation` is a method name, never user data.
- `setUserContext` after sign-in, `clearUserContext` on sign-out; uid hashed (e.g.
  SHA-256) before it leaves the device.
- A guard test can fail the build on any awaited `report(` call in `lib/`.

## Triaging reported issues

- **Verify before resolving.** Read the event: culprit, screen/route, Firebase code,
  environment, release. Separate real defects from expected noise (synthetic smoke
  probes, offline transients, sign-out teardown denials). Every verdict needs evidence;
  never blanket-resolve.
- **Fix in code first.** An issue is resolved when the fix ships, not when the status
  flips.
- **Resolve "in next release"** rather than plain resolved, so events from the
  still-deployed build do not reopen it and a real regression in a newer build does.
  This needs a release created per build in CI.
- **Reference the issue in the commit** (the tracker's `Fixes <ISSUE-ID>` trailer) so the
  integration can close it on deploy.
- Confirmed expected noise may be resolved directly, with a comment saying why.
