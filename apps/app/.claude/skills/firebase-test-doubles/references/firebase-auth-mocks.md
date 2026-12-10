---
metadata:
  verified: "2026-10-10"
  review-every: "90d"
  sources: "https://pub.dev/packages/firebase_auth_mocks https://pub.dev/packages/mock_exceptions"
---

# firebase_auth_mocks

An in-memory `FirebaseAuth`. Checked against `firebase_auth_mocks` 0.15.2 (pairs with
`firebase_auth` 6.x); confirm the installed version before relying on a detail here.

## Hard rules

1. **`MockFirebaseAuth`, never `FirebaseAuth.instance`.** Confine `FirebaseAuth.instance` to the
   auth repository and inject it by constructor so tests can pass the mock.
2. **Always give `MockUser` a `uid`** (otherwise a random UUID is generated) and obviously fake
   values. Never a real person's email in a fixture.
3. **Fresh `MockFirebaseAuth` / `MockUser` per test** (`setUp`), never top-level shared
   instances (see the `whenCalling` leak below).
4. **Assert the mapped domain exception type**, never `FirebaseAuthException.message` or
   `.toString()`.
5. **Silence expected `debugPrint`** in error-path groups (pattern in `unit-testing`).
6. **Never log the mock user's email or display name** from code under test; IDs only.

## Signed in vs signed out

```dart
final signedOut = MockFirebaseAuth();
final signedIn = MockFirebaseAuth(
  mockUser: MockUser(uid: 'u1', email: 'user@example.com', displayName: 'Test User'),
  signedIn: true,
);
final repo = FirebaseAuthRepository(auth: signedIn);
```

If the repository maps Firebase `User` to a domain user, assert on the domain fields
(`id`, `email`, `displayName`), not on the Firebase `User`.

`MockUser` defaults `isEmailVerified` to **true**. Pass `isEmailVerified: false` to test
verify-email gates.

For auth-gated routing logic that takes an `AsyncValue<User?>`, wrap a mock user:
`AsyncValue<User?>.data(MockUser(uid: 'u1'))`.

## Supported (0.15.2)

- `MockFirebaseAuth`: `signInWithCredential`, `signInWithEmailAndPassword`,
  `signInWithCustomToken`, `signInAnonymously`, `createUserWithEmailAndPassword`,
  `signInWithPopup`, `signInWithProvider`, `sendSignInLinkToEmail`, `confirmPasswordReset`,
  `verifyPasswordResetCode`, `verifyPhoneNumber` (resolves `codeSent`), `signOut`,
  `sendPasswordResetEmail`, `currentUser`, streams `authStateChanges()`, `userChanges()`,
  `idTokenChanges()`.
- `MockUser`: `updateDisplayName`, `updatePassword`, `reauthenticateWithCredential`, `delete`,
  `sendEmailVerification`, `verifyBeforeUpdateEmail`, `getIdToken`, `getIdTokenResult`,
  `linkWithCredential`, `linkWithProvider`, `unlink`, `reload`.

Method signatures mirror the real API, so production code needs no test branches.

## Custom claims

`MockUser(customClaim: {'role': 'admin'})` puts claims into `getIdTokenResult().claims`;
`MockUser(idTokenResult: ...)` replaces the whole result. Note the difference:
`isEmailVerified` sets `user.emailVerified`, **not** an `email_verified` claim. Logic that
reads the claim needs `customClaim: {'email_verified': true}`. A claim that changes over time
(polling until it flips) cannot be modelled on one user; build two users or test the
false / timeout branches only.

## The auth stream is the source of truth

```dart
test('signing out pushes null to the stream', () async {
  final auth = MockFirebaseAuth(mockUser: MockUser(uid: 'u1'), signedIn: true);
  final repo = FirebaseAuthRepository(auth: auth);

  final expectation = expectLater(repo.authStateChanges, emitsInOrder([isNotNull, isNull]));
  await repo.logout();
  await expectation;
});
```

Drive any screen that branches on sign-in state through this stream rather than a one-shot
`currentUser`. That is also the bug the test protects against: a widget that reads
`currentUser` once in `build()` stays "signed in" after sign-out. For `AsyncNotifier`s that
watch the stream, combine with the listen-don't-await pattern in `unit-testing`.

## Injecting exceptions

`whenCalling` comes from `package:mock_exceptions` (add it to `dev_dependencies`; it is not
re-exported):

```dart
whenCalling(Invocation.method(#signInWithEmailAndPassword, null))
    .on(auth)
    .thenThrow(FirebaseAuthException(code: 'invalid-credential'));

await expectLater(
  repo.login(email: 'a@example.com', password: 'x'),
  throwsA(isA<InvalidCredentialException>()),
);
```

- `null` matches any arguments; positional values or matchers narrow it; omitted named
  parameters match anything.
- Throwable on the auth: the sign-in / create / sign-out / password-reset / email-link methods.
  On the user: `reauthenticateWithCredential`, `updatePassword`, `delete`,
  `sendEmailVerification`, `verifyBeforeUpdateEmail`, `linkWithCredential`,
  `linkWithProvider`, `unlink`, `reload`.
- **Codes worth covering**, because platforms send different spellings: `wrong-password`,
  `invalid-credential`, `user-not-found`, `email-already-in-use`, `user-disabled`,
  `too-many-requests`, `invalid-email`, plus `unknown` with the real code nested in `details`
  (the Cloud Functions branch, the easiest to break).
- If the repository catches only `FirebaseAuthException`, other errors fall through untyped:
  assert accordingly.
- **Registrations are never cleared.** `mock_exceptions` keeps a global registry keyed by the
  target object for the rest of the test file. A throw registered on a shared, top-level
  `MockUser` or auth instance leaks into every later test that uses it, which shows up as a
  test that passes alone and fails in the suite. Create the mocks inside each test or `setUp`.

## Linking to `fake_cloud_firestore`

```dart
final auth = MockFirebaseAuth(mockUser: MockUser(uid: 'u1'), signedIn: true);
final firestore = FakeFirebaseFirestore(authObject: auth.authForFakeFirestore);
await firestore.collection(CollectionNames.users).doc('u1').set({'displayName': 'Test User'});
```

`authForFakeFirestore` feeds the uid and claims into the fake's (partial) rules evaluation.
See `fake-cloud-firestore.md`.

## Google Sign-In

Chain `MockGoogleSignIn` into `GoogleAuthProvider.credential` and
`MockFirebaseAuth.signInWithCredential`; the API depends on the `google_sign_in` major version.
See `google-sign-in-mocks.md`.

## Not hermetically testable: cover at integration / E2E or document the gap

- **`applyActionCode`** is not implemented on `MockFirebaseAuth` (falls to `noSuchMethod`), so
  neither its success nor its mapped-error path can be unit-tested.
- **Federated sign-in end to end** (Google, Apple native dialogs): see `patrol-testing`.
- **Email delivery** (verification, password reset): the calls succeed, no mail exists.
- **Token refresh and session expiry**: tokens never go stale.
- **Server-side claim changes** and **security-rule evaluation**: an authenticated mock user does
  not mean a rule would let them through.

When code hits one of these, do not force a unit test that passes only in isolation. Write a
one-line reason in the test file and cover the path at the integration or E2E layer.

## Related

`fake-cloud-firestore.md`, `google-sign-in-mocks.md`; skills `unit-testing`, `journey-testing`
(auth redirects), project error-mapping skills if installed.
