---
metadata:
  verified: "2026-10-10"
  review-every: "90d"
  sources: "https://docs.cloud.google.com/firestore/native/docs/backups https://firebase.google.com/docs/firestore/use-pitr https://docs.cloud.google.com/sdk/gcloud/reference/firestore/backups/list https://docs.cloud.google.com/sdk/gcloud/reference/firestore/databases/delete"
---

# Quarterly restore drill

reliability-engineer writes the plan and the record at
`../../docs/ops/restore-drills/<YYYY-MM-DD>.md`; a human or the main session runs the steps.
Never restore over production. Restores and clones are billed: The owner approves the run.

## Before
- [ ] Target: a new database id in a non-production project, or a clearly named database
      (`drill-<yyyymmdd>`) in production with no client access. A never-used database id
      starts with rules that deny web and mobile clients; leave it that way.
- [ ] Pick the source: the latest scheduled backup, and a PITR clone at a chosen whole-minute
      timestamp (alternate each quarter if cost matters).
- [ ] Write down the expected numbers first: document counts for 3-5 key collections at the
      backup time (from the run log or a `count()` query at that `readTime`).
- [ ] Runner has `roles/datastore.owner` (or a custom role with restore/clone permissions)
      for the drill only.

## Steps
1. List backups: `gcloud firestore backups list --location=<location>`.
2. Restore: `gcloud firestore databases restore --source-backup=<backup name> --destination-database='drill-<yyyymmdd>'`.
   Record start and finish time.
3. Or clone: `gcloud firestore databases clone --source-database='(default)' --snapshot-time='<RFC 3339 whole minute>' --destination-database='drill-<yyyymmdd>-pitr'`.
4. Verify with a server script against the drill database: counts per key collection, 5
   sampled documents compared field by field (ids only in the record), indexes present.
5. Re-apply what is not restored, as you would in a real incident: TTL policies, rules for the
   drill database (deny all is fine), IAM check.
6. Practise the copy-back path: copy one sampled document from the drill database into a
   scratch collection in a non-production database with the reviewed copy-back script.
7. Delete the drill database: `gcloud firestore databases delete --database='drill-<yyyymmdd>'`.

## Record
```markdown
# Restore drill <YYYY-MM-DD>
- Run by: <name> · Approved by: The owner
- Source: backup <id> taken <time> / PITR clone at <timestamp>
- Target: <project>/<database id>
- Time to restore: <minutes> (start → database ready) · time to verify: <minutes>
- Counts: | collection | expected | restored | match |
- Samples checked: <n> (ids in the drill log, no values)
- Re-applied: TTL <yes/no> · rules <yes/no> · IAM <checked>
- Copy-back practised: <yes/no>
- Not covered this time: <Storage files, Auth users, …>
- Problems and fixes: <…>
- Drill database deleted: <time>
- Next drill due: <date + 3 months>
```

## After
- Open tasks for every problem found; the next drill checks they are closed.
- If time to restore exceeds the recovery time objective in the SLO doc, tell the owner.
- Export the record to the evidence store per `certification-evidence`.
