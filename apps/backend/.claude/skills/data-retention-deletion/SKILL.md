---
name: data-retention-deletion
description: Build retention and deletion for Team Notes - retention schedule per data class, account deletion end to end (Auth, Firestore, Storage, BigQuery, none (debugPrint + ErrorReportingService seam), none, expiring backups), Firestore TTL, deletion on consent withdrawal and contract end, data export, retiring features and store listings. Use when storing new data or building or reviewing deletion or export. Legal periods come from the market packs.
user-invocable: false
metadata:
  verified: "2026-10-10"
  review-every: "90d"
  sources: "https://firebase.google.com/docs/firestore/ttl https://firebase.google.com/docs/firestore/manage-data/delete-data https://firebase.google.com/docs/auth/admin/manage-users https://firebase.google.com/docs/functions/auth-events https://docs.cloud.google.com/storage/docs/lifecycle https://docs.cloud.google.com/storage/docs/soft-delete https://docs.cloud.google.com/bigquery/docs/managing-partitioned-tables https://docs.cloud.google.com/bigquery/docs/data-manipulation-language https://docs.cloud.google.com/bigquery/docs/time-travel https://firebase.google.com/docs/firestore/backups https://firebase.google.com/docs/firestore/pitr https://developer.apple.com/support/offering-account-deletion-in-your-app/ https://support.google.com/googleplay/android-developer/answer/13327111"
---

# Data retention and deletion

This skill is the engineering side: how data is kept for exactly as long as decided, and how it
is removed everywhere. It does not set periods.
- **Periods and legal basis** come from the market packs (`compliance-eu-core` and the
  per-market packs for EU) and the compliance agent; the GDPR framing (rights, legal
  retention wins over erasure) is in `privacy-and-compliance`. Never write a legal period here
  or in code comments from memory.
- **What is stored and its class** comes from `../../docs/architecture/data/data-classification.md`
  (owner: data-architect).
- **Periods in force** live in `../../docs/architecture/data/retention.md` (owner:
  data-architect). Code reads one registry that mirrors it.

## 1. Retention schedule
One row per data class and store, in `../../docs/architecture/data/retention.md` (template:
[references/retention-schedule.md](references/retention-schedule.md)):
clock start (event), period (or `OPEN`), action at expiry (delete, anonymise, aggregate),
enforcement (TTL, sweeper, lifecycle rule, partition expiry, vendor setting), basis (pack + section).
- Retention is an event or a period, never "indefinite".
- Every row names its enforcement. A row without one is a finding.
- Backups and exports are rows too: deleted data lives on in them until they expire.

## 2. Enforcement tools
| Store | Tool | Notes (verified 2026-10-10) |
|---|---|---|
| Firestore | **TTL policy** on a timestamp field | One TTL field per collection group. Field must be a date-time value; missing, `null` or another type disables TTL for that document. Deletion is typically within 24 hours after expiry; expired documents still appear in queries until then. TTL does not delete subcollections. TTL deletes fire listeners and Firestore triggers and bill as deletes. Indexing the TTL timestamp can create hotspots; add a single-field index exemption. |
| Firestore | **Sweeper** (scheduled function) | For anything TTL cannot do: subcollections, cascades, anonymise-in-place, rules that depend on other documents. Same cascade code as manual erasure. |
| Cloud Storage | **Lifecycle rule** (`Delete` with `age`, `matchesPrefix`) | Async; config changes can take up to 24 hours. Blocked by holds and unmet retention policies. A lifecycle delete becomes a soft delete when soft delete is on. |
| Cloud Storage | **Soft delete** | On by default for new buckets, 7 days, configurable 7 to 90 or 0 (off). Soft-deleted objects are billed and restorable. Count it in the deletion promise. |
| BigQuery | **Partition expiration** (table or dataset default) | Expired partitions are deleted asynchronously, can take several days. Time travel keeps changed or deleted data 7 days by default (2 to 7 configurable), then fail-safe 7 more days (recoverable only by Google support). |
| Firestore backups / PITR | Backup retention (max 14 weeks), PITR window 7 days | A deleted user stays in backups until they expire. State this in `../../docs/architecture/data/retention.md` and the privacy notice; never restore a deleted user's data back into production (see section 3). |
| none (debugPrint + ErrorReportingService seam), none, email/SMS, payment, AI vendors | Vendor retention setting + vendor deletion API | Check each vendor's current docs; record the setting, the API and the check date in `../../docs/architecture/data/retention.md`. `OPEN` until verified. |

Firestore TTL policy:
```bash
gcloud firestore fields ttls update expireAt --collection-group=<group> --enable-ttl
```
Set `expireAt` when the document is written (`Timestamp.fromMillis(...)`) from the registry
period, never a literal in a handler.

## 3. Account deletion, end to end
Requirements to design for (stores): Apple requires apps that support account creation to let
people **start deletion inside the app**, delete the account record and associated personal data
(deactivation alone is not enough), say what is kept for legal reasons, say how long deletion
takes if it is not immediate, and, with Sign in with Apple, revoke tokens via the Sign in with
Apple REST API. Google Play requires an in-app path **and** a web link where users can request
account and data deletion without the app installed; the link goes in the Data safety form.
Exact wording and current rules: `app-store-policy`.

