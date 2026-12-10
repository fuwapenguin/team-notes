---
name: secrets-and-config
description: Secrets and per-environment config for the Team Notes Cloud Functions backend - defineSecret (Secret Manager) vs defineString/defineInt params, binding secrets per function, the no-default rule for environment URLs, .env files per project, reading values only at runtime, rotation, and what must never hold a secret. Use when adding a secret, API key, webhook signing key or environment value to the backend.
user-invocable: false
---

# Secrets and config

The backend is the only holder of third-party credentials. All of them live in Google Secret
Manager and are declared in one file (`constants/secrets.ts`). A secret in the client build, a
log, a response, a test fixture or `process.env` is a security defect.

## defineSecret vs defineString
```ts
import {defineSecret, defineString} from "firebase-functions/params";

export const paymentApiKey = defineSecret("PAYMENT_API_KEY");     // genuine secret
export const webhookSigningKey = defineSecret("WEBHOOK_SIGNING_KEY");
export const upstreamBaseUrl = defineString("UPSTREAM_BASE_URL");  // non-secret, per environment
export const appBaseUrl = defineString("APP_BASE_URL");
```
- `defineSecret`: API keys, signing keys, SMTP passwords, DSNs, hashing salts. Resolved from
  Secret Manager, readable only in functions that bind it.
- `defineString` / `defineInt` / `defineBoolean`: non-secret config (base URLs, location ids,
  feature switches).
- `functions.config()` is deprecated (since firebase-functions 6.0.0; per the Firebase docs, new
  deployments using it fail after March 2027). Migrate any remaining use to params.

## Binding
```ts
export const createPayment = onCall(
  {secrets: [paymentApiKey], enforceAppCheck: true},
  async (request) => {
    const key = paymentApiKey.value();
    // ...
  },
);
```
- Only functions that list a secret in `secrets: [...]` can read it. Keep the list minimal per
  function.
- Call `.value()` inside the handler (or `onInit()`), never at module scope: deploy-time analysis
  runs before values exist and the deploy fails, and secrets are not bound outside the function.
- Lazily created SDK clients read the key on first use inside the handler (`backend-styling`).

## The no-default rule
Environment-specific values (upstream base URLs, redirect hosts, project-scoped ids) have **no
default**. A default lets a staging deploy silently call production or redirect a checkout to the
production host. Treat empty as a hard failure:
```ts
const base = upstreamBaseUrl.value();
if (!base) {
  throw new HttpsError("failed-precondition", "Service not configured.", { code: ERROR_CODES.TN_CONFIG_MISSING });
}
```
The deploy CLI blocks until every param without a default has a value, which is the point.

## Setting values
```bash
firebase functions:secrets:set PAYMENT_API_KEY --project <project-id>     # per environment
firebase functions:secrets:access PAYMENT_API_KEY --project <project-id>  # only when debugging, never paste output
```
- Non-secret params: `functions/.env.<project-id>` files per environment (committable when
  they hold no secrets) or the CLI prompt at deploy time.
- Always pass `--project` explicitly. Production ids (`none`) only with
  the owner's go.
- After rotating a secret, redeploy the functions that bind it so new instances pick up the new
  version; then disable the old version.

## Hard rules
- Never `process.env.SOME_SECRET`; always `defineSecret(...).value()`.
- Never a secret in a response, analytics event, log line, error message, test fixture or
  committed file. Tests mock the secrets module in `setup.ts`.
- Never copy values from local credential notes into code; reference the secret name only.
- Log the fact of a config error, never the value.
- Never take a credential from another project; ask the owner.

## Checklist
- [ ] Secret via `defineSecret`, config via `defineString`, both in the secrets/config module.
- [ ] Environment-specific values have no default; empty is a hard failure.
- [ ] Every function that reads a secret lists it in `secrets: [...]`.
- [ ] `.value()` only at runtime.
- [ ] Nothing sensitive client-side, logged or committed.

## Related skills
`backend-styling`, `bff-callable-pattern`, `genkit-ai`, `email-templates`.
