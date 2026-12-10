---
name: authentication-flow
description: End-to-end authentication for Team Notes with Firebase Auth — the two global auth providers (raw auth id, Firestore user document as routing truth), the wait-for-user-document contract, backend-created user documents and profile completion, GoRouter redirect guards (onboarding, role, membership), sign-in providers and account linking, token refresh and custom claims, sign-out and account deletion. Use when modifying login, registration, social sign-in, logout, onboarding, account deletion, or auth-protected routing.
---

# Authentication flow

Firebase Auth is tied to a Firestore user document. The app considers a user signed in only when **both** exist: a Firebase Auth user and their user document. Routing, UI state and onboarding hang off that combined state.

Verify the real class and provider names in this project before editing; the shape below is the target.

## The two global providers

Both live in the auth service file and are `keepAlive: true`:

| Provider | Type | Role |
|---|---|---|
| `authIdChangesProvider` | `Stream<String?>` | Raw Firebase Auth uid. Low-level checks, FCM token sync, crash-reporting user id. |
| `currentUserProvider` | `Stream<AppUser?>` | Watches the user document for the current uid. **Source of truth for UI and routing.** |

- Never branch routing on the raw auth id alone. A Firebase user with no user document is a broken state, not "signed in".
- `currentUserProvider` depends on `authIdChangesProvider`; when the uid changes the document stream is rebuilt.
- Both emit `null` when signed out; check `.value == null`, not stream completion.
- Widgets never hold a user object across auth transitions; always re-read from the provider.

## Service and repository

- The auth repository is the only class that touches `FirebaseAuth.instance`; the auth service wraps it. `FirebaseAuth.instance.currentUser` never appears in widgets or controllers.
- Every Firebase Auth error is mapped to a typed domain exception in the repository (see `firebase-helper`); controllers map exceptions to localised messages. Never show `e.toString()`.

### The wait-for-user-document contract

Every successful sign-in path (email, register, Google, Apple, ...) waits for the user document before returning. If it does not appear within the timeout, the user is signed out again so the app never sits in a half-signed-in state.

```dart
Future<void> _waitForUserData({required String userId}) async {
  try {
    await _userRepository
        .watchUser(userId: userId)
        .firstWhere((user) => user != null)
        .timeout(const Duration(seconds: 10));
  } catch (e, stackTrace) {
    debugPrint('Error in _waitForUserData: $e\n$stackTrace');
    await _authRepository.logout();
    if (e is UserDataNotFoundException) rethrow;
    throw UserDataNotFoundException();
  }
}
```

The read must be allowed by the rules for the owner, and the timeout must exceed the backend trigger's cold start.

## Routing guard

GoRouter with a `refreshListenable` notifier that fires when `currentUserProvider` changes. The `redirect` is the single guard for protected routes:

```
currentUserProvider
  loading                -> splash (no redirect decisions yet)
  null                   -> /login   (unless already on a public auth route)
  user, onboarding incomplete or role unknown
                         -> /complete-profile
  user, complete         -> route by role / membership:
                              no scope membership   -> /awaiting-invite
                              no active scope       -> /select-scope
                              otherwise             -> home for that role
  signed in, on /login, /register or onboarding route after completion
                         -> home (no revisiting auth screens)
```

- Return `null` when already on the target route, or the redirect loops.
- Never put auth checks in individual screens; never navigate from a controller after a successful sign-in. The redirect does it.
- A role value of `unknown` (profile not completed) never routes to a dashboard.
- Adding an onboarding status or role value means updating the redirect, the backend function that writes it, and the rules in the same change.
- Deep links and notification taps arrive before the guard has a user: keep the intended location and resume it after sign-in.

## User document lifecycle

