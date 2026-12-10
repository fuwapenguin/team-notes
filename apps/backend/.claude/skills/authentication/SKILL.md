---
name: authentication
description: Backend authentication for Team Notes - the beforeUserCreated blocking trigger and progressive profiling, the auth check at the top of every callable, custom claims for org-level roles, and App Check enforcement. Use when working on sign-up, user-creation triggers, onboarding, role claims or App Check. For server-created accounts and temporary passwords see password-and-auth.
user-invocable: false
---

# Authentication (backend)

Firebase Auth is the identity source. The backend provisions the user document at sign-up,
gates every callable on `request.auth`, and keeps org-level roles in custom claims.

## 1. Blocking trigger: provision the user doc
`beforeUserCreated` (2nd gen, `firebase-functions/v2/identity`) intercepts the first sign-up and
writes a bare `users/{uid}` doc, so the client never reads a profile that does not exist yet.

```ts
import {beforeUserCreated, HttpsError} from "firebase-functions/v2/identity";

export const initializeNewUser = beforeUserCreated(async (event) => {
  const user = event.data;
  if (!user) return;
  const ref = getFirestore().collection(COLLECTIONS.USERS).doc(user.uid);
  const snap = await ref.get();
  if (snap.exists) {
    await ref.update({lastSeen: FieldValue.serverTimestamp(), dateModified: FieldValue.serverTimestamp()});
    return;
  }
  await ref.set({
    email: user.email ?? null,
    firstName: "", lastName: "",
    onboardingStatus: "incomplete",
    dateCreated: FieldValue.serverTimestamp(),
    dateModified: FieldValue.serverTimestamp(),
  });
});
```
- **Idempotent**: a hand-seeded or re-created doc is refreshed, not clobbered.
- **Identity Platform required**: blocking functions only work on projects upgraded to Firebase
  Authentication with Identity Platform. Enable it on EVERY environment before deploying;
  otherwise the deploy fails (`OPERATION_NOT_ALLOWED ... GCIP projects`) or the binding never
  activates.
- **Time limit**: the function must respond within 7 seconds. Do the minimum here; heavy work
  goes to a Firestore trigger or the profile-completion callable.
- `HttpsError` inside blocking functions comes from `firebase-functions/v2/identity`; callables
  import it from `.../https`.
- **Apple sign-in**: Apple sends the display name only on the first sign-in. Capture and split it
  here; it will not come back.

## 2. Progressive profiling
The client watches auth state, reads `users/{uid}`, and routes to a complete-profile screen while
`onboardingStatus !== "complete"`. A `completeUserProfile` callable (Zod-validated) fills the
profile and sets `onboardingStatus: "complete"`; a second call throws
`TN_PROFILE_ALREADY_COMPLETED`. Apps with several user types store the type here
(`userType: "unknown"` until chosen). Public usernames: see `handle-validation`.

## 3. Auth check in every callable
```ts
if (!request.auth) {
  throw new HttpsError("unauthenticated", "Sign-in required.", { code: ERROR_CODES.TN_NOT_AUTHENTICATED });
}
```
First statement of every callable that is not deliberately public (token-based public flows
validate their token instead). Follow it with the tenant/role check (`account-management`).
Ownership of id-scoped resources is checked too: no IDOR.

## 4. Custom claims (org-level roles)
- Claims hold coarse, rarely changing roles (`admin: true`, `staff: true`). Per-tenant roles that
  change often stay in Firestore member docs; a claim change needs a token refresh.
- Set only server-side: `getAuth().setCustomUserClaims(uid, {...})` from a callable restricted to
  admins, or a script. Merge with existing claims; the call replaces the whole claim object.
- After a change the client calls `getIdToken(true)` (or signs in again) before the claim applies.
- Read server-side via `request.auth.token.<claim>`; in rules via `request.auth.token.<claim>`.
- Replacing a Firestore-flag admin check (two reads per call) with a claim is the preferred fix
  for hot paths; migrate rules and callables together.

## 5. App Check
```ts
export const myCallable = onCall({enforceAppCheck: true}, async (request) => { /* ... */ });
```
- On every client-facing callable. If a project gates it per environment, use a param and log
  the effective setting once at startup; production is always enforced.
- Replay protection for sensitive endpoints: `consumeAppCheckToken: true` (beta) plus limited-use
  tokens on the client; adds latency and needs the App Check Token Verifier role on the runtime
  service account.
- Never rely on App Check in tests; emulator test calls do not carry real tokens.

## Error codes (define as first thrown)
`TN_NOT_AUTHENTICATED`, `TN_PROFILE_ALREADY_COMPLETED`,
`TN_USER_NOT_FOUND` (auth user exists, doc missing: data drift),
`TN_VALIDATION_ERROR`. Mirror every new code in the client in the same PR.

## Constraints
- `email` and name fields are personal data: cascade-delete or anonymise on account closure
  (`account-management`).
- Do not distinguish "user exists" from "wrong password" in custom error messages (enumeration).
- No PII in logs.

## Related skills
`password-and-auth`, `account-management`, `exception-handling`, `secrets-and-config`.
