---
paths:
  - "functions/src/**"
  - "functions/*.ts"
  - "functions/*.js"
---

# Backend (Cloud Functions): must-read rules

Firebase Functions v2. Projects: non-prod `demo-team-notes`, prod `none`. Detail:
the `backend-styling`, `bff-callable-pattern`, `zod-validation`, `error-handling`,
`secrets-and-config` and `firestore-security-patterns` skills.

## Every callable, in this order
1. Auth: `requireAuth(request)` / explicit `request.auth` null check, plus an ownership or
   membership check for any id it receives (no IDOR). A public callable authenticates by an opaque
   token instead and says why at the call site.
2. Validate `request.data` with a schema (Zod; Joi in legacy JS) before using it, through the
   project's shared helper (e.g. `validateData(schema, request.data)`) if it has one; otherwise follow
   its existing validation helper. Never hand-roll validation or trust the client.
3. Options: if the project has a shared callable options constant, spread it (App Check enforcement
   lives in ONE place) and never inline `enforceAppCheck`; otherwise follow how existing callables set
   App Check. An exception carries a one-line why and a launch-checklist entry.
4. Retryable mutations with side effects (mail, charge, ID allocation) take an idempotency key
   checked and written inside a transaction.
5. Multi-document writes use `runTransaction` (all reads before writes) or explicit rollback.

## Errors
- Throw only `HttpsError(<standard code>, <short developer message>, <details>)`, where `details`
  carries the project's typed error-code field (`{ code: ERROR_CODES.X }`).
  Never a plain `Error`, never a bare `internal` without that error code,
  never re-map typed errors to `internal`.
- `message` is not user-facing; the client maps `details.code` to a localized
  string. A new error code gets its client mapper case in the same change.
- Never forward third-party error text or anything secret in an `HttpsError`.

## Constants and data
- Collections via `COLLECTIONS.*`, error codes via `ERROR_CODES.*`. A new one is added to the
  client's mirror constants in the same change.
- firebase-admin through its modular entry points (`firebase-admin/app`, `/firestore`, `/auth`,
  `/storage`, `/functions`); firebase-admin 14 removed the namespaced `admin.*` API.
- With a named Firestore database, every read/write goes through the project's `getDb()`; never
  a bare `getFirestore()` without the database id.
- Region set once in `index.ts` (`setGlobalOptions`). Override per function only where a service it
  depends on is not offered in that region, with a comment saying why.
- One clock per field: `FieldValue.serverTimestamp()` or a computed date, never mixed.
- Audit/append-only collections are never updated or deleted from backend code: the admin SDK
  bypasses rules, so the discipline is ours.
- A new client-reachable write path ships with matching rules and a rules test; backend-owned
  collections get `allow write: if false`.
- Third-party systems that are the source of truth are cached with a TTL, never duplicated.
  Tolerate unknown response fields. Money in integer minor units.

## Secrets and config
- `defineSecret` (declared once in the secrets constants file) and bound in the function's
  `secrets: [...]`; `.value()` read inside the handler, never at module load. Never `process.env`
  for a secret.
- A new secret value takes effect only after redeploying the functions that bind it.
- Env-specific URLs/params have no default; empty is a hard failure.
- External clients (mail transporter, SDK clients) are created lazily and cached at module scope.

## Bearer tokens (invites, intake links, resets)
- Opaque, at least 128 random bits. Unknown, expired, revoked and consumed tokens return the same
  error shape and timing.
- Lookup, expiry, membership/email check, the action, and mark-consumed in ONE transaction.
- Never log a token, not even a slice; log a non-secret ID or a redacted form.

## Logging and style
- `logger.*`, not `console.log`. IDs and codes only: no names, emails, phones, tokens or generated
  content in logs.
- No `any`; use `unknown` and narrow with the schema. Under NodeNext, relative imports end in `.js`
  in an ESM package (`"type": "module"`) and carry no extension in a CommonJS one.
- `npm run lint` and `npm run build` clean before ending the turn. No task/ticket ids in comments.
- Any AI/LLM or other processor of personal data: confirm hosting region and the privacy
  assessment first (`privacy-and-compliance` skill).

## Deploy
Dev through CI or an explicit `--project <dev id>`. Never deploy to `none` without
`the owner` approving that exact command: protect-prod has no override, it asks `the owner` (and
blocks outright in bypass or auto mode). `--force` deletes functions removed from
source without asking.
