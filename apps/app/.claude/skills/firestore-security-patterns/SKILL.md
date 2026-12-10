---
name: firestore-security-patterns
description: Firestore and Cloud Storage security-rules conventions for Team Notes — helper discipline (isSignedIn, isOwner, membership, admin), the rule patterns every collection must use (scoped CRUD, required fields, append-only, backend-only, self-service with field whitelist, value-validated update, participants-only), get() budget, query/rule pairing, Storage path scoping, emulator tests and per-project deploys. Use when writing, reviewing or debugging firestore.rules or storage.rules, when adding a collection or query, or when a write is mysteriously denied.
---

# Firestore and Storage security patterns

The rules files (`firestore.rules`, `storage.rules`, `firestore.indexes.json`; next to `firebase.json`, often the backend repo root, not `../backend/functions/`) are the perimeter. Every client-side check above them is UX. Every collection block reuses the helper functions at the top of the file in a predictable shape; handwritten one-off rules are where bugs hide.

The rules file is the source of truth. Re-read its helper section before relying on anything here, and verify which helpers actually exist (a helper this skill mentions may not be in this project).

Read alongside `privacy-and-compliance` (data categories) and `firebase-gcp` (project ids, deploy safety).

## Principles

1. **Default deny.** A path with no matching `allow` is denied. A collection is client-accessible only where a rule explicitly and narrowly allows it.
2. **Overlapping matches OR together.** If any matching rule allows, access is granted. A granting wildcard (`match /{document=**}` / `match /{allPaths=**}` with anything other than `if false`) opens every path nobody thought about. Never add one.
3. **Rules reject; they do not filter.** A query that could return a document the caller may not read fails with `permission-denied`; Firestore does not narrow the result set. Every query carries a `where` that mirrors its rule (see below).
4. **Admin SDK bypasses rules.** Cloud Functions and backend services write with the Admin SDK, so `allow write: if false` means "backend-only", not "nobody".
5. **An open rule is a live vulnerability.** `allow read, write: if true`, or a bare `isSignedIn()` on per-user or per-tenant data (any signed-in user reads anyone's doc: IDOR), is a launch blocker even if it is "temporary". Do not build a feature that relies on ownership enforcement that is not in the rules yet; the rule and the matching query land in the same change.
6. **Client validation is UX only.** The rules are the second line of defence and must hold against a client that skips the form.

## Helpers

| Helper | Checks | Cost |
|---|---|---|
| `isSignedIn()` | `request.auth != null`. The only place that expression may appear. | 0 reads |
| `isOwner(uid)` | `isSignedIn() && request.auth.uid == uid`. Always include `isSignedIn()`. | 0 reads |
| `isMember(scopeId)` | Caller's uid is in the scope doc's `memberIds` (tenant, workspace, team, project). | 1 `get()` |
| `roleOf(scopeId, uid)` | Role from a members subcollection doc. | 1 `get()` |
| `isAdmin()` | Prefer a custom claim: `request.auth.token.admin == true`. | 0 reads |
| `isActive()` | Caller's account status is not suspended/banned. | 1 `get()` |

Rules for helpers:

- **Use `isSignedIn()`, never inline `request.auth != null`**, so future hardening (e.g. requiring `request.auth.token.email_verified == true`) is a one-place change.
- **Admin via custom claim, not a document field.** A claim costs zero reads and can only be set server-side (`getAuth().setCustomUserClaims` from `firebase-admin/auth`), so self-promotion is impossible. A role stored on the user doc is only safe if that field is protected (see Pattern E). Claims are cached in the ID token until refresh: after granting or revoking, force a token refresh or revoke refresh tokens.
- **Admin grants are audited.** The provisioning callable is gated by its own authorization check, writes an audit entry for every grant/revoke, and the first admin is bootstrapped by a reviewed script.
- **Dead-gate gotcha.** A helper that compares against a value that does not exist (e.g. a role enum with no `admin` value, a claim nobody has been granted) silently returns `false`. Every rule gated only by it is effectively backend-only. Check the enum/claim exists before gating a new rule on it.
- **Global bypass helpers are cross-tenant holes.** A "staff can see everything" helper becomes a cross-tenant bypass in a multi-tenant model. Do not use it in new rules; route platform-admin access through audit-logged callables instead.
- **Guard reads of the caller's own doc with `exists()`.** Right after sign-up the user doc may not exist yet; a `get()` on a missing doc errors and denies. Return a safe default (`[]`, `null`) when it is missing.
- **Account status.** Where users can be suspended or banned, creates and updates also require `isActive()`; reading auth alone lets a banned user keep writing.

## get() budget

- A rule evaluation may make at most **10** `get()`/`exists()` calls for single-document requests and queries, **20** for batched writes and transactions. Each is a billed read plus latency. Count before adding one; helpers that call helpers add up.
- **Order conditions so cheap checks short-circuit.** `isOwner(resource.data.userId) || isAdmin()` pays for no read when the owner check passes; the reverse order always pays. Rules are not reordered for you.
- Compose around a single membership `get()`. Move checks like "project is active" into app logic or a dedicated subset collection instead of a second `get()`.
- Storage rules that call `firestore.get(...)` are billed per object access. For images rendered in a list, decide deliberately between per-object ownership and "any signed-in user may read".
- **A Storage rule may read at most two Firestore documents per evaluation** ("No more than two Firestore documents may be accessed in a single Rules evaluation", firebase.google.com/docs/storage/security/rules-conditions). A third read errors the evaluation, so the request is refused even when a later condition would allow it. Count every `firestore.get`/`firestore.exists` a path can reach, helpers included, and put the check that most callers pass first. The Storage emulator does not evaluate `firestore.*` calls, so a rules test cannot catch this; a live read on a dev project can.

## Scope: path or field

- **Subcollection under the scope doc** (`/tenants/{tenantId}/items/{id}`): take the scope id from the path. The path is the source of truth; the body is just data. Preferred for new collections.
- **Top-level collection with a scope field** (`/items/{id}` with `tenantId`): read/update/delete check `resource.data.tenantId` (the existing doc); create checks `request.resource.data.tenantId` (the incoming doc).
- **Either way, update must forbid re-parenting:** `request.resource.data.tenantId == resource.data.tenantId` (and the same for an owner field like `userId`). Otherwise a member of tenant A who is also in tenant B can move a doc across, or a caller can claim someone else's doc by rewriting `userId`.
- **`resource` vs `request.resource`.** `resource` is the doc as stored; `request.resource` is the doc after the write. A create has no `resource`, so checking it on create denies everything.

## Patterns

Every collection uses exactly one pattern. Pick the letter when adding the collection and record it in the project's collection table. Hybrid rules (different members read vs. write) are almost always a design smell. Copy-paste blocks for each are in [examples.md](examples.md).

| Pattern | Shape | Use for |
|---|---|---|
| A. Scoped CRUD | Members read/create/update/delete within their scope | Most tenant/project data with optional fields |
| B. Scoped CRUD + required fields | A plus `keys().hasAll([...])` on create | Docs whose missing fields would corrupt queries or a compliance contract (e.g. a mandatory lawful-basis field) |
| C. Append-only | Create allowed; `update, delete: if false` | Audit logs, ledgers, stock movements, tool/job runs |
| D. Backend-only writes | Read scoped; `create, update, delete: if false` (or reads blocked too) | Membership docs, server-computed data, payments, warnings, scheduled jobs, queues, deletion audits |
| E. Self-service own doc | Read rules as needed; create/delete backend-only; update owner-only with a field whitelist | `users/{uid}` and any per-user doc |
| F. Value-validated update | Field unchanged OR meets the constraint | Money, quantity, status invariants on client-writable docs |
| G. Participants only | Either party listed on the doc may read/update/delete | Friendships, 1:1 threads, two-party records |

Notes per pattern:

- **B.** `keys().hasAll` rejects missing keys, not `null` values (Firestore stores `null` as a present field). Add type checks for fields that must be non-null. Do not list optional fields. When the shape changes, update the rule and the write-side schema (Zod / Freezed model) together.
- **C.** A compensating correction is a new create, so it stays allowed. The backend updates server-managed fields (status, completion time, error code) through the Admin SDK.
- **D.** Use the reads-blocked-too form (`allow read, create, update, delete: if false`) for audit trails only internal tooling should see.
- **E.** The plain `isOwner(uid)` update is not enough for a doc with server-managed fields: whitelist with `diff(resource.data).affectedKeys().hasOnly([...])` (preferred) or block protected fields with `!...affectedKeys().hasAny([role, accountStatus, ...])`. The whitelist is stricter: new server fields are protected by default. Do this before launch.
- **F.** Use `unchanged || meets-constraint` only when legacy rows may violate the constraint; it blocks the "create valid, then update to invalid" bypass without breaking edits of legacy data. With no legacy concern, require the constraint outright. Pair with a client-side validator so the user sees an inline error, not `permission-denied`.
- **Status-only updates.** Where the client may change one field (mark a notification read), restrict to `affectedKeys().hasOnly(['status'])` so the content cannot be faked. Notifications themselves are created by the backend.
- **Pipeline status.** Constrain client-written `status` to the client-allowed values so a client cannot write itself to `completed` and skip a server pipeline.
- **Public-read with visibility gate.** For shared catalog data, gate reads on a visibility field (`resource.data.status == 'active'`) so soft-deleted or pending docs stay invisible, and enforce the author field on create (`request.resource.data.authorUid == request.auth.uid`, no impersonation).

## Field-level constraints

Rules can enforce shape, and it is cheaper than trusting the client:

- `keys().hasOnly([...])` on create to stop extra fields.
- Type checks: `is string`, `is int`, `is timestamp`; size limits: `.size() <= 200`.
- Enums: `in ['draft', 'pending']`.
- Numeric ranges for money and quantities (`> 0`, upper bound).
- Never let a client write a value owned by an external system of record or by the backend (prices, balances, settlement state, roles).

## Query and rule are written together

```dart
// Rule: allow read: if isOwner(resource.data.userId);
_firestore
    .collection(FirestoreCollections.items)
    .where('userId', isEqualTo: uid) // mirrors the rule
    .snapshots();
```

A listener on the whole collection that filters client-side works only while the rule is open, and breaks for every user the moment the rule tightens. Grep for such listeners before tightening a rule.

Any `where` + `orderBy` on different fields needs a composite index in `firestore.indexes.json`. The index is part of the same change as the query; a query merged without its index fails for every user on first run. Take the index from the URL Firestore prints, commit it, deploy with `firebase deploy --only firestore:indexes`. Vector indexes are invisible to rules; check how the project creates them.

## Storage rules

- Path-scope every writable path and constrain content: `request.resource.size < N * 1024 * 1024` and `request.resource.contentType.matches('image/.*')` (or the exact types allowed). Owner paths check `request.auth.uid == uid` from the path.
- Backend-generated files (thumbnails, QR codes, badge icons, exports) are read-only to clients.
- Regulated or sensitive artifacts (ID documents, verification scans, health data) are backend-only, never client-writable, and not publicly readable.
- Client paths built inline drift from the rules: a rule can be correct and still not match what the app writes. Grep the actual upload call sites before writing the pattern, and keep one storage-paths helper so there is one answer.
- An explicit `allow read, write: if false` catch-all is optional documentation (unmatched paths are already denied); a granting catch-all is forbidden.

## Shared or pre-existing projects

When the Firebase project also hosts another app's data, existing rule blocks are not yours: add new blocks below them, never edit or remove them, and use explicit collection matches (no wildcards) so collisions are visible.

A demo with no Firebase Auth can use "reads open, all writes via callables" only if it is never deployed publicly; every relaxation must point to a feature that needs it.

## Testing rules

- `fake_cloud_firestore` and other client fakes **do not evaluate rules**. A green repository test says nothing about rules; do not claim rule coverage from it.
- Test with `@firebase/rules-unit-testing` against the emulator: `initializeTestEnvironment`, `authenticatedContext(uid)` / `unauthenticatedContext()`, `assertSucceeds` / `assertFails`. Run with `cd ../backend/functions && npm run test:rules:emul`.
- A new collection is not ready to merge without a rules test. Cover at least:
  1. unauthenticated access is denied;
  2. owner/member allowed, non-owner/non-member denied;
  3. cross-tenant read and write denied, including re-parenting on update;
  4. client write to a backend-only collection denied;
  5. protected-field modification denied;
  6. suspended/banned user denied (where `isActive()` applies);
  7. admin access where applicable;
  8. Storage size and content-type limits.
- Wire the rules suite into CI before launch.

## Deploy

Rules are per project; deploying to dev does not propagate to staging or prod.

```bash
firebase deploy --only firestore:rules --project <dev project id>   # one id from demo-team-notes
firebase deploy --only storage --project <dev project id>
```

Never deploy rules to prod from a local shell without explicit confirmation from the owner; follow the prod-safety rules in `firebase-gcp`.

## Forbidden

- `allow write: if ...`. Split into `create, update, delete` so each grant's intent is explicit.
- Inline `request.auth != null` instead of `isSignedIn()`.
- Bare `isSignedIn()` on per-user or per-tenant data.
- Tenancy checks from `request.resource.data` on update.
- Checking client-set fields without `keys().hasAll([...])` (a client omits the field and skips the check).
- More than one `get()` per rule where a single membership check would do.
- Copying a rule block from another collection without renaming the scope field. Silent data leakage.
- Granting wildcards, and `if true` on anything but deliberately public, non-personal data.
- Client writes to membership docs, user-doc creation, or any collection the backend owns.
- New rules gated on an admin/role helper that nobody can satisfy yet.

## Checklist for a new collection

- [ ] Pattern letter chosen and recorded
- [ ] Explicit `read` / `create` / `update` / `delete`, no blanket `write`
- [ ] Scope/owner checked on `resource` for read/update/delete and on `request.resource` for create
- [ ] Update forbids changing the scope and owner fields
- [ ] Required fields, types and ranges enforced where a bad write would corrupt data
- [ ] Backend-only parts are `if false`
- [ ] The client query carries a `where` mirroring the rule; composite index committed
- [ ] `get()` count checked; cheap conditions first
- [ ] Storage path, size and content type constrained if files are involved
- [ ] Rules tests added (deny + owner + non-owner + cross-tenant)