Design:
1. **Entry points:** in-app (settings, re-authentication first, see `authentication-flow`) and
   the web request page; both create a deletion request handled by the same backend job.
2. **Backend job** (callable for the in-app path, task-queue job behind it): idempotent and
   resumable, records progress in a PII-free `deletionRequests/{id}` (`uid` hash or id, steps
   done, status, timestamps).
3. **Cascade** (order matters; full checklist in
   [references/account-deletion-cascade.md](references/account-deletion-cascade.md)):
   1. Block new activity (disable the Auth user or set a `deleting` flag that rules and
      callables check).
   2. Cancel external things that would recreate data or keep charging: subscriptions,
      scheduled jobs, push tokens.
   3. Firestore: every collection in `../../docs/architecture/data/data-classification.md` with a personal field of this
      user: delete, or anonymise in place where a shared record must survive (another user's
      booking, an audit row, a record the law requires; that list comes from the packs).
      Subcollections are not deleted with their parent; use `recursiveDelete` (Admin SDK) on
      user-owned subtrees.
   4. Storage: delete every object under the user's paths (list by prefix; do not rely on
      Firestore references alone).
   5. BigQuery and other exports: delete the user's rows (`DELETE ... WHERE user_id = @id`).
      Rows written in the last 30 minutes through the Storage Write API (REST) cannot be changed
      by DML; schedule a retry after the window. Time travel and fail-safe then keep them for up
      to the documented windows.
   6. Vendors: none (debugPrint + ErrorReportingService seam) user data, none user data, email/SMS contacts,
      payment customer, AI provider stored inputs if any: call each deletion API or record the
      manual step with its due date.
   7. Auth: delete the user last (Admin SDK `deleteUser`). Batch `deleteUsers` does **not** fire
      user-deletion events; never rely on an Auth deletion trigger for the cascade. If a
      deletion trigger exists (`onUserDeleted` in `firebase-functions/v2/identity`), it is a
      safety net only.
   8. Write a minimal deletion audit record (request id, timestamps, steps, no PII) and tell the
      user it is done.
4. **Backups:** do not edit backups. Deleted data expires with them. If a backup is ever
   restored, re-apply all deletion requests made after the backup time before the data goes
   live (keep the `deletionRequests` ids for at least the longest backup retention).
5. **Tests:** an online emulator test seeds one user in every collection, file path and export,
   runs the job, and asserts nothing with that user's id remains (except the listed
   anonymised records). The test fails when a new collection is added without a deletion path.

## 4. Other deletion triggers
| Trigger | What happens |
|---|---|
| **Consent withdrawn** (marketing, special-category processing, analytics) | Stop the processing at once (consent gate, `consent-management`), then delete or anonymise the data that relied only on that consent, through the same cascade code limited to that data class. Keep the consent record itself (proof). |
| **Contract end** (a business customer, school or tenant leaves) | Per the DPA: export for the customer if agreed, then delete the tenant subtree, its Storage prefix, its export rows and vendor data on the agreed date. Record the date and the deletion confirmation; compliance-drafter keeps the DPA side. |
| **Retention expiry** | TTL or sweeper per the schedule. |
| **Inactive accounts** | Only if the schedule says so; warn the user first per the pack's rules. |

## 5. Data export (access and portability)
- One generator builds the user's data as JSON (plus files) from the same collection list as
  the cascade, so export and deletion never drift.
- Run server-side, write to a private Storage path, share via short-lived access, delete the
  export file with a lifecycle rule. The export path is a row in `../../docs/architecture/data/retention.md`.
- Business customers at contract end get the same generator per tenant.
- Which law requires which format and deadline: the market packs.

## 6. Retiring a feature
When a feature is removed, its data does not retire itself.
- [ ] Remove the writers first (app release + backend), then readers.
- [ ] Delete or anonymise the feature's collections, Storage paths, export tables and vendor
      data with a cleanup job (`firestore-migrations` for job rules), or keep it with a row in
      `../../docs/architecture/data/retention.md` if a period still applies.
- [ ] Remove TTL policies, indexes, rules blocks and scheduled jobs that only served it.
- [ ] Remove its fields from `../../docs/architecture/data/data-classification.md`, `data-flows.md` and the tracking plan.
- [ ] Update the privacy notice, store privacy labels / Data safety form and the vendor
      register if a vendor is no longer used (store-specialist, compliance-drafter).

## 7. Retiring an app or store listing
- [ ] Decide what happens to accounts: migrate, or delete everyone with notice (period from
      the packs).
- [ ] Keep the web deletion request page working until all data is gone.
- [ ] Run the cascade for all users or tenants; then delete buckets, BigQuery datasets and
      vendor projects; let backups expire or delete them.
- [ ] Unpublish the listing (store-specialist); keep the record of what was deleted and when.

## Checklist for any change that stores data
- [ ] Field is in `../../docs/architecture/data/data-classification.md` with a retention row.
- [ ] Enforcement exists (TTL field set on write, sweeper entry, lifecycle rule, partition expiry).
- [ ] The account-deletion cascade and the export generator include it.
- [ ] Vendor copies listed with their deletion route.
- [ ] Deletion test covers it.

## Related skills
`privacy-and-compliance`, `firestore-backup-restore`, `firestore-migrations`,
`bigquery-export-pipelines`, `consent-management`, `app-store-policy`, `account-management`,
`audit-logging`.
