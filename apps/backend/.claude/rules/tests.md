---
paths:
  - "functions/test/**"
  - "functions/src/**/__tests__/**"
---

# Test layer: must-read rules

Production code is assumed correct. If it is not, or it is untestable, stop and report it in the
main conversation: never change production code from a test file to make a test pass.

## Always
- Never hit a real backend project. Mocks, fakes or the emulator only.
- A test that cannot fail is worse than none. Test failure and boundary branches, not just the
  happy path. Never weaken an assertion to go green.
- Assert on exception types (`isA<X>()`), never on `.toString()` or message text.
- Test the public contract, never private methods.
- Fresh state per test (new fakes in `setUp`, cleared emulator in `beforeEach`).
- Collection names, function names, storage paths, error codes through the same constants as
  production code.
- `skip` only with a written reason and a linked issue, listed in your report.
- No PII in fixtures or log output.
- Cover every branch of services, repositories and controllers; add no test that asserts nothing new.

## Cloud Functions
- Integration tests run on the Firebase Emulator Suite with the ports from `firebase.json`. Prefer a
  `demo-` project id; if the project's scripts use a real dev project id, keep it, but never point
  tests at none.
- Callables: wrap with `firebase-functions-test` and call with `{data, auth}`; triggers: wrap and
  pass `makeDocumentSnapshot`. Assert the `HttpsError` code and the project's typed error-code field
  `details.code`.
- Rules tests (`@firebase/rules-unit-testing`) are mandatory on every `firestore.rules` or
  `storage.rules` change: allow AND deny cases, including a cross-tenant deny.
- Every input schema: valid input passes, each missing required field fails, each constraint holds.
- `runTransaction` code: concurrent calls via `Promise.all`, assert exactly-once.
- Idempotent callables: same key twice -> no duplicate side effect.

