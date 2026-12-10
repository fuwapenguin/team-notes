---
name: firestore-migrations
description: Evolve the Firestore schema of Team Notes without downtime - additive fields, versioned documents, dual-read and dual-write windows, idempotent backfills in chunks with a resumable cursor, rules and index deploy order, verification and rollback. Use when a field, collection or document shape changes on existing data, or when writing or reviewing a migration plan or backfill script. Not for backups (use firestore-backup-restore).
user-invocable: false
metadata:
  verified: "2026-10-10"
  review-every: "90d"
  sources: "https://firebase.google.com/docs/firestore/best-practices https://firebase.google.com/docs/firestore/manage-data/transactions https://firebase.google.com/docs/firestore/quotas https://firebase.google.com/docs/firestore/query-data/indexing https://firebase.google.com/docs/firestore/query-data/order-limit-data https://firebase.google.com/docs/firestore/query-data/aggregation-queries https://firebase.google.com/docs/rules/manage-deploy https://docs.cloud.google.com/nodejs/docs/reference/firestore/latest/firestore/firestore https://github.com/firebase/firebase-tools/blob/master/src/deploy/firestore/prepare.ts https://github.com/firebase/firebase-tools/blob/master/src/firestore/api.ts"
---

# Firestore migrations

Firestore has no schema and no migration runner. Old documents keep their old shape until code
rewrites them, and old app versions in the stores keep reading and writing the old shape for
months. A migration is therefore a sequence of deploys, not one script.

Who does what: data-architect writes the plan (`../../docs/architecture/data/migrations/<date>-<slug>.md`,
template in [references/migration-plan.md](references/migration-plan.md)); the main session writes
the code, rules, indexes and backfill; the owner approves the run against production.

## Rule 0: prefer additive
| Change | Approach |
|---|---|
| New optional field | Additive. Readers default it; no backfill unless queries need it. |
| New required field | Additive first (optional + default), backfill, then make it required. |
| Rename a field | Add new field, dual-write, backfill, switch reads, stop writing old, remove old. Never a rename in place. |
| Change a type (string → map, number → Timestamp) | New field name. Same steps as a rename. |
| Split or move a collection | Copy to the new collection, dual-write, switch reads, then delete the old (see "Moving traffic"). |
| Remove a field | Stop reading, then stop writing, then delete with a cleanup job. Last step, not first. |
| Change an enum value | Add the new value to every reader first (client and backend), then write it. |

A query that orders on a field leaves out documents that do not contain it
[query-data/order-limit-data]. So a field used for ordering (or filtering) must exist on every
document the query should return; that is the usual reason a backfill is not optional.

## Phases (expand, migrate, contract)
1. **Expand.** Readers accept both shapes. Writers write the new shape (and the old one too,
   while old clients or old functions still read it). Deploy backend first, then ship the app.
2. **Migrate.** Backfill existing documents with an idempotent, resumable job (below).
3. **Verify.** A count query proves no document is left on the old shape.
4. **Contract.** After the oldest supported app version no longer reads the old shape (see
   `api-contracts` for the minimum-version gate), stop dual-writing and remove the old field
   with a cleanup job. Remove fallback read code last.

Each phase is a separate PR and deploy. The plan lists the release that ends each phase.

## Versioned documents
For shapes that will change more than once, store `schemaVersion: <int>` on the document.
- Readers switch on `schemaVersion` (missing = 1) and map every known version to the current
  model. Unknown higher versions: read leniently, never overwrite.
- Writers always write the current version.
- The backfill selects `where("schemaVersion", "<", N)` when the field exists everywhere;
  otherwise it scans by document id.

### Client side (Flutter)
- Freezed models tolerate the old shape: new fields get `@Default(...)` or are nullable until
  the contract phase (see `freezed-models`).
- Never let `fromJson` throw on a document written by an older or newer app version; a crash
  on one bad document takes down a whole list.
- Enum fields use an unknown-value fallback (`@JsonKey(unknownEnumValue: ...)`), so a value
  written by a newer backend does not crash an old app.

## The backfill job
Run it server-side with the Admin SDK (a callable gated to admins, a task-queue function, or a
one-off script against the target project). Never from a client.

Rules:
- **Idempotent.** Each document update checks the current shape and skips documents already
  migrated. Running the job twice changes nothing the second time.
- **Resumable.** Page by document id with a cursor (`orderBy(FieldPath.documentId())` +
  `startAfter(lastId)` + `limit(pageSize)`) and store the last processed id in a run record
  (`migrations/{migrationId}`: `status`, `cursor`, `processed`, `skipped`, `failed`,
  `dateModified`). A crash restarts from the cursor.
- **Chunked.** Firestore documents no fixed operation count per batch; the limits are request
  size, field transforms and time (see "Limits"). Pick a page size, measure, and record the
  number in the plan with its source (a test run).
- **Throttled.** Ramp up per the 500/50/5 rule (below). `BulkWriter` ramps up by itself; it is
  not atomic, so each write must be safe on its own.
- **No triggers loop.** If triggers listen on the collection, either make them ignore migration
  writes (a no-op guard on unchanged relevant fields, or a `migrationId` marker they skip) or
  accept and budget the extra invocations. See `firestore-trigger-pattern`.
- **Dry run first.** A `dryRun` flag counts what would change without writing. Run it on the dev
  project, then on a restored copy or staging, then on production.
