---
name: firestore-backup-restore
description: Backup and restore for Team Notes Firestore - scheduled backups, PITR, managed export/import, what none of them cover (rules, TTL, IAM, Storage files, Auth users), restoring into a new database and getting data back into production, and the quarterly restore drill. Use when designing or reviewing backups, recovering lost data, or planning a restore drill. Not for schema changes (use firestore-migrations).
user-invocable: false
metadata:
  verified: "2026-10-10"
  review-every: "90d"
  sources: "https://firebase.google.com/docs/firestore/backups https://docs.cloud.google.com/firestore/native/docs/backups https://firebase.google.com/docs/firestore/pitr https://firebase.google.com/docs/firestore/use-pitr https://docs.cloud.google.com/firestore/native/docs/use-pitr https://firebase.google.com/docs/firestore/manage-data/export-import https://docs.cloud.google.com/storage/docs/soft-delete https://github.com/firebase/firebase-tools/tree/master/src/commands"
---

# Firestore backup and restore

Who does what: data-architect designs backup coverage (`../../docs/architecture/data/backup-restore.md`);
reliability-engineer plans and records the restore drill (`../../docs/ops/restore-drills/<date>.md`);
a human or the main session runs commands. Nobody restores over production without the owner.
Starting a restore, clone or export costs money: ask first.

Facts below were verified on 2026-10-10. Retention limits and commands change; re-check the
sources in the frontmatter before a design decision or a real restore.

## The three tools
| Tool | What it gives | Window | Restores to |
|---|---|---|---|
| Scheduled backups | Full copy of data and index configuration at a point in time | Retention up to 14 weeks | A **new** database |
| PITR | One version per minute of every document | 7 days (1 hour without PITR, read-only, not exportable) | Stale reads (partial), clone or export to a new database (full) |
| Managed export/import | Files in a Cloud Storage bucket | As long as you keep the files | Import into any database (overwrites same ids) |

Recommended baseline (inference, adjust per project): PITR on in production for the 7-day
"oops" window, a daily backup schedule with a retention that covers your detection time, a weekly
schedule with a longer retention, and an export only where data must leave the project (archive,
analytics) or outlive 14 weeks.

## Scheduled backups
- Per database: up to one daily and up to one weekly schedule. You cannot choose the time of day;
  for weekly you choose the day. Retention is changeable later, recurrence is not.
- Retention maximum 14 weeks (`14w`, `8467200s`).
- Contains all data and index configurations. Does **not** contain TTL policies or Firebase
  Security Rules.
- Lives in the same location as the source database. Deleting the source database does not
  delete its backups.
- Needs the Blaze plan; billed for backup storage and, on restore, by backup size.

```bash
firebase firestore:backups:schedules:create --database '(default)' --recurrence DAILY --retention 14d
firebase firestore:backups:schedules:create --database '(default)' --recurrence WEEKLY --day-of-week SUNDAY --retention 14w
firebase firestore:backups:schedules:list --database '(default)'
```
Pick retention values from `../../docs/architecture/data/retention.md` (a backup keeps deleted personal data until it
expires; see `data-retention-deletion`). Manage schedules in IaC if the project uses it
(`terraform-gcp`).

### Restore from a backup
```bash
gcloud firestore databases restore \
  --source-backup=projects/<project>/locations/<location>/backups/<backup-id> \
  --destination-database='restore-<yyyymmdd>'
```
- Always a **new** database; an id already in use is refused.
- Not restored: App Engine search data and blob entities of `(default)`.
- After restore: rules for a never-used database id default to denying web and mobile clients
  (good for a drill; set rules before any client uses it). Re-apply TTL policies. Check IAM.

## Point-in-time recovery (PITR)
- 7-day window, one version per minute (last write in a minute wins). Reads, clones and exports
  use whole-minute timestamps no earlier than `earliestVersionTime`.
- Without PITR you can still read (not export) any timestamp within the last hour.
- You cannot read 7 days back right after enabling; the window fills over time. After disabling,
  PITR data is gone.
