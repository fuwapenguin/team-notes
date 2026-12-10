# Retention

Retention is code, not a promise in a policy.

| Data | Rule | Implemented by |
|---|---|---|
| Audit entries | Deleted once older than 365 days; the daily run means an entry lives 365 to 366 days. On account deletion the user's uid in them is replaced by `"deleted-user"` (`actorId`, and `targetId` of `member.*` entries) | `purgeAuditLog`, scheduled daily; `deleteMyAccount` |
| Idempotency keys | Treated as absent 24 hours after the write; deleted by the Firestore TTL policy on `expiresAt`, which typically removes a document within 24 hours after it expires (so up to about 48 hours in total) | `helpers/idempotency.ts`, TTL on `idempotencyKeys.expiresAt` (OPEN: whether the emulator runs TTL; no primary source found) |
| Team deleted by its owner | Deleted with all notes and audit entries | client delete (rules) → `onTeamDeleted` cascade |
| User profile | Deleted on account deletion | `deleteMyAccount` |
| Teams solely owned by a deleted user | Deleted with all notes and audit entries | `deleteMyAccount` → `onTeamDeleted` |
| Notes by a deleted user in shared teams | Kept for the team, author fields set to `"deleted-user"` | `deleteMyAccount` |
| Auth account | Deleted on account deletion | `deleteMyAccount` |

Why notes in shared teams are anonymised instead of deleted: the other members rely on them, and once the author link is removed they no longer identify the deleted user (unless the text itself does, which a real product should address in its privacy notice). The trade-offs of the erasure run are in ADR 0006.

Backups are not part of the emulator setup. A real deployment documents its backup retention here too, because erased data lives on in backups until they expire.
