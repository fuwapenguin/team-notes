---
paths:
  - "**/firestore.rules"
  - "**/storage.rules"
  - "**/firestore.indexes.json"
---

# Firestore / Storage security rules: must-read before editing

This is the security perimeter and the last line of defence; client checks are UX. Read the
`firestore-security-patterns` skill (copy-paste rule blocks) before changing anything.

## One named pattern per collection
Pick the pattern before writing the rule and name it in the block's header comment
(`// === <path>: Pattern D ===`). Hybrid rules are a design smell: if nothing fits, stop and design
it with the user.

| Pattern | Shape |
|---|---|
| A tenant member access | Read gated by tenant membership; client writes limited to an `affectedKeys().hasOnly([...])` diff with role checks |
| B tenant CRUD + required fields | As A, plus `keys().hasAll([...])` and value checks on create/update |
| C append-only log | Tenant-gated read; clients never update or delete (`allow update, delete: if false`); backend appends |
| D backend-only writes | Read gated, `allow write: if false`; all mutations via audited callables |
| E own document, fields protected | Owner read/update; privileged fields frozen via `diff().affectedKeys()` |
| F bearer-token addressed | Doc id is the credential: `get` by id only, no public list, status-flip-only updates, minimal fields |
| P public read, gated write | Signed-in read; only a privileged role or the backend writes |
| R participants only | Only the uids named on the doc read/update/delete |
| X sealed | `allow read, write: if false`; backend bookkeeping |

The default-deny `match /{document=**}` stays last and stays `false`. `allow ...: if true` never appears.

## Helpers, never inline `request.auth`
- `request.auth != null` lives only in `isSignedIn()`; `request.auth.uid == x` only in
  `isOwner(x)`. Tenancy/role checks go through named helpers, so hardening (e.g. `email_verified`)
  is a one-place change.
- An unavoidable inline check (list queries that cannot `get()`, a non-person identity) carries a
  WHY comment in the rule.
- Grant on allow-lists (`status == 'active'`), never deny-lists.
- No global staff/platform-admin read path in rules; platform admin goes through audit-logged
  callables. A role helper must check a value that really exists in the model: a helper comparing
  against a non-existent enum value silently denies everything.
- Budget `get()`/`exists()`: each is a billed read. Limits are 10 per single-document or query
  request and 20 per transaction/batch. Document the worst case on heavy paths.

## Tenancy
- Tenant ids come from the path (`match /companies/{c}/...`), not from document data.
- On update, check `resource.data` (current), not only `request.resource.data` (incoming), and
  freeze the tenant field (`request.resource.data.tenantId == resource.data.tenantId`) or re-check
  access when it changes. Prevents re-parenting into another tenant.
- Create rules enforce required fields with `keys().hasAll([...])`; full allow-lists with
  `keys().hasOnly([...])` where the client writes.

## Storage
Never `match /{allPaths=**}` without an auth + scope check. Every path ties to an owner or tenant,
with an explicit audience, `request.resource.size` limit and `contentType` check. Decide owner and
audience before writing a new path.

## Lifecycle
- Deleting a doc does not delete its subcollections (nor does TTL): children carry the ids needed
  to clean them up; backend cascades use `recursiveDelete`.
- TTL policies apply per collection-group name: give TTL'd collections distinct names.

## Tests and deploy
- Every rule change is tested on the emulator (`@firebase/rules-unit-testing`) with allow AND deny
  cases for every role (unauthenticated, member, admin) and a two-tenant deny. No suite yet: the
  first rules change creates it.
- Rules and indexes are per project; dev does not propagate. Deploy rules before functions that
  depend on them. Never deploy by hand without the user's confirmation; prod (`none`)
  is only ever deployed with the owner approving that exact command (protect-prod has no override).

## Indexes
Every `where` + `orderBy` combination on different fields needs an entry in
`firestore.indexes.json` (copy it from the runtime error URL), deployed with
`firebase deploy --only firestore:indexes --project <id>`. Single-field indexes depend on the
database edition (`gcloud firestore databases describe` shows it):
- **Standard:** every field is indexed automatically. An entry in `indexes` with one field is refused
  at deploy ("this index is not necessary, configure using single field index controls") and the
  deploy stops there; a collection-group single-field index, an exemption or a TTL goes in
  `fieldOverrides`.
- **Enterprise:** nothing is indexed automatically. Single-field indexes go in `indexes`, and
  `fieldOverrides` holds only TTL entries.