- Only server libraries (Go, Java, Node.js, PHP) read PITR data; mobile and web SDKs cannot.
- Billed on average daily database size; no free tier; stale reads and exports bill reads.
  Disabling within a day of enabling can still bill up to a day.
- Enable on an existing database in the console (Firestore > Disaster Recovery > Edit). Check:
  `gcloud firestore databases describe --database='(default)'` →
  `pointInTimeRecoveryEnablement: POINT_IN_TIME_RECOVERY_ENABLED` and `earliestVersionTime`.
- Role `roles/datastore.owner`; custom roles need `datastore.databases.clone` to clone.

Recovery options:
- **Partial** (a few documents or one tenant): stale read at a timestamp (`readTime` in the
  Node.js server SDK), then write the documents back to the live database with a reviewed script.
- **Full:** clone to a new database, or export at a timestamp and import into a new database:
```bash
gcloud firestore databases clone --source-database='(default)' \
  --snapshot-time='2026-10-10T08:15:00Z' --destination-database='clone-20261010'
gcloud firestore export gs://<bucket>/<prefix> --snapshot-time='2026-10-10T08:15:00Z'
```

## Managed export and import
- Not a consistent snapshot unless you pass `--snapshot-time` (PITR timestamp within 7 days).
- Exports do not contain index definitions; import uses the target's indexes.
- Import keeps document ids, overwrites existing documents with the same id, leaves other
  documents alone, and does not trigger Cloud Functions (listeners still fire). Do not edit
  export files.
- Billed one read per exported document. Bucket near the database; Requester Pays and Rapid
  buckets unsupported. Blaze plan.
- The export bucket holds personal data: restricted IAM, retention per `../../docs/architecture/data/retention.md`, and in
  the data-flow map.

## What none of these cover
| Not covered | Protect it with |
|---|---|
| Security rules, indexes (export only), TTL policies | Source control (`firestore.rules`, `firestore.indexes.json`, TTL config in IaC or a runbook) |
| IAM on the restored database | Runbook step; IaC |
| Cloud Storage files | Bucket soft delete (default on for new buckets, 7 days, configurable 7 to 90, billed while soft-deleted) and lifecycle rules |
| Firebase Auth users | `firebase auth:export` on a schedule if Auth loss is in scope (the file holds personal data and password hashes: encrypt and restrict) |
| Functions config, secrets, Remote Config | Source control and Secret Manager versions (`secrets-and-config`) |
| Data in BigQuery, none (debugPrint + ErrorReportingService seam), none | Their own retention; usually not restored |

## Getting data back into production
A restore never lands in `(default)`. Choose per incident (inference from the facts above):
1. **Copy back selected documents** from the restored database with a reviewed Admin SDK script
   (dry run, counts, idempotent). Best for partial loss.
2. **Export from the restored database and import into production.** Overwrites same-id
   documents and leaves newer ones; triggers do not run, so derived data may need a rebuild.
3. **Point the backend at the restored database** (named database). Only with a tested config
   switch; clients that use `(default)` directly need an app release. Rare.
Write the decision and the timestamp into the incident record (`incident-response`).

## Restore drill (quarterly)
Template: [references/restore-drill.md](references/restore-drill.md). Restore the latest backup
(and a PITR clone) into a new database in a non-production project or a clearly named database,
verify counts and a sample, time it, then delete the drill database. The record is evidence for
ISO 27001 A.8.13 and SOC 2 availability controls (`certification-evidence`).

## Checklist
- [ ] PITR state and backup schedules verified with `gcloud firestore databases describe` and
      `firebase firestore:backups:schedules:list`, not assumed.
- [ ] Retention matches `../../docs/architecture/data/retention.md` and is not longer than the deletion promise allows.
- [ ] Rules, indexes and TTL config are in source control.
- [ ] Storage soft delete and Auth export decisions written down.
- [ ] Restore runbook names who may restore and the IAM role used.
- [ ] Last drill date under 3 months; gaps from the last drill closed.

## Related skills
`firestore-migrations`, `data-retention-deletion`, `incident-response`, `business-continuity`,
`terraform-gcp`, `secrets-and-config`.
