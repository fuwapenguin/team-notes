---
name: account-management
description: Backend patterns for user profiles, organisations/workspaces (tenants) and memberships with roles in Team Notes - data model choices, atomic creation of a workspace with its owner, role-change rules, membership checks, audit fields and erasure cascades. Use when working on profile completion, workspace/tenant creation, membership or role logic.
user-invocable: false
---

# Account management (users, workspaces, memberships)

One human account can belong to many workspaces (tenants: organisations, businesses, projects,
clients) with a different role in each. The backend owns every write to these documents.

## Data model: pick one membership layout and keep it
| Layout | Path | Use when |
|---|---|---|
| Subcollection | `workspaces/{workspaceId}/members/{userId}` | Default. Simple rules (`members/{request.auth.uid}` exists), member list is one scan. A user's workspaces via a collection-group query on `members` filtered by `userId`. |
| Top-level join | `workspace_members/{id}` with `userId`, `workspaceId`, `role` | Existing repos that already use it. Query `where("userId", "==", uid)`. |

Denormalised index (`users/{userId}/memberships/{workspaceId}` or a `memberIds` array on the
workspace) only when profiling proves the query is too slow, and then it is written in the SAME
batch/transaction as the membership doc. A stale mirror is a bug.

Member doc fields: `userId`, `role`, `addedBy`, `dateCreated`, `dateModified`.
Roles: an explicit enum (e.g. `owner | admin | editor | viewer`). Keep the enum in one constants
file mirrored by the client.

## User profile
- The user doc is provisioned by the `beforeUserCreated` blocking trigger with
  `onboardingStatus: "incomplete"` (see `authentication`); the client then calls a
  `completeUserProfile` callable (Zod schema) that sets the remaining fields and
  `onboardingStatus: "complete"`.
- Calling it twice throws `failed-precondition` with `TN_PROFILE_ALREADY_COMPLETED`.
- User-chosen public identifiers (usernames, workspace handles): see `handle-validation`.
  Internal tools without public handles skip that entirely.

## Workspace creation (atomic)
1. Auth check; validate input (Zod).
2. Check the caller may create workspaces (custom claim or parent-organisation role).
3. Handle uniqueness / enrichment (geocoding, registry lookups) BEFORE the write.
4. In ONE batch or transaction: the workspace doc + the caller's member doc with `role: "owner"`
   (+ any handle reservation doc). A workspace without an owner is a bug.

```ts
const db = getFirestore();
const batch = db.batch();
const wsRef = db.collection(COLLECTIONS.WORKSPACES).doc();
batch.set(wsRef, {
  displayName, status: "active",
  dateCreated: FieldValue.serverTimestamp(), dateModified: FieldValue.serverTimestamp(),
});
batch.set(wsRef.collection(COLLECTIONS.MEMBERS).doc(uid), {
  userId: uid, role: "owner", addedBy: uid,
  dateCreated: FieldValue.serverTimestamp(), dateModified: FieldValue.serverTimestamp(),
});
await batch.commit();
```
Use a transaction instead of a batch when the write depends on a read (handle claim, quota).
Seed/bootstrap tenants with a one-off migration script, not a callable.

## Roles and membership checks
- Every workspace-scoped callable reads the caller's member doc first and throws
  `permission-denied` with `TN_NOT_MEMBER` on a miss, and
  `TN_ROLE_INSUFFICIENT` when the role is too low. Put this in one helper
  (`assertMember(workspaceId, uid, minRole?)`), not copy-pasted.
- Only `owner` grants or revokes `owner`; `admin` manages lower roles. Never let the last owner
  leave or be demoted (ownership transfer is its own flow).
- Role changes read and write inside a transaction.
- Enforce in the callable AND in Firestore rules (rules deny client writes to member docs).

## Audit and timestamps
- `FieldValue.serverTimestamp()` for `dateCreated` / `dateModified`; never `new Date()`.
- Write the acting user id into `addedBy` / `modifiedBy` on membership and role changes. For a
  full activity log see `audit-logging`.

## Deletion and erasure
- Every user-scoped document needs a deletion path. Account deletion cascades: memberships,
  denormalised mirrors, user-owned files; never leave dangling member docs.
- Chunk large cascades into several batches/transactions (check the current documented Firestore
  limits: 10 MiB per request; large batches can also exceed the transaction size via index
  updates). `BulkWriter` suits big fan-out deletes.
- Shared records that must survive (audit rows) are anonymised, not deleted (see `audit-logging`).

## Rules of thumb
1. Collection names through `COLLECTIONS`; mirror changes in the client constants in the same PR.
2. No PII in logs: ids and error codes only.
3. Store handles lowercase.
4. No PII in document ids (no email as id); use generated ids or the auth uid.

## Related skills
`authentication`, `firestore`, `handle-validation`, `audit-logging`, `exception-handling`.
