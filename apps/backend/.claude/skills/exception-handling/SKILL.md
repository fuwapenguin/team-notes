---
name: exception-handling
description: Backend error handling for Team Notes Cloud Functions - the three-argument HttpsError shape, centralised ERROR_CODES with a project prefix, choosing the Firebase code, wrapping external failures without leaking provider text or PII, and mirroring codes to the client. Use when throwing errors, handling failures or adding error codes in functions/. Client-side mapping lives in the error-handling skill.
user-invocable: false
---

# Exception handling (Cloud Functions)

The client branches on the project's typed error-code field `details.code`; the message is short
and neutral. Server internals never reach the client.

## Rules
1. **Centralised codes.** Every code lives in `constants/<prefix>_error_codes.ts` as
   `ERROR_CODES.TN_*`. No inline code strings.
2. **Three-argument shape**, always:
   - `code`: the Firebase canonical code (`"not-found"`, `"permission-denied"`, ...). A repo that
     maps these as `ERROR_CODES.FIREBASE_*` constants keeps doing so.
   - `message`: short, neutral, user-safe. No PII, no stack, no provider text.
   - `details`: at least `{ code: ERROR_CODES.TN_* }`; validation adds sanitised
     `issues` (paths and messages, never the rejected values).
3. **Validation errors come from the shared validation helper** (`validateData` in `zod-validation`
   if the project has one; otherwise its existing validation helper): `invalid-argument` +
   `TN_VALIDATION_ERROR`. Do not validate inline.
4. **Wrap every external call** (Firestore writes, `fetch`, AI flows, payment/CRM SDKs, Secret
   Manager): catch, log ids + code, rethrow as `HttpsError` with a project code.
5. **Rethrow `HttpsError` untouched.** Only unknown errors become `internal`.
6. **Never forward the original error** to the client, and do not log its raw message when it may
   echo provider responses, prompts or personal data.
7. **Mirror the client.** Every new code lands in the client's backend-error constants, exception
   mapping and localised message in the same PR.
8. **Never `throw new Error()`** from a handler path the client sees.

## Examples
```ts
import {HttpsError} from "firebase-functions/https";
import * as logger from "firebase-functions/logger";
import {ERROR_CODES} from "../constants/error_codes.js";

// Good
throw new HttpsError("not-found", "Item not found.", { code: ERROR_CODES.TN_ITEM_NOT_FOUND });

// Bad: no details.code, the client cannot branch
throw new HttpsError("not-found", "Item not found.");
```

Wrapping an external failure:
```ts
try {
  await provider.createInvoice(input);
} catch (error) {
  if (error instanceof HttpsError) throw error;
  logger.error("createInvoice failed", {workspaceId, code: ERROR_CODES.TN_PROVIDER_FAILED});
  throw new HttpsError("internal", "Could not create the invoice.", { code: ERROR_CODES.TN_PROVIDER_FAILED });
}
```
Log the error object itself only when you know it carries no personal data or secrets (e.g. a
typed SDK error with a status code: log the status, not the body).

## Choosing the Firebase code
`unknown`, `cancelled`, `invalid-argument`, `deadline-exceeded`, `not-found`, `already-exists`,
`permission-denied`, `resource-exhausted`, `failed-precondition`, `aborted`, `out-of-range`,
`unimplemented`, `internal`, `unavailable`, `data-loss`, `unauthenticated`.

| Situation | Code |
|---|---|
| No `request.auth` | `unauthenticated` |
| Not a member / wrong role / not the owner | `permission-denied` |
| Missing document | `not-found` |
| Duplicate (handle taken, email in use) | `already-exists` |
| Wrong state (archived, already completed, config unset) | `failed-precondition` |
| Quota or provider rate limit | `resource-exhausted` |
| Provider down / timeout | `unavailable` or `deadline-exceeded` |
| Transaction contention | `aborted` |
| Anything else server-side | `internal` |

## Code catalogue
Group codes by domain and define each when first thrown, e.g.:
- Auth/users: `_NOT_AUTHENTICATED`, `_USER_NOT_FOUND`, `_PROFILE_ALREADY_COMPLETED`, `_VALIDATION_ERROR`
- Tenancy: `_WORKSPACE_NOT_FOUND`, `_NOT_MEMBER`, `_ROLE_INSUFFICIENT`, `_OWNER_REQUIRED`
- Handles: `_USERNAME_TAKEN`, `_PROFANITY_DETECTED`
- Integrations: `_PROVIDER_FAILED`, `_PROVIDER_UNAVAILABLE`, `_QUOTA_EXCEEDED`
- Firestore: `_FIRESTORE_WRITE_ERROR`, `_FIRESTORE_READ_ERROR`

## Triggers and scheduled functions
There is no client to receive an `HttpsError`. Log a structured error and decide deliberately:
return (permanent failure) or throw (only when `retry: true` is set and the handler is
idempotent). See `firestore-trigger-pattern`.

## Throw-site checklist
1. Code exists in the constants file (and the client mirror)?
2. Message free of PII and provider text?
3. Firebase code semantically right (table above)?
4. Original exception logged safely and NOT propagated?
5. A test asserts both `code` and `details.code` (`write-tests`).

## Related skills
`zod-validation`, `backend-styling`, `write-tests`; client side: `error-handling`.
