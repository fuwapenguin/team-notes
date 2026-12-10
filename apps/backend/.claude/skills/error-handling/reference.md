# Error handling reference

Verify against the project's own mapper, `BackendErrors` and backend error-code file
before quoting anything here.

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
