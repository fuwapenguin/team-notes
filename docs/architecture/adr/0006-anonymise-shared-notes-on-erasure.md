# 0006: On account deletion, anonymise notes and audit entries in shared teams
> Status: accepted · Date: 2026-12-10 · Decider: Stefan
> Area: data, privacy

**In short:** Deleting an account removes the person and everything they own alone; notes they wrote in other people's teams stay, and the person's uid is replaced by `deleted-user` on those notes and in the audit log.

**Links:** `apps/backend/functions/src/auth/`, contract `deleteMyAccount`

## Context
A user has the right to erasure (GDPR Art. 17). Their notes in shared teams are also work the other members rely on, and the audit log of those teams names them by uid.

## Decision
- Teams the user owns alone are deleted with all content.
- If the user owns a team that still has other members, deletion is refused (`failed-precondition`) until ownership is resolved; the app explains why.
- Notes in teams owned by others are kept, with `authorId` and `updatedBy` set to `deleted-user` where they held the user's uid.
- Audit entries in teams owned by others are kept, with the uid replaced by `deleted-user` in `actorId`, and in `targetId` of `member.*` entries (a `note.*` target is a note id, never touched). Found with collection-group queries on `auditLog.actorId` and `auditLog.targetId`.
- Order: leave or delete teams, anonymise notes, anonymise audit entries, delete the profile, delete the Auth user, then run the leave-teams pass once more. `addMember` reads the user's profile in its transaction and refuses when it is gone, so once the profile is deleted no new membership can commit. The second pass catches an `addMember` that committed between the first pass and the profile deletion; it records the removal with target `deleted-user` and, if it found a team, anonymises the audit log again.
- Each note is re-read and updated in its own small transaction (20 at a time): an edit by another member after the query is never overwritten with a stale value, and a note deleted meanwhile is skipped. A note whose author fields do not match the schema is logged by path and still anonymised by comparing the raw fields. Audit entries are only ever written by functions, so they are updated with a BulkWriter; one purged meanwhile (`NOT_FOUND`) is skipped.
- Every step after the first maps any failure to `TN_ACCOUNT_DELETION_INCOMPLETE` and logs the step. Every step tolerates a previous partial run, so the app calls it again; that is why the callable takes no `opId`.

## Consequences
- The person's identity is removed from shared content and the audit trail; the text stays, and so does the fact that someone acted. A real product states this in its privacy notice.
- Note triggers run after the write, so an audit entry for an edit the user made just before deleting can land after the anonymisation pass and keep their uid until the 365-day purge. `onNoteWritten` runs with `retry: true`, so a failing delivery is retried and the window in which such a late entry can land grows with the retries. Accepted for the template; a real product can re-run the audit pass later (for example from a scheduled job) if that matters.
- An ID token stays valid until it expires (up to an hour), and the callables do not check revocation, so a client holding one may still write briefly after the Auth user is deleted. Not handled in the template.
- If the run fails after the Auth user is deleted, the app can still call it again while its cached ID token is valid (up to an hour after it was issued); after that the user can no longer sign in, and only an operator can finish the leftovers (the second pass).
- Idempotency keys the user created (`idempotencyKeys`, with their uid in `uid` and in the stored result) are not touched by the run; they stay until the TTL deletes them (24 hours plus TTL lag, see `retention.md`).
- Ownership transfer is not implemented; it is the natural next feature.
