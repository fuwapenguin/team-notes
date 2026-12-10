---
paths:
  - "lib/data/repositories/**"
  - "lib/data/services/**"
  - "lib/data/firebase/**"
  - "lib/data/constants/**"
  - "lib/domain/firebase/**"
  - "lib/constants/firebase/**"
  - "lib/main_*.dart"
---

# Firebase client usage: must-read rules

You are touching Flutter code that talks to Firebase. The data-layer details (constants, error
mapping, timestamps, pagination, upload rollback) are in the repositories rule; this file covers
environments and the client/backend contract. Backend lives in `../backend/functions/`.

## Environments
- Flavors `none (single emulator build)`; non-prod `demo-team-notes`, prod `none`. Never mix them.
  `Firebase.initializeApp()` runs only in the flavor entry (`lib/main_<flavor>.dart`) with that
  flavor's `firebase_options_<flavor>.dart`.
- Options files and `.firebaserc` are protected by the protect-secrets hook. Regenerate them with
  `flutterfire configure --out=...` per environment; never hand-edit a stub.
- A flavor whose options file is a placeholder cannot reach a backend: say so, don't build on it.

## Auth
- `FirebaseAuth.instance` only inside the auth repository; everything else uses the auth service.
- Read the current user from the `authStateChanges`-backed stream provider, never a one-shot
  `currentUser` cached in `build()`.

## App Check
Initialised in the app entry; client code never disables it. Enforcement is server-side: if
callables don't enforce it yet, it is a launch gate, not a control to rely on. An App Check failure
surfaces client-side as `unauthenticated`; debug from the function logs.

## Callables
- Payloads are primitive JSON: never send a `Timestamp`, `DateTime` or a raw Freezed object graph.
- Call through `FirebaseFunctions.instanceFor(region: BackendFunctions.region)`; the default
  instance targets `us-central1`.
- Backend error code (the project's typed error-code field `details.code`) ->
  the project's error mapper (e.g. `FirebaseHelper.getExceptionFromErrorCode`) -> domain exception
  -> localized string. A new backend code needs all three in the same change.

## Rules are the last line of defence
- Hiding a UI element is not authorization: confirm the rules already block the underlying
  read/write.
- Never build a feature on a rule that doesn't exist. Per-owner/tenant scoping lands as the rule AND
  the matching client `where(...)` in the same change; rules reject over-broad queries, they don't
  narrow them.
- Open rules (`if true`, sign-in-only scoping on user data) are launch blockers; route such changes
  past the security agent.

## Logging
No `debugPrint`/`print`/Crashlytics breadcrumb with names, emails, uids in clear or content. Log
document IDs and redacted shapes.
