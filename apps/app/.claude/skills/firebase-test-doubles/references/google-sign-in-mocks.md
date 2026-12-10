---
metadata:
  verified: "2026-10-10"
  review-every: "90d"
  sources: "https://pub.dev/packages/google_sign_in_mocks https://pub.dev/packages/google_sign_in"
---

# google_sign_in_mocks

Checked against `google_sign_in_mocks` 0.4.x (0.4.2 depends on `google_sign_in` ^7.2.0; source
read from 0.4.1). The package README still shows the pre-7 `signIn()` API, which the 0.4.x mock
does not implement: follow this skill and the API docs, not the README example.

## Hard rules

1. **`MockGoogleSignIn`, never a real `GoogleSignIn` instance**, injected through the auth
   repository constructor.
2. **Chain into `MockFirebaseAuth`** for the full flow: Google alone does not authenticate the
   user against Firebase.
3. **Assert the repository's typed exception** (e.g. `GoogleSignInCancelledException`), never
   raw error strings.
4. **Silence expected `debugPrint`** in cancellation / error tests (pattern in `unit-testing`).
5. **Check the installed `google_sign_in` major version first.** 6.x and 7.x have different APIs.

## The 7.x mock surface (0.4.x)

| Member | Behaviour |
|---|---|
| `authenticate({scopeHint})` | returns a `MockGoogleSignInAccount`; emits a sign-in event |
| `setIsCancelled(true)` | next `authenticate()` fails with the **string** `'Cancelled'` (not a `GoogleSignInException`) and pushes it as an error on `authenticationEvents` |
| `attemptLightweightAuthentication()` | returns the current account or `null` |
| `enableLightweightAuthentication()` | simulates an already-signed-in Google user |
| `initialize(...)`, `signOut()`, `disconnect()` | succeed |
| `authenticationEvents` | broadcast stream of sign-in events |
| `account.authentication.idToken` | `'idToken'` |

Not implemented (fall to `noSuchMethod`): the account's `authorizationClient`, an access token,
and anything else not listed. A repository that calls
`account.authorizationClient.authorizationForScopes(...)` blows up on the plain mock.

## Successful sign-in into Firebase

```dart
test('signInWithGoogle ends in an authenticated MockFirebaseAuth', () async {
  final googleSignIn = MockGoogleSignIn();
  final auth = MockFirebaseAuth();

  final account = await googleSignIn.authenticate();
  final credential = GoogleAuthProvider.credential(idToken: account.authentication.idToken);
  final result = await auth.signInWithCredential(credential);

  expect(result.user, isNotNull);
  expect(auth.currentUser, isNotNull);
});
```

In a real test, call the repository method (`repo.signInWithGoogle()`) with both mocks injected
and assert the returned domain user; the block above shows what the repository does inside.

## Repositories that need an access token or scopes

Subclass the mocks in the test file (or `test/helpers/`):

```dart
class TestMockGoogleSignInAccount extends MockGoogleSignInAccount {
  @override
  GoogleSignInAuthorizationClient get authorizationClient => _MockAuthorizationClient();
}

class _MockAuthorizationClient implements GoogleSignInAuthorizationClient {
  @override
  Future<GoogleSignInClientAuthorization?> authorizationForScopes(List<String> scopes) async =>
      const GoogleSignInClientAuthorization(accessToken: 'mock_access');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class TestMockGoogleSignIn extends MockGoogleSignIn {
  @override
  Future<GoogleSignInAccount> authenticate({List<String> scopeHint = const <String>[]}) =>
      Future.value(TestMockGoogleSignInAccount());
}
```

Check these signatures against the installed `google_sign_in` version; they changed within 7.x.

## Cancellation

```dart
test('signInWithGoogle maps cancellation to GoogleSignInCancelledException', () async {
  final googleSignIn = MockGoogleSignIn()..setIsCancelled(true);
  final repo = FirebaseAuthRepository(auth: MockFirebaseAuth(), googleSignIn: googleSignIn);

  final original = debugPrint;
  debugPrint = (String? message, {int? wrapWidth}) {};
  try {
    await expectLater(repo.signInWithGoogle(), throwsA(isA<GoogleSignInCancelledException>()));
  } finally {
    debugPrint = original;
  }
});
```

Because the mock throws a raw `String`, a repository that only catches
`GoogleSignInException` lets it escape untyped, and so does any method that only catches
`FirebaseAuthException` (e.g. a re-authenticate flow). Read the repository's `catch` clauses:
if the raw error escapes, that is a real gap in the mapping (a real cancellation on 7.x is a
`GoogleSignInException` with a canceled code, which the mock does not reproduce). Assert what
the code actually does, and report the gap rather than writing `throwsA(isNotNull)` as if it
were the contract.

## google_sign_in 6.x projects (older mock versions)

On 6.x the flow is `signIn()` (returns `null` on cancel) then `account.authentication`
(`idToken`, `accessToken`) and `GoogleAuthProvider.credential(accessToken:, idToken:)`. Use the
mock version that matches the installed `google_sign_in`; do not mix the two APIs.

## Never

- Use a real `GoogleSignIn()` in a test.
- Assert on `e.toString()` or raw strings as the contract.
- Test the Google step in isolation when production always chains into Firebase.
- Claim the native account picker or consent screen is covered: that needs `patrol-testing`.

## Related

`firebase-auth-mocks.md`; skills `unit-testing`, `patrol-testing` (the native dialog), project
authentication and error-mapping skills if installed.
