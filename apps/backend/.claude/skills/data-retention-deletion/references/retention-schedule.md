---
metadata:
  verified: "2026-10-10"
  review-every: "90d"
  sources: "https://firebase.google.com/docs/firestore/backups https://firebase.google.com/docs/firestore/pitr https://docs.cloud.google.com/storage/docs/soft-delete"
---

# Retention schedule template (`../../docs/architecture/data/retention.md`)

Owner: data-architect, in `../../docs/architecture/data/retention.md`. Periods come from the
market packs and the owner's decisions; this template holds none. Unknown is `OPEN`.

```markdown
# Retention schedule
> Last updated: YYYY-MM-DD · Markets: EU

## Stores
| # | Data (class) | Store | Clock starts | Period | Action at expiry | Enforced by | Basis | Verified |
|---|---|---|---|---|---|---|---|---|
| 1 | Account profile (personal) | Firestore `users` | account deletion | 0 (cascade) | delete | deletion job | contract | YYYY-MM-DD |
| 2 | Idempotency keys (personal) | Firestore `idempotencyKeys` | write | OPEN | delete | TTL `expireAt` | technical need | |
| 3 | Uploaded photos (special-category?) | Storage `users/{uid}/photos/` | account deletion / consent withdrawal | 0 | delete | deletion job + lifecycle backstop | consent | |
| 4 | Event export (personal) | BigQuery `analytics.events` | event time | OPEN | delete | partition expiry | OPEN | |
| 5 | Firestore backups | backup schedule | backup time | daily: OPEN · weekly: OPEN (max 14 weeks) | expire | schedule retention | integrity / availability | |
| 6 | Firestore PITR | PITR | write | 7 days (fixed) | expire | platform | integrity / availability | |
| 7 | Storage soft delete | bucket setting | delete time | OPEN (7 to 90 days, or 0) | purge | bucket setting | availability | |
| 8 | Error reports | none (debugPrint + ErrorReportingService seam) | event time | OPEN | delete | vendor setting | OPEN | |
| 9 | Analytics | none | event time | OPEN | delete | vendor setting | OPEN | |
| 10 | Logs | Cloud Logging buckets | write | OPEN | expire | bucket retention | OPEN | |
| 11 | Legal records (e.g. invoices) | OPEN | OPEN | per pack | keep minimised, then delete | sweeper | pack section | |
| 12 | Data export files | Storage `exports/` | creation | OPEN (short) | delete | lifecycle rule | access request | |

## Deletion routes per vendor
| Vendor | Data | Deletion API or manual step | Max delay | Verified |
|---|---|---|---|---|

## Exceptions
Records kept after account deletion (anonymised or minimised), with the pack section that
requires them.

## OPEN
- …
```

Rules:
- One row per store, not per collection, unless periods differ.
- "Verified" is the date someone checked the enforcement actually runs (TTL policy state, last
  sweeper run, lifecycle rule present, vendor setting screenshot in the evidence store).
- When a row changes, update the code registry in the same PR.
