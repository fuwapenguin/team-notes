---
name: firestore
description: Firestore data modelling and server-side access for Team Notes Cloud Functions - collection layout and naming, the multi-tenant workspace pattern, batches vs transactions and their limits, timestamps, run/status records, and the security rules for server-written data. Use when adding collections, writing queries, modelling data or doing multi-document writes in functions/.
user-invocable: false
---

# Firestore (backend)

## Location
- The Firestore location is fixed at creation; keep Functions in a matching region
  (`europe-west4`) to cut latency and keep data residency claims true.
- A new third-party integration that receives personal data needs a privacy check (DPIA / transfer
  assessment) before it ships.

## Collections
- Keep a table of collections (path, purpose, who writes) in the repo docs; update it with the
  constants file.
- Names come from `COLLECTIONS` in `constants/firestore_collections.ts`. Never hardcode
  `"users"`. The client's database constants mirror this file: change both in the same PR (drift
  corrupts silently).
- Pick one naming convention for multi-word collections and fields and keep it (camelCase matches
  Dart/TS models). Field names match the client model exactly.
- No PII in document ids. Use generated ids (`collection(...).doc()`) or the auth uid.

## Multi-tenancy: the workspace pattern
One user, many workspaces, a role per workspace. Membership lives either under the workspace
(`workspaces/{id}/members/{userId}`, default) or in a top-level join collection; see
`account-management` for the trade-off, role rules and the `assertMember` helper. Tenant-owned
data sits under the workspace (`workspaces/{id}/<things>/{thingId}`) or carries `workspaceId`
on every doc plus a matching rule.

## Batches and transactions
Any write touching more than one related document is atomic.

**Batch** (no read needed):
```ts
const db = getFirestore();
const batch = db.batch();
const wsRef = db.collection(COLLECTIONS.WORKSPACES).doc();
batch.set(wsRef, {displayName, status: "active", dateCreated: FieldValue.serverTimestamp()});
batch.set(wsRef.collection(COLLECTIONS.MEMBERS).doc(uid), {userId: uid, role: "owner"});
await batch.commit();
```

**Transaction** (the write depends on a read: counters, role flips, handle claims):
```ts
await db.runTransaction(async (tx) => {
  const member = await tx.get(memberRef);
  if (!member.exists) {
    throw new HttpsError("permission-denied", "Not a member.", { code: ERROR_CODES.TN_NOT_MEMBER });
  }
  tx.update(memberRef, {role: "admin", dateModified: FieldValue.serverTimestamp()});
});
```
All reads before any write inside a transaction. Keep transactions short.

**Limits** (verified 2026-10-09 on firebase.google.com; re-check before relying on them):
max API request 10 MiB; transaction time limit 270 s with 60 s idle expiry; lock deadline 20 s;
max 500 field transforms on one document per commit; 1 MiB per document. The docs warn that a
batch with hundreds of documents can exceed the transaction size through index updates. For
migrations and bulk updates, write in chunks (or use `BulkWriter`, which is not atomic) and make
the job resumable.

## Timestamps
- Stored timestamps: `FieldValue.serverTimestamp()` (`dateCreated`, `dateModified`, `lastSeen`,
  `lastRunAt`). Never `new Date()` / `Date.now()`; the function clock is not the source of truth.
- Computed instants (expiry, deadlines): `Timestamp.fromMillis(Date.now() + ttlMs)`.

## Run / job records
Long or async work gets a status document (e.g. `workspaces/{id}/runs/{runId}`):
`type`, `requestedBy`, `status` (`pending | running | succeeded | failed | cancelled`),
`inputSnapshot` (validated input; strip PII and reference the source doc instead), `resultRef`,
`errorCode`, `dateCreated`, `dateModified`. Work that outlives a callable's timeout fans out to
Cloud Tasks or Pub/Sub keyed by `runId`.

## Security
- Clients never get `.write` on server-owned docs (workspaces, members, runs, logs). Mutations go
  through callables; rules allow reads of what the user is a member of, and `allow write: if false`
  on backend-only collections.
- The Admin SDK bypasses rules, so every callable enforces auth, membership and role itself, and
  rules mirror the same checks for client reads.
- Verify membership before any tenant-scoped operation.
- Right to erasure: every collection with personal data has a deletion or anonymisation path.
- No PII in logs: log ids and error codes only.
- Rules and indexes live in `firestore.rules` / `firestore.indexes.json`; every new query shape
  that needs a composite index gets it added there in the same PR.

## Data ownership
Data mastered by an external system (POS, ERP, CRM, payment provider) is read and cached, not
copied into Firestore as authority. See `firestore-data-ownership`.

## Related skills
`account-management`, `firestore-trigger-pattern`, `firestore-data-ownership`, `audit-logging`,
`write-tests` (online tests assert real Firestore state).
