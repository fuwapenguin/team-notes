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

## Backend (Cloud Functions, TypeScript/JavaScript)

```ts
import {HttpsError, onCall} from "firebase-functions/v2/https";
import {logger} from "firebase-functions";
import {ERROR_CODES} from "../constants/error_codes";

export const runTask = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Not signed in",
      { code: ERROR_CODES.APP_UNAUTHENTICATED });
  }
  const parsed = runTaskSchema.safeParse(request.data);
  if (!parsed.success) {
    throw new HttpsError("invalid-argument", "Invalid input",
      { code: ERROR_CODES.APP_INVALID_INPUT });
  }
  try {
    return await doRun(parsed.data);
  } catch (err) {
    if (err instanceof HttpsError) throw err;
    logger.error("runTask failed", {taskId: parsed.data.taskId, error: String(err)});
    throw new HttpsError("internal", "Unexpected error",
      { code: ERROR_CODES.APP_UNKNOWN_INTERNAL });
  }
});
```

- Only throw `HttpsError` to the client. First argument: the gRPC status (via a constant
  if the project wraps them). Second: a short human message (logs and fallback).
  Third: `{ code: ERROR_CODES.X }`, the value the client maps. Never a raw string or
  `Error`.
- Validate input first and throw `invalid-argument`. Do **not** put the validator's error
  object or the rejected input in `details`: it echoes user data back and may expose
  internals. Send the code only.
- Pass typed `HttpsError`s through untouched; wrap everything else as `internal` with a
  generic code after logging.
- Log one contextual line before throwing: function name, error code, document IDs.
  No PII, no tokens, no request payloads.
- External APIs (payment, mail, CRM, search): map their failures to your own code; never
  forward their raw error text to the client. Retry transient failures with exponential
  backoff (a small fixed number of attempts) before giving up.
- Scheduled jobs and agent/AI pipelines have no user to show an error to: a failure must
  alert a human (notification, email, alerting policy). Silent failure is not allowed.
- AI flow wrappers log with the flow name and rethrow; the calling function decides
  retry, user message and alerting.
- Import `HttpsError` from the HTTPS module (`firebase-functions/v2/https` or the
  project's equivalent), not from the identity/blocking module.
- Error reporting: wrap each export once (e.g. `withSentry(handler)`). Expected
  `HttpsError`s carrying a custom `details.code` are rethrown without capture; everything
  else is captured, flushed, and rethrown.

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
