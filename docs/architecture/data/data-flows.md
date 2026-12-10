# Data map (record of processing, sample)

The kind of overview GDPR Art. 30 asks a controller to keep, filled in for the sample app. A real product fills it in with its own purposes and legal bases, checked by whoever is responsible for privacy.

| Data | Where | Purpose | Legal basis (example) | Who can see it | Kept for |
|---|---|---|---|---|---|
| Email, password hash | Firebase Auth | Sign in | Contract (Art. 6(1)(b)) | User; admins via console | Until account deletion |
| Display name, email | `users/{uid}` | Account profile | Contract | The user only | Until account deletion |
| Team name, members, roles | `teams/{teamId}` | Sharing notes in a team | Contract | Team members | Until the team is deleted |
| Note title and body | `teams/{teamId}/notes` | The core feature | Contract | Team members | Until deleted; anonymised on author's account deletion |
| Audit entries (ids, action, time) | `teams/{teamId}/auditLog` | Accountability, abuse investigation | Legitimate interest (Art. 6(1)(f)) | Team owner | 365 days, then purged; the uid is replaced by `deleted-user` on account deletion |
| Idempotency keys (caller uid, request fingerprint, stored result) | `idempotencyKeys` | Making a retried membership change safe | Contract | Nobody (server only) | 24 hours plus TTL lag |
| Function logs (uids, team ids, error codes; never content or emails) | Cloud Logging | Operating and debugging the functions | Legitimate interest | Project admins | OPEN: platform default retention of the real project |

## Data subject rights in the app
| Right | How |
|---|---|
| Access, portability (Art. 15, 20) | Account → Export my data (`exportMyData`, JSON) |
| Erasure (Art. 17) | Account → Delete my account (`deleteMyAccount`) |
| Rectification (Art. 16) | Notes can be edited in the app; editing the profile (display name) is not built, so a real product adds it or handles requests manually |

## Processors and transfers
Firebase / Google Cloud is the processor. Choose EU locations for Firestore and Functions, sign Google's data processing terms, and check the current transfer mechanism before go-live.
