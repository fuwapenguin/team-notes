# Data classification
> Last updated: 2026-12-09

Every stored field, its class and how long it is kept. A new or renamed field gets a row here in the same change. Field names match `data-model.md`; a subcollection field is written `teams/notes.field`.

Classes: **public**, **personal**, **special-category** (GDPR Art. 9). No field holds special-category data by design; free-text fields can still contain them because users type what they like (see Notes). Nothing in this app is public. A record linked to a uid is personal even when the field itself is an id or a timestamp; "pseudonymous" marks a field that names a person only through a uid.

| Field | Class | Retention | Notes |
|---|---|---|---|
| `auth.email` | personal | until account deletion | Firebase Auth record, not Firestore |
| `auth.passwordHash` | personal | until account deletion | never leaves Firebase Auth |
| `auth.emailVerified` | personal | until account deletion | rules refuse client writes without it (except creating the own profile); `addMember` refuses an unverified user |
| `users.displayName` | personal | until account deletion | readable by the user only |
| `users.email` | personal | until account deletion | must equal the token email |
| `users.createdAt` | personal | until account deletion | |
| `teams.name` | personal | until the team is deleted | free text: can contain anything a user types, including special-category data |
| `teams.ownerId` | personal (pseudonymous) | until the team is deleted | uid |
| `teams.memberIds` | personal (pseudonymous) | until the team is deleted | uids; a deleted user is removed |
| `teams.roles` | personal (pseudonymous) | until the team is deleted | keyed by uid |
| `teams.createdAt` | personal | until the team is deleted | |
| `teams/notes.title` | personal | until deleted | free text: can contain anything a user types, including special-category data; kept after the author's account deletion with `authorId`/`updatedBy` set to `deleted-user` (ADR 0006) |
| `teams/notes.body` | personal | until deleted | free text, as `title` |
| `teams/notes.authorId` | personal (pseudonymous) | until deleted; `deleted-user` after account deletion | uid |
| `teams/notes.updatedBy` | personal (pseudonymous) | until deleted; `deleted-user` after account deletion | uid |
| `teams/notes.createdAt` | personal | until deleted | |
| `teams/notes.updatedAt` | personal | until deleted | |
| `teams/auditLog.action` | personal | 365 days, purged daily | an action of the person in `actorId` |
| `teams/auditLog.actorId` | personal (pseudonymous) | 365 days; `deleted-user` after account deletion | uid, `system` or `unknown` |
| `teams/auditLog.targetId` | personal (pseudonymous) | 365 days; `deleted-user` after account deletion for `member.*` | uid for `member.*`, noteId for `note.*` |
| `teams/auditLog.at` | personal | 365 days | purged daily by `purgeAuditLog` |
| `idempotencyKeys.uid` | personal (pseudonymous) | 24 hours plus TTL lag | server only |
| `idempotencyKeys.fingerprint` | personal (pseudonymous) | 24 hours plus TTL lag | SHA-256 of a request that can contain an email address |
| `idempotencyKeys.result` | personal (pseudonymous) | 24 hours plus TTL lag | holds uids and a role |
| `idempotencyKeys.createdAt` | personal | 24 hours plus TTL lag | |
| `idempotencyKeys.expiresAt` | personal | 24 hours plus TTL lag | TTL field |
