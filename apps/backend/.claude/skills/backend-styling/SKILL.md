---
name: backend-styling
description: Structure and conventions for the TypeScript Cloud Functions backend of Team Notes - folder layout, index.ts (initializeApp, setGlobalOptions, explicit exports), the canonical onCall shape, region, logging, constants, secrets binding, cold-start singletons and deploy discipline. Use when writing, refactoring or reviewing any code under functions/. For pure lint/format/JSDoc rules see styling-and-linting.
user-invocable: false
---

# Backend styling (Cloud Functions, TypeScript)

Firebase Cloud Functions **2nd gen**, TypeScript `strict`, Node.js runtime from the supported
list (see "Runtime" below). Region `europe-west4`. Formatting and ESLint/JSDoc rules live in
the `styling-and-linting` skill; this skill is about structure and shape.

## Hard rules
1. TypeScript only. No new `.js` source files (a legacy JS codebase: follow its existing style, migrate when touched with approval).
2. 2nd-gen APIs only. Never `firebase-functions/v1` or `functions.https.onCall`. Import from the path the repo already uses consistently: `firebase-functions/https` (v6+ alias, current docs) or `firebase-functions/v2/https`. Do not mix both in one repo.
3. ESM `import`/`export` syntax, never `require`. Under `module: NodeNext` the extension rule follows `package.json`: an ESM package (`"type": "module"`) needs `.js` on relative imports (`"./helpers/foo.js"`); a CommonJS package (no `"type"`) needs none. Follow the existing files.
4. Region and global caps set ONCE in `index.ts` via `setGlobalOptions`. Never repeat the region per function unless a function must deliberately run elsewhere, e.g. a service it depends on is not offered in that region (comment why).
5. `initializeApp()` from `firebase-admin/app` exactly once, in `index.ts`. Use the modular entry points (`firebase-admin/app`, `/firestore`, `/auth`, `/storage`, `/functions`); firebase-admin 14 removed the namespaced `admin.*` API.
6. Every callable: auth → validate (Zod) → authorise → work → typed result. See `bff-callable-pattern`.
7. Every thrown error is an `HttpsError` with a `{ code: ERROR_CODES.TN_* }` detail. Never `throw new Error(...)` to the client. See `exception-handling`.
8. Collection names via `COLLECTIONS.*`, error codes via `ERROR_CODES.*`. No string literals.
9. Secrets via `defineSecret` + `secrets: [...]`, never `process.env`. See `secrets-and-config`.
10. `cd functions && npm run typecheck` (lint) and `npm run build` pass before a task counts as done. A lint error blocks deploy only when `firebase.json` `predeploy` runs lint; if it does not, run lint yourself before a deploy.

## Folder layout (`functions/src/`)
```
index.ts        initializeApp, setGlobalOptions, explicit exports
constants/      firestore_collections.ts, <prefix>_error_codes.ts, secrets.ts
helpers/        zod_helper.ts (validateData) and shared utilities
schemas/        Zod schemas, one file per domain
<domain>/       callables + triggers grouped by feature (barrel index.ts optional)
__tests__/      offline tests mirror src/; online/ (emulator) and rules/ subtrees
```
Files `snake_case.ts`. Classes/interfaces/types `PascalCase` (no `I` prefix). Functions and
variables `camelCase`. True constants `UPPER_SNAKE_CASE`.

## index.ts
```ts
import {initializeApp} from "firebase-admin/app";
import {setGlobalOptions} from "firebase-functions";

initializeApp();
setGlobalOptions({region: "europe-west4", maxInstances: 10});

export {createWorkspace} from "./workspace/workspace_callables.js";
export {onOrderCreated} from "./orders/order_triggers.js";
```
- Prefer **explicit named exports** over `export *` barrels: an unfinished module cannot be deployed by accident. If the repo already uses feature barrels, every new function still has to be reachable from `index.ts`.
- `maxInstances` in global options is a cost guardrail. Override per function once traffic is known (high-traffic callable: more; one-off migration: `maxInstances: 1`).
- Do not read parameters or secrets at module scope: deploy-time code analysis runs before values exist and fails the deploy. Use `onInit()` or read inside the handler.

