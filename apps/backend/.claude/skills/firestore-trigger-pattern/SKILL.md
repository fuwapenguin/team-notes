---
name: firestore-trigger-pattern
description: Firestore-triggered Cloud Functions (2nd gen) in Team Notes - choosing onDocumentCreated/Updated/Deleted/Written, the canonical handler shape, no-op guards against infinite loops, idempotency under retries, the retry option, denormalisation fan-out, error handling and resources. Use when adding or editing a Firestore trigger.
user-invocable: false
---

# Firestore triggers (2nd gen)

Before writing a new trigger, list the existing ones (`grep -rn "onDocument" functions/src`)
and reuse their shape.

## Pick the narrowest event
| Event | Use for |
|---|---|
| `onDocumentCreated` | side effects of a new doc (notifications, counters, queue processing) |
| `onDocumentUpdated` | reacting to a specific field change (denormalisation fan-out) |
| `onDocumentDeleted` | cleanup cascades (subcollections, Storage files, mirrors) |
| `onDocumentWritten` | one handler for create/update/delete (audit logs); fires most often, costs most |

## Canonical shape
```ts
import {onDocumentUpdated} from "firebase-functions/firestore";
import * as logger from "firebase-functions/logger";

export const onGroupRenamed = onDocumentUpdated(
  {document: `${COLLECTIONS.GROUPS}/{groupId}`},
  async (event) => {
    const before = event.data?.before.data();
    const after = event.data?.after.data();
    if (!before || !after) return;
    if (before.name === after.name) return;          // no-op guard

    const {groupId} = event.params;
    // fan out: update the denormalised name on every member doc, in chunks
  },
);
```
- `event.data` can be undefined: guard it.
- Path params come from `event.params`, typed by the template.
- Path built from `COLLECTIONS`, never a literal.
- Region comes from `setGlobalOptions`; no per-trigger region unless deliberate.

## Infinite-loop trap
A trigger that writes to the document (or collection) it listens on re-triggers itself.
```ts
// WRONG: every update triggers another update
await event.data!.after.ref.update({touchedAt: FieldValue.serverTimestamp()});
```
Always: compare the relevant fields and return early when nothing relevant changed; write only
fields the guard ignores; or write to a different collection.

## Retries and idempotency
- By default a failed event-driven function is **not** retried; the event is dropped.
- With `retry: true` the event is retried with exponential backoff for up to 24 hours (2nd gen).
  Only enable it when the handler is idempotent, and add an end condition (ignore events older than
  N minutes) so a permanent bug cannot retry for a day.
- Delivery is at-least-once either way: a handler can run twice for one event. Non-idempotent side
  effects (email, charges, id allocation, counters) need protection:
  - record processed `event.id` values (e.g. `processedEvents/{eventId}` created in a transaction), or
  - a status field flipped inside a transaction (`processed: true`), or
  - pass `event.id` as the idempotency key to external APIs that support one.
- Counters: `FieldValue.increment()` inside an idempotency guard.

## Errors
- Permanent failures (bad data, missing parent): log a structured error with ids and return.
  Throwing without `retry` just loses the event; throwing with `retry` retries a doomed event.
- Transient failures (provider 503) with `retry: true`: throw so the platform retries.
- Failures that must never be lost (audit entries): persist the payload to a dead-letter
  collection (backend-only) and log a metric field so monitoring can alert. See `audit-logging`.

## Fan-out
- Query the affected docs and write in chunks (respect the documented request limits; see
  `firestore`), or use `BulkWriter`. Make the fan-out resumable and idempotent.
- Bulk operations (CSV import) can mark docs with a `bulkOperationId` so per-document triggers skip
  them and the bulk job writes one rolled-up entry.

## Resources
Heavy triggers set options explicitly:
```ts
onDocumentCreated({document: "...", memory: "512MiB", timeoutSeconds: 300, retry: true}, handler);
```
Defaults are 256 MiB and 60 s; raise only with a reason.

## Testing
Offline: build before/after snapshots, call the wrapped handler, assert the no-op guard, the side
effect and a second delivery doing nothing. Online: real emulator state for fan-out. See
`write-tests`.

## Common mistakes
1. Writing back to the triggering doc without a guard.
2. Non-idempotent side effects without an idempotency record.
3. Missing `event.data` guard.
4. `retry: true` on a non-idempotent handler, or throwing on permanent failures.
5. `onDocumentWritten` where a narrower event fits.
6. Per-trigger region overrides that bypass global options.

## Related skills
`backend-styling`, `firestore`, `audit-logging`, `storage-trigger-pattern`, `email-templates`.
