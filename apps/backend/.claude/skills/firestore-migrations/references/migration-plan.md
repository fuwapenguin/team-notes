---
metadata:
  verified: "2026-10-10"
  review-every: "90d"
  sources: "https://firebase.google.com/docs/firestore/best-practices"
---

# Migration plan template

Copy to `../../docs/architecture/data/migrations/<YYYY-MM-DD>-<slug>.md`. data-architect fills
it; the owner approves before the production run. Unknowns are `OPEN`, never guessed.

```markdown
# Migration: <slug>
> Status: draft | approved | expand-live | migrated | contracted | rolled-back
> Owner: <name> · Approved by: The owner on <date>

## Why
One paragraph: what changes and which feature needs it.

## Shape change
| Collection | Field | Before | After | Class (data-classification) |
|---|---|---|---|---|
| `orders` | `status` | string | map `{code, since}` as `statusV2` | personal |

## Readers and writers
| Component | Reads | Writes | Change needed | Release |
|---|---|---|---|---|
| App (oldest supported version: x.y.z) | old | old | none (tolerates new) / blocked until min-version gate | |
| App (new) | both | new (+ old while dual-write) | | |
| Functions | both | new + old | | |
| Triggers on this collection | | | guard / skip `migrationId` | |
| Exports (BigQuery, analytics) | | | schema update | |

## Phases
| Phase | What ships | Done when | Release / date |
|---|---|---|---|
| Expand | readers accept both; writers dual-write; indexes + rules deployed | index ready, rules propagated | |
| Migrate | backfill run | verification passed | |
| Contract | stop old writes; cleanup job; remove fallback reads; tighten rules | min app version >= x.y.z | |

## Indexes and rules
- New composite indexes: … (deployed and built before the query ships)
- Rules during dual-shape window: …
- Rules after contract: …

## Backfill
- Runner: callable / task queue / script · project: dev → staging → prod
- Selection: by document id cursor / `schemaVersion < N`
- Page size: <n> (source: measured on <env> at <date>, <ms> per page)
- Throttle: 500/50/5 ramp or BulkWriter default
- Idempotency check: <how a migrated document is recognised>
- Run record: `migrations/<migrationId>`
- Dry-run result (dev / staging / prod): to migrate · already migrated · invalid

## Verification
- Query or dry-run used: …
- Result: … (date, environment)

## Rollback
- Expand / migrate: <code rollback steps; old field intact>
- Contract: restore point <backup id or PITR timestamp>, steps per firestore-backup-restore
- Bad backfill: fix-forward job <name>

## Risks
- …

## OPEN
- …
```