## Canonical onCall
```ts
import {onCall, HttpsError} from "firebase-functions/https";
import * as logger from "firebase-functions/logger";
import {getFirestore, FieldValue} from "firebase-admin/firestore";
import {validateData} from "../helpers/zod_helper.js";
import {ERROR_CODES} from "../constants/error_codes.js";
import {COLLECTIONS} from "../constants/firestore_collections.js";
import {renameItemSchema} from "../schemas/item_schemas.js";

export const renameItem = onCall({enforceAppCheck: true}, async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Sign-in required.", { code: ERROR_CODES.TN_NOT_AUTHENTICATED });
  }
  const data = validateData(renameItemSchema, request.data);
  const ref = getFirestore().collection(COLLECTIONS.ITEMS).doc(data.itemId);
  const snap = await ref.get();
  if (!snap.exists) {
    throw new HttpsError("not-found", "Item not found.", { code: ERROR_CODES.TN_ITEM_NOT_FOUND });
  }
  if (snap.get("ownerId") !== request.auth.uid) {
    throw new HttpsError("permission-denied", "Not allowed.", { code: ERROR_CODES.TN_NOT_OWNER });
  }
  await ref.update({name: data.name, dateModified: FieldValue.serverTimestamp()});
  return {success: true};
});
```
- Return plain JSON objects. No class instances, no `Date` (ISO string or epoch millis).
- `request.data` is never used after validation (`validateData` here; the project's existing helper if it has another); only the parsed value.
- Authorisation (ownership, membership, role) is checked server-side even if Firestore rules also check it: the Admin SDK bypasses rules.
- `enforceAppCheck`: on for every client-facing callable. If the project gates it per environment (e.g. dev without App Check), the switch is a param, logged once at startup, never silently off in prod.

## Other function types
- **Webhooks** (`onRequest`): verify the provider signature on `req.rawBody` first, then validate the parsed body. No App Check (the caller is the provider).
- **Scheduled** (`onSchedule`): always pass an explicit `timeZone: "Europe/Amsterdam"`; never rely on server-local time. Use one date library (e.g. luxon) with explicit zones for date math.
- **Firestore / Storage triggers**: see `firestore-trigger-pattern`, `storage-trigger-pattern`.
- **Blocking auth triggers**: see `authentication`.
- Prefer `onCall` over `onRequest` for app traffic; `onRequest` only for webhooks or public HTTP that genuinely needs it.

## Logging
- `import * as logger from "firebase-functions/logger"`; `logger.info/warn/error`, not `console.*`.
- Log IDs and error codes, never PII, tokens, secrets, prompt text or raw provider errors.
- `logger.error(message, {ids..., code})` before rethrowing as `HttpsError`.

## Firestore usage
- `FieldValue.serverTimestamp()` for stored timestamps; never `new Date()`.
- Multi-document writes are atomic (batch or transaction) or have explicit rollback. See `firestore`.
- Field names match the client model exactly (camelCase). `COLLECTIONS` mirrors the client constants: change both in the same PR.

## Idempotency
A callable the client can retry must be idempotent: check existing state (or an idempotency key) before doing work, and return the stored result on a repeat. See `bff-callable-pattern`.

## Cold start and singletons
Expensive clients (AI SDKs, HTTP clients with keys) are created lazily inside the handler path and cached:
```ts
let client: SomeSdk | undefined;
export function sdk(): SomeSdk {
  client ??= new SomeSdk({apiKey: someApiKey.value()});
  return client;
}
```
`.value()` only inside a function that lists the secret in `secrets: [...]`.
Use native `fetch` (Node 18+) for HTTP; no axios unless the repo already depends on it.

## Runtime
Use a Node.js version that is **supported** on the Cloud Run functions runtime table
(docs.cloud.google.com/functions/docs/runtime-support). As of 2026-12-08: Node 26, 24 and 22
supported (22 deprecated 2027-04-30), Node 20 and older decommissioned. firebase-admin 14 needs
Node 22 or newer (`engines`). Set it in
`package.json` `engines.node`; a runtime in `firebase.json` wins over `engines`. Re-check the table
before bumping.

## Comments
None by default. One short line only for a non-obvious why (a provider quirk, a compliance
reason). No comment that names a task, phase or ticket. JSDoc where the lint config requires it
(see `styling-and-linting`).

## Deploy
```bash
npm --prefix functions/ run build && npm --prefix functions/ run lint
firebase deploy --only functions --project <project-id>
```
Always pass `--project` explicitly; never rely on the active CLI project. Production ids:
`none` (deploy only with the owner's go).

## Anti-patterns
- `process.env.SOME_KEY` for a secret, or a missing `secrets: [...]` for a secret the handler reads.
- Region repeated per function without a commented reason, or forgotten when no global options exist (defaults to `us-central1`).
- No Zod schema on input; using `request.data` directly.
- Generic `HttpsError("internal", "...")` without the project's error code in `details.code`.
- One big try/catch that remaps typed `HttpsError`s to `internal` (rethrow `HttpsError` as is).
- Inline collection names; inline error strings.
- Two Firestore reads per auth check on a hot path: move org-level roles to custom claims (see `authentication`).
- Logging personal data.

## Related skills
`styling-and-linting`, `bff-callable-pattern`, `zod-validation`, `exception-handling`,
`secrets-and-config`, `firestore`, `write-tests`, `run-tests`.
