---
name: audit-logging
description: The per-workspace activity (audit) log in Team Notes - log entry model, a cross-stack action/category catalog, the lastModifiedBy actor stamp, onDocumentWritten triggers vs direct callable emitters, diffs with sensitive-path redaction, failure handling with a dead-letter collection, rules and indexes, retention and the GDPR anonymisation cascade. Use when adding a mutating callable, a new logged entity, a new sensitive field, or when an audit row is wrong or missing.
user-invocable: false
---

# Audit logging (workspace activity log)

Answers "who did what, when" for a multi-user workspace. Server-written only; members read it,
gated by a permission (e.g. `activity.view`).

## Moving parts (learn in this order)
1. Log entry model (client + server types).
2. Action / category catalog, mirrored across stacks.
3. Collection `activityLog/{logId}` (top-level, `workspaceId` field) + rules + indexes.
4. `lastModifiedBy` stamp on every client-mutated entity.
5. `onDocumentWritten` triggers per logged collection family.
6. Direct emitters in callables for server-only events.
7. Client humaniser + localisation keys.
8. Sensitive-path redaction list.
9. Retention sweep and the account-deletion anonymisation cascade.

## 1. Entry model
```
id, workspaceId,
userId, userDisplayName,         // actor, denormalised
action, category,                // wire strings from the catalog
targetId, targetName,            // affected resource
details: map (small; never PII or credentials),
createdAt (server timestamp),
changedFields?: string[],        // dot-paths
beforeData?, afterData?,         // sanitised snapshots, sensitive values -> "[redacted]"
isSensitive: bool,               // any changed path is sensitive
searchTerms?: string[],          // lowercased tokens for search
```

## 2. Catalog (open enum, two postures)
| Side | Shape | Posture |
|---|---|---|
| Backend (producer) | `ACTIVITY_ACTIONS` / `ACTIVITY_CATEGORIES` `as const` + derived union types; the emit payload is typed against them | **Strict**: an unregistered value fails `tsc` |
| Client (consumer) | enums with a nullable `tryParse` | **Lenient**: unknown values from a newer backend degrade to a readable fallback, never throw |

Adding an action or category touches FOUR places in the same change: backend catalog, client
enum, localisation keys for every locale in `en, nl`, and the humaniser switch. Never ship
on the fallback title. Magic-string actions anywhere are forbidden.

## 3. Collection, rules, indexes
- Top-level `activityLog/{logId}` with `workspaceId`; read rule: signed in AND member of
  `resource.data.workspaceId`. Finer permission gating lives in the route guard and callables.
- `allow write: if false`. Only the Admin SDK writes.
- Composite indexes for each filter shape: `workspaceId + createdAt desc`, plus `category`,
  `userId`, `action`, and `searchTerms array-contains` variants. Add them to
  `firestore.indexes.json` in the same change as the query.

## 4. lastModifiedBy
Triggers have no auth context, so the entity carries its actor:
`lastModifiedBy: {userId, name?}`, stamped by the client service layer on every mutation (or by
the callable for server writes). Do NOT stamp the email: it would leak into `searchTerms` that all
members can read. Server-only collections written by callables need no stamp; their callables
emit directly. Actor resolution in triggers: `after.lastModifiedBy` → `before.lastModifiedBy` →
an existing domain field (e.g. `adjustedBy`) → `"system"`.

A new logged entity: add the field to the model, stamp it in the service, add the trigger.

## 5. Trigger shape
```ts
export const onContactWrite = onDocumentWritten(`${COLLECTIONS.CONTACTS}/{id}`, async (event) => {
  const before = event.data?.before.data() ?? null;
  const after = event.data?.after.data() ?? null;
  if (isBulkOperation(before, after)) return;          // bulk job logs one rolled-up entry
  const action = actionFromLifecycle("contact", before, after);
  if (!action) return;
  const workspaceId = after?.workspaceId ?? before?.workspaceId;
  if (!workspaceId) return;
  const diff = computeDiff(before, after);              // redacts sensitive paths
  if (action === ACTIVITY_ACTIONS.contactUpdated && diff.changedFields.length === 0) return;
  await emitFromTrigger({workspaceId, action, category: ACTIVITY_CATEGORIES.contacts,
    actor: resolveActor(before, after), targetId: event.params.id, diff});
});
```
- Bulk jobs mark docs with `bulkOperationId`; triggers skip them; the job writes one
  `*Imported` entry.
- **Emit failures never throw** (a throw would retry the whole event, or drop it silently).
  Instead: structured `logger.error` with a metric field (e.g. `metric: "activity_log_emit_failure"`)
  for alerting, and persist the payload to a backend-only dead-letter collection
  (`failedActivityLogs`) for replay. Never `console.error` and swallow: an undetectable gap breaks
  audit-log requirements (ISO 27002 control 8.15).

## 6. Direct emitters
Events with no document mirror (membership changes, ownership transfer, workspace created,
account deleted) are emitted from the callable:
- inside an existing batch: `logActivityBatch(batch, payload)`;
- inside a transaction: `logActivityTx(tx, payload)`;
- otherwise `emitLog(payload)` with the same failure handling as triggers.
Do not also let a trigger log the same event (double rows). Link related rows by reusing
identifiers already visible to members (e.g. the invited address on both invite and join rows);
do not add a new personal attribute.
Auth events (login, password change) need a separate decision (Identity Platform logs or a
dedicated callable).

## 8. Sensitive-path redaction
- One source of truth: `SENSITIVE_PATHS` (e.g. `constants/sensitive_paths.ts`), exact paths and
  wildcard prefixes (`profile.health.*` covers the node and everything below).
- `computeDiff` keeps the path in `changedFields` but replaces values with `"[redacted]"` and sets
  `isSensitive`.
- Collections that are entirely special-category data (health, biometrics) log with
  `isSensitive: true` and no diff payload at all.
- New sensitive field: add the path, add a test case for it, update the project's data inventory.

## 9. Retention and erasure
- Retention period: `365 days` from `createdAt`, enforced by a scheduled sweep;
  document it next to the rules.
- Account deletion **anonymises** the user's rows instead of deleting them (audit integrity as a
  legitimate interest, GDPR Art. 6(1)(f); erasure under Art. 17 satisfied by removing identifying
  attributes):
  ```
  userId          -> "deleted-user-" + sha256(uid).slice(0, 16)
  userDisplayName -> "[Removed user]"
  searchTerms     -> [action, category]
  ```
  The stable hash keeps "same actor" visible without identifying them. Cursor-paginate and record
  the step (rows, hash) in the deletion audit record. Confirm the legal basis with the compliance
  owner.

## Forbidden
- Client writes to the log.
- Personal data or credentials in `details`; full special-category values anywhere in the row.
- A mutating entity without `lastModifiedBy` (rows attributed to `"system"` are useless).
- Throwing from an emitter, or swallowing without metric + dead letter.
- Magic-string actions; partial catalog updates.

## Related skills
`firestore-trigger-pattern`, `account-management`, `firestore`, `exception-handling`; client:
`error-handling`, `localization`, `privacy-and-compliance`, `firestore-security-patterns`.
