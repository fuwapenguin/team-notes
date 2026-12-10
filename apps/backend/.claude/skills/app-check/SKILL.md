---
name: app-check
description: Firebase App Check for Team Notes - client setup (Play Integrity, App Attest with DeviceCheck fallback, reCAPTCHA on web, debug provider for dev and CI), enforcement on callables (enforceAppCheck) and HTTP endpoints, Firestore/Storage/Auth enforcement rolled out by metrics, replay protection with limited-use tokens, and old app versions. Use when adding App Check, enforcing it on a service or endpoint, or debugging App Check rejections.
user-invocable: false
metadata:
  verified: "2026-10-10"
  review-every: "90d"
  sources: "https://firebase.google.com/docs/app-check/flutter/default-providers https://firebase.google.com/docs/app-check/flutter/debug-provider https://firebase.google.com/docs/app-check/cloud-functions https://firebase.google.com/docs/app-check/custom-resource-backend https://firebase.google.com/docs/app-check/enable-enforcement https://firebase.google.com/docs/app-check/monitor-metrics https://firebase.google.com/docs/app-check/monitor-functions-metrics https://pub.dev/packages/firebase_app_check/changelog https://pub.dev/documentation/firebase_app_check/latest/firebase_app_check/ https://pub.dev/documentation/cloud_functions/latest/cloud_functions/HttpsCallableOptions-class.html"
---

# App Check

App Check attests that a request comes from your genuine app on a genuine device. It is an
abuse filter, not authentication: every callable still checks `request.auth` and ownership
(`bff-callable-pattern`), and security rules still decide access.

Facts verified 2026-10-10 against the sources in the frontmatter. The Flutter API changed
recently (provider parameters); check the installed `firebase_app_check` version first.

## Rollout order
1. **Register apps** in the Firebase console (Security > App Check > Apps) with their providers:
   Play Integrity (Android), App Attest / DeviceCheck (Apple), reCAPTCHA (web). Some Android
   devices need "Meets basic device integrity" enabled in the Play console.
2. **Ship the client SDK** in an app release, in every flavor (none (single emulator build)), with the debug
   provider in non-production builds.
3. **Watch metrics** until outdated clients are a share the owner accepts losing.
4. **Enforce** service by service: callables in code, the rest in the console.
5. **Replay protection** only on the few endpoints where a replayed request is harmful.

An app that has not launched yet can enforce at once: there are no outdated clients.

## Debug tokens (dev, emulators, CI)
- A debug token lets an unverified device through: keep it private, never commit it, never in a
  production build. A leaked token is deleted at once in the console (Manage debug tokens).
- One token per developer and one per CI pipeline, named, so one can be revoked alone.
- CI: store the token as a CI secret and inject it at build time; once enforcement is on,
  integration tests in emulators or CI fail without it.
- Production projects (none) get no debug tokens unless the owner approves
  one for a specific test and it is removed afterwards.

## Backend: callables
```ts
export const placeOrder = onCall(
  {enforceAppCheck: true},                 // reject missing or invalid tokens
  async (request) => {
    // request.app holds App Check data (app id) when the token is valid
    // ... auth, validation, ownership as in bff-callable-pattern
  },
);
```
- Set `enforceAppCheck: true` on every client-facing callable once metrics allow; keep the
  choice in one place (a shared options object, if the project has one; otherwise follow how
  existing callables set it) so no callable is missed.
- **Before enforcing a callable:** each callable invocation logs a structured entry with label
  `firebase-log-type = "callable-request-verification"` and the App Check result
  (`VALID`, `INVALID`, `MISSING`) under `jsonPayload.verifications`. Build a logs-based counter
  metric on it and look at the share of `MISSING` and `INVALID` by function.
- **Replay protection** (beta, Node.js only): add `consumeAppCheckToken: true` next to
  `enforceAppCheck: true`. The function's service account needs the "Firebase App Check Token
  Verifier" role (for 2nd gen with default Admin SDK config, the default compute service
  account). It adds a network round trip; use it only on sensitive endpoints (payments,
  vouchers, account changes). Old clients that do not send limited-use tokens are blocked once
  it is enforced: ship the client change first.

## Backend: HTTP endpoints and webhooks
- App-facing HTTP functions verify the header themselves:
```ts
const token = req.header("X-Firebase-AppCheck");
if (!token) { res.status(401).end(); return; }
const claims = await getAppCheck().verifyToken(token /*, {consume: true} */);
// with consume: true, reject when claims.alreadyConsumed
```
- Webhooks from vendors never carry App Check; verify their signature instead.

## Firestore, Storage, Auth and other services
- Enforcement is switched on per product in the console (Security > App Check > product >
  Enforce). It can take up to 15 minutes to take effect, and then **all** unverified requests to
  that product are rejected, including older app versions without the SDK.
- Before enforcing, read the product's request metrics: verified, outdated client (likely an
  older app version without App Check), unknown origin, invalid. Mostly verified → enforce.
  Many outdated clients → wait for adoption or raise the minimum app version first
  (`api-contracts`).
- App Check protects the client SDK paths. Backend code using the Admin SDK authenticates with
  service credentials (inference: not affected by product enforcement; confirm in the docs
  before relying on it).

## Failure modes
| Symptom | Likely cause |
|---|---|
| Works in debug, fails in release | release provider not registered in the console, or the app's integrity check fails on that device |
| CI or emulator tests fail after enforcement | debug token missing or not registered for that app id |
| Spike of `outdated client` | older versions still in use: do not enforce yet |
| Replay-protected call rejected | client not sending limited-use tokens, or token verifier role missing |

## Checklist
- [ ] All apps registered with their providers; debug tokens named and listed.
- [ ] SDK activated in every flavor before other Firebase calls.
- [ ] Metrics reviewed and decision recorded (date, shares) before each enforcement.
- [ ] Callables enforced (through a shared options object if the project has one; otherwise on every client-facing callable); HTTP endpoints verify the header.
- [ ] Replay protection only where justified; client sends limited-use tokens first.
- [ ] No debug token in source, logs or production.

## Related skills
`bff-callable-pattern`, `api-contracts`, `firebase-gcp`, `flutter-flavors`, `secrets-and-config`,
`mobile-security-masvs`.
