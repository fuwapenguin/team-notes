---
name: bff-callable-pattern
description: The standard shape for every onCall function in the Team Notes backend-for-frontend - auth, App Check, Zod validation, ownership/membership, idempotency keys, transactional or compensated multi-step writes, typed errors, safe responses - plus the client-side httpsCallable pattern. Use when adding or reviewing any Cloud Function the app calls.
user-invocable: false
---

# BFF callable pattern

Every callable follows one shape, so auth, validation, idempotency and error mapping are never
skipped. Style and layout: `backend-styling`.

## The shape
```ts
export const addItemToCart = onCall(
  {enforceAppCheck: true, secrets: [/* only what this function reads */]},
  async (request) => {
    // 1. Auth first.
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Sign-in required.", { code: ERROR_CODES.TN_NOT_AUTHENTICATED });
    }
    // 2. Validate (Zod) - see zod-validation. Includes the idempotency key.
    const input = validateData(addItemSchema, request.data);

    // 3. Authorise: ownership / membership of every id in the input (no IDOR).
    await assertCartOwner(input.cartId, request.auth.uid);

    // 4. Idempotency: a repeat of this key returns the stored result.
    const done = await findIdempotentResult(input.idempotencyKey, request.auth.uid);
    if (done) return done;

    // 5. Work: transactional, or with compensating cleanup.
    const result = await db.runTransaction(async (tx) => { /* reads, then writes, then store the key result */ });

    // 6. Plain data out: no secrets, no provider internals, no other users' data.
    return result;
  },
);
```

## Rules
- **Auth before anything.** Any callable that returns or mutates user, customer or order data
  checks `request.auth`, then ownership/membership for every id it receives.
- **App Check** (`enforceAppCheck: true`) on client-facing callables. If a project rolls it out
  later (keys not provisioned yet), track that as an open item; production launches enforced.
  Internal diagnostics may require only `request.auth` plus an admin claim.
- **Guests**: if anonymous users may call, use Firebase Anonymous Auth so `request.auth` still
  exists; never make a mutating callable fully unauthenticated.
- **Idempotency** on every mutation the client can retry (create, add, submit, pay, settle):
  - the client generates the key (UUID) once per user intent and resends it on retry;
  - the server stores `{uid, result, dateCreated}` under `COLLECTIONS.IDEMPOTENCY_KEYS/{key}` in
    the same transaction as the work, scoped to the caller (a key from another user is rejected);
  - a repeat returns the stored result; double-submit never double-charges or double-adds;
  - expire keys with a TTL policy.
- **Multi-step writes** (Storage upload then Firestore write, or two collections) are one
  transaction, or have explicit compensating cleanup on failure (delete the orphan).
- **Typed errors only**: `HttpsError` with `TN_*` in the project's error-code field `details.code`. Map upstream
  provider rejections to project codes; never forward raw provider text (`exception-handling`).
- **Responses** never contain secrets, provider credentials or internal ids the client does not
  need.
- **External system of record**: read live or from a TTL cache, never from a Firestore mirror
  (`firestore-data-ownership`).
- **Rate limits** on expensive or abusable callables (per uid / per IP-hash counter).

## Checklist
- [ ] Auth check first; ownership/membership verified for every id.
- [ ] Zod validation; App Check enforced where client-facing.
- [ ] Idempotency on retryable mutations, scoped to the caller.
- [ ] Multi-step write transactional or compensated.
- [ ] Typed `HttpsError` with a project code; nothing sensitive in the response.
- [ ] Offline tests for auth, validation, authorisation, happy path, failures, idempotent repeat
      (`write-tests`).

## Related skills
`backend-styling`, `zod-validation`, `exception-handling`, `secrets-and-config`,
`firestore-data-ownership`.
