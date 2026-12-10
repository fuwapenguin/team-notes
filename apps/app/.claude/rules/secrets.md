---
paths:
  - "../backend/functions/**"
---

# Secret management: must-read rules

You are touching code that reads or holds credentials. Mistakes here leak production secrets into
git, logs or error responses. Rotation steps: the `secret-rotation` skill.

## Secret Manager, never `process.env`
```ts
const mailerKey = defineSecret("MAILER_API_KEY");   // declared once in the secrets constants file
export const sendEmail = onCall({...CALLABLE_OPTIONS, secrets: [mailerKey]}, async (req) => {
  const key = mailerKey.value();                    // inside the handler, never at module load
});
```
- Every secret a function uses is listed in its `secrets: [...]`, so access is explicit and
  reviewable. Name what each secret backs where it is declared.
- A new secret value takes effect only after redeploying every function that binds it.

## Never in git
- `.env*`, service-account JSON, `token.txt`, `.firebaserc` and flavor options files are protected
  by the protect-secrets hook. Never commit or paste a secret.
- A committed secret is an incident: rotate it first, then purge history (`git filter-repo`/BFG),
  and tell `the owner`.
- Inside Cloud Functions the Admin SDK uses the function's own service account; no JSON file. A
  local script that needs one reads it via `GOOGLE_APPLICATION_CREDENTIALS` from the operator's
  shell, with the file outside the repo.

## Never in logs or responses
- No API keys, service-account JSON, tokens (invite, reset, session, intake) or credentialed URIs
  in a log line. Log `hasKey: !!value`-style shapes and document IDs.
- `HttpsError` messages and details reach the client: a standard code and a generic message only,
  never a secret or a provider's raw error text.

## HTTP endpoints
`onRequest` functions declare an explicit CORS origin allow-list; never `origin: true` on a
state-mutating endpoint.

## Token-as-authorization endpoints
Opaque random tokens (at least 128 bits, base64url), server-side expiry, single-use marked in the
same transaction as the action, one error shape and timing for missing/expired/consumed, never
logged.

## Review
Secret Manager logs every access. Review it periodically: a function reading a secret it doesn't
need is dead code or privilege creep.