- **Created by the backend only** (rules: `allow create: if false`). Options: an auth `onCreate` trigger, a profile-completion callable, or a blocking `beforeUserCreated` function (requires Identity Platform; it runs before the account exists, so a later failure can leave a document without a user). Pick one per project and document it.
- **Initial shape**: uid, email, display name, photo, `onboardingStatus: 'incomplete'`, role `unknown`, timestamps (server), provider id. Product-specific counters start at defaults on the server.
- **Profile completion** goes through a callable that validates every field (schema), sets `onboardingStatus: 'complete'` and the role, and writes server-managed fields. The client never writes `role`, `onboardingStatus` or membership fields (see the Pattern E whitelist in `firestore-security-patterns`).
- **Onboarding states stay minimal** (e.g. `incomplete`, `complete`). Derived states such as "has picked a workspace" are computed at the routing layer from memberships, not stored as extra statuses.
- **Pre-provisioned users** (invite-only tools): an admin callable creates the user document and adds the membership; the user then signs up and the wait contract picks up the existing document. The trigger must not overwrite a pre-created document.

## Sign-in providers

- **Email/password**: registration, login, password reset through Firebase's reset flow. With email enumeration protection (default on newer projects) wrong-password and unknown-user both arrive as `invalid-credential`; show one generic "email or password is incorrect" message and never reveal which part was wrong. Password reset always shows the same confirmation whether or not the address exists.
- **Google**: `google_sign_in` to obtain the credential, then `signInWithCredential`. User cancellation is a typed `SignInCancelledException`, not an error message.
- **Apple**: `sign_in_with_apple` on iOS/macOS (and web/Android via the web flow if offered). iOS apps that offer third-party social login must also offer a privacy-focused option under App Store guideline 4.8; Sign in with Apple qualifies. Check the current guideline before release. Apple returns the name only on the first sign-in: store it then.
- Rate-limit and lockout messages (`too-many-requests`) map to their own localised message.

### Account linking

1. Sign-in with a new provider for an email that already exists fails with `account-exists-with-different-credential` (when "one account per email" is on).
2. Prompt the user to sign in with the existing method.
3. After that sign-in, `currentUser.linkWithCredential(newCredential)`.
4. The user document stays the same; the Auth user's `providerData` now lists both providers.

Linking is always initiated client-side after explicit user confirmation. Different emails create separate accounts.

## Tokens and claims

- ID tokens refresh automatically about every hour; `idTokenChanges()` emits on refresh.
- Custom claims (roles, admin) are set server-side only. After a claim change the client must force a refresh (`getIdToken(true)`) to see it; for revocation, the backend also calls `revokeRefreshTokens(uid)` and sensitive paths check `auth_time`/revocation.
- Rules and callables read claims from the token; the UI may read them for display only.

## App Check

A failing App Check token surfaces as `permission-denied` on Firestore and `unauthenticated` on callables; both must map through the error mapper. Setup lives in `firebase-gcp`.

## Sign-out

In this order:
1. Deregister this device's FCM token (needs the user's auth for the rules); see `notifications`.
2. `FirebaseAuth.instance.signOut()` (and sign out of the Google/Apple SDK session if used).
3. Invalidate user-scoped providers and clear local caches holding personal data.

## Account deletion

- A callable deletes the user's data (documents, subcollections, Storage files, memberships, tokens), writes a minimal deletion audit record where required, then `admin.auth().deleteUser(uid)`.
- The app requires a recent sign-in (re-authenticate) before calling it, and confirms the action explicitly.
- Deletion must be reachable in-app (store requirement) and is covered by `privacy-and-compliance`.
- Sensitive changes (email, password, deletion) require re-authentication when the session is old.

## Testing

- Unit-test the auth service with mocked repositories: every sign-in path calls the wait contract; timeout signs out and throws `UserDataNotFoundException`; cancellation maps to its own exception; sign-out order.
- Test the redirect as a pure function over (user state, location) for every row of the routing table, including loops (`null` when already on target).
- Rules tests: owner can read their user doc; client cannot create it or change role/status.

## Forbidden

- `FirebaseAuth.instance` outside the auth repository.
- Routing on the raw auth id alone, or auth checks inside screens.
- Navigating manually after sign-in.
- Client-created user documents or client writes to role, status or membership fields.
- Error messages that reveal whether an email exists.
- Logging email or display name; log the uid only.
