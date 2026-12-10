---
name: firebase-test-doubles
description: In-memory Firebase test doubles for Flutter unit and widget tests - fake_cloud_firestore, firebase_auth_mocks, firebase_storage_mocks and google_sign_in_mocks - with constructor wiring, Timestamp seeding, exception injection via mock_exceptions, the orphan-upload rollback test, and what each fake cannot prove. Use whenever a test reads or writes Firestore, touches auth or the current user, uploads to Storage, or signs in with Google.
metadata:
  verified: "2026-10-10"
  review-every: "90d"
  sources: "https://pub.dev/packages/fake_cloud_firestore https://pub.dev/packages/firebase_auth_mocks https://pub.dev/packages/firebase_storage_mocks https://pub.dev/packages/google_sign_in_mocks https://pub.dev/packages/mock_exceptions"
---

# Firebase test doubles

Four packages replace the Firebase SDKs in hermetic tests: no network, no emulator, no
`Firebase.initializeApp`. Pick the reference for the SDK under test and read it before writing
the test.

| Code under test uses | Double | Reference |
|---|---|---|
| `FirebaseFirestore` | `FakeFirebaseFirestore` (`fake_cloud_firestore`) | `references/fake-cloud-firestore.md` |
| `FirebaseAuth`, `User` | `MockFirebaseAuth`, `MockUser` (`firebase_auth_mocks`) | `references/firebase-auth-mocks.md` |
| `FirebaseStorage` | `MockFirebaseStorage` (`firebase_storage_mocks`) | `references/firebase-storage-mocks.md` |
| `GoogleSignIn` | `MockGoogleSignIn` (`google_sign_in_mocks`) | `references/google-sign-in-mocks.md` |

Each reference names the package version it was checked against. Confirm the installed version
in `pubspec.lock` first; if it differs, check the package's changelog before relying on an API
listed there.

## Rules for every double

1. **Never the real instance** (`FirebaseFirestore.instance`, `FirebaseAuth.instance`,
   `FirebaseStorage.instance`, `GoogleSignIn()`) in a unit or widget test. Production code takes
   the SDK by constructor (or a provider the test overrides), so the test passes the double the
   same way production passes the real one.
2. **Fresh double per test**, created in `setUp` or inside the test. A shared instance leaks state
   and gives order-dependent passes.
3. **Assert the mapped domain exception type**, never `e.message`, `e.toString()` or a raw
   string.
4. **Fake data only**: obviously fake uids, emails and names; never a real person's details.
5. **Silence expected `debugPrint`** in error-path tests (pattern in `unit-testing`).
6. **A green test with a double proves nothing about security rules, indexes, concurrency or
   real network behaviour.** Each reference lists what its double cannot prove; say so in the
   test report instead of implying coverage.

## Exception injection (`mock_exceptions`)

`whenCalling(...).on(target).thenThrow(...)` drives `catch` branches on the Firestore and Auth
doubles. It is not re-exported: add
`mock_exceptions` to `dev_dependencies` and import `package:mock_exceptions/mock_exceptions.dart`.

Registrations live in a global registry keyed by the target object and are never cleared. Register
only on objects created inside the test or its `setUp`; a throw registered on a shared, top-level
double leaks into every later test in the file. The Storage and Google Sign-In doubles have no
documented injection hook: use `setIsCancelled(true)` for Google cancellation, and mock the
repository interface one layer up for anything else.

## Combining doubles

- Auth into Firestore: `FakeFirebaseFirestore(authObject: auth.authForFakeFirestore)` feeds the
  uid and claims into the fake's partial rules evaluation.
- Google into Auth: `MockGoogleSignIn().authenticate()` gives an `idToken`; pass it through
  `GoogleAuthProvider.credential` into `MockFirebaseAuth.signInWithCredential`.
- Upload then write: a Storage upload followed by a Firestore write that fails must delete the
  upload. Every such flow gets the orphan-rollback test in `references/firebase-storage-mocks.md`.

## Where the double stops

Rules suites, composite indexes, federated sign-in dialogs, email delivery, token expiry and
real upload behaviour belong to the emulator, `integration-testing` or `patrol-testing`. Write
a one-line reason in the test file and cover the path at that layer rather than forcing a unit
test that passes only in isolation.

## Related skills

`unit-testing` (harness, helpers), `integration-testing`, `journey-testing`, `patrol-testing`,
project error-mapping, collection-constant and path-helper skills if installed.