- **Logs:** counts and document ids only, never field values.

Sketch (TypeScript, Admin SDK):
```ts
const PAGE = Number(process.env.MIGRATION_PAGE_SIZE); // measured; recorded in the plan
let cursor = run.cursor ?? null;
for (;;) {
  let q = db.collection(COLLECTIONS.ORDERS).orderBy(FieldPath.documentId()).limit(PAGE);
  if (cursor) q = q.startAfter(cursor);
  const page = await q.get();
  if (page.empty) break;
  const writer = db.bulkWriter();
  for (const doc of page.docs) {
    if (isMigrated(doc.data())) { run.skipped++; continue; }
    if (!dryRun) writer.update(doc.ref, toNewShape(doc.data()));
    run.processed++;
  }
  await writer.close();
  cursor = page.docs[page.docs.length - 1].id;
  await runRef.update({cursor, processed: run.processed, skipped: run.skipped,
    dateModified: FieldValue.serverTimestamp()});
}
```
Use a transaction per document instead of `BulkWriter` when the new value depends on a read
that a live writer may change concurrently.

## Limits that shape a migration (verified 2026-10-10, re-check before relying on them)
- Max API request size 10 MiB; transaction size counts documents and index entries modified,
  so a large batch can exceed it. Transaction time limit 270 s with 60 s idle expiry; lock
  deadline 20 s. Max 500 field transforms on one document per commit. Max document size 1 MiB.
  [firestore/quotas, manage-data/transactions]
- Rules allow 20 document access calls for a whole batch or transaction (10 for a single
  document operation). Matters only for client-side batches. [manage-data/transactions]
- For many documents, the docs recommend a bulk writer or parallel individual writes from a
  server library, not a mobile/web SDK. [manage-data/transactions, best-practices]
- **500/50/5:** start at most 500 operations per second to a new collection and raise by 50%
  every 5 minutes. A collection with a sequentially increasing indexed field (e.g. a timestamp)
  is limited to 500 writes per second. Avoid monotonically increasing document ids.
  [best-practices]
- Composite index limit per database: 200 without billing, 1000 with billing. [firestore/quotas]

## Moving traffic to a new collection
From the best-practices page: copy the old document to the new collection, then delete the
old one; read from the old collection first and fall back to the new one during the move; ramp
up gradually. Dual writes make rollback easy but cost more. Prefer an in-place additive change
when it is possible.

## Rules and indexes: deploy order
1. **Indexes first.** Add new composite indexes to `firestore.indexes.json` and deploy them
   (`firebase deploy --only firestore:indexes`) before code that runs the new query. Build time
   is setup (a few minutes) plus backfill, longer with more matching documents; the console
   shows a building status. Wait until the index is ready. [query-data/indexing]
2. **Rules that accept both shapes** before the app writes the new shape
   (`firebase deploy --only firestore:rules`). Rules releases take several minutes to fully
   propagate. [rules/manage-deploy]
3. **Backend**, then **app release**.
4. **Contract phase:** tighten rules to the new shape only after the minimum app version
   enforces it; remove unused indexes last.

Index deletion: the CLI compares the project with the indexes file. Interactively it asks
whether to delete indexes that are not in the file; non-interactive deploys keep them unless
`--force` is passed, which deletes them. Never use `--force` in CI without reviewing the list.
[firebase-tools src/firestore/api.ts]. If someone edited indexes in the console, pull them into
the file first (`firebase firestore:indexes`), or the next forced deploy removes them.

Rules for a dual-shape window validate each shape explicitly (one helper per version) rather than
loosening checks; see `firestore-security-patterns`.

## Verification
- Before: dry-run counts per category (to migrate, already migrated, invalid).
- After: the old shape count is 0, or every remainder is listed and explained. With
  `schemaVersion`, a `count()` aggregation (`query.count().get()`) on `schemaVersion < N` does
  it [query-data/aggregation-queries]. A missing field cannot be queried for, so without a
  version field re-run the job with `dryRun` and require "to migrate: 0".
- Spot-check a sample through the app on staging.
- Run record shows `status: succeeded`, with processed + skipped = total.

## Rollback
- **Expand and migrate are reversible** as long as the old field is still written and read:
  roll back code; the old field is intact.
- **Contract is not reversible by code.** Before it, confirm a backup or PITR window covers the
  last state with the old field (`firestore-backup-restore`), and note the restore point in the
  plan.
- A backfill that wrote bad data: fix forward with a second idempotent job; for wide damage,
  partial recovery from PITR (stale reads at a timestamp, written back) per
  `firestore-backup-restore`.

## Checklist
- [ ] Plan written (template) with phases, owners, page size and its source, rollback.
- [ ] Readers handle both shapes; old app versions verified against the new shape.
- [ ] Indexes deployed and built before the query ships; rules accept both shapes.
- [ ] Backfill idempotent, resumable, throttled, dry-run tested on dev and staging.
- [ ] Trigger interaction handled (guard or budget).
- [ ] Verification query result recorded.
- [ ] Contract phase scheduled after the minimum-version gate; backup point noted.
- [ ] `../../docs/architecture/data/data-classification.md` updated for added, renamed or removed fields (data-architect).

## Related skills
`firestore`, `firestore-security-patterns`, `firestore-trigger-pattern`, `freezed-models`,
`api-contracts`, `firestore-backup-restore`.
