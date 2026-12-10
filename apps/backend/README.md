# Backend

Firestore security rules and Cloud Functions (v2, TypeScript, `europe-west4`) for Team Notes.
Everything runs on the Firebase Emulator Suite with the demo project `demo-team-notes`; nothing reaches a real Google Cloud project.

The binding contract for collections, fields, rules and functions is [docs/architecture/data/data-model.md](../../docs/architecture/data/data-model.md). Change it there first.

## Layout

| Path | What |
|---|---|
| `firebase.json`, `.firebaserc` | Emulator ports (Auth 9099, Firestore 8080, Functions 5001, UI 4000), rules, indexes, functions source |
| `firestore.rules` | Security rules, one block per collection, default deny |
| `firestore.indexes.json` | Collection-group field overrides used by the functions (`notes.authorId`, `notes.updatedBy`, `auditLog.at`, `auditLog.actorId`, `auditLog.targetId`), TTL on `idempotencyKeys.expiresAt` |
| `ci/firebase-cli/` | The Firebase CLI version CI pins |
| `functions/src/index.ts` | `initializeApp`, `setGlobalOptions` (region, `maxInstances`), re-exports `all_functions.ts` |
| `functions/src/constants/` | `COLLECTIONS`, `ERROR_CODES` (`TN_*`), audit actions, roles, shared callable options |
| `functions/src/schemas/` | Zod schemas, one file per domain |
| `functions/src/helpers/` | `validateData`, `requireAuth`, idempotency keys |
| `functions/src/firestore/` | `getDb()` and the domains: `team/`, `notes/`, `logs/` (audit entries), `retention/` |
| `functions/src/auth/` | Account export and deletion (GDPR) |
| `functions/src/__tests__/` | Unit tests mirroring `src/`, `online/` (emulator) and `rules/` (security rules) |

## Requirements

Node 24, Java 21 (for the Firestore emulator) and `firebase` on `PATH` (`npm i -g firebase-tools@15.38.1`).

## Commands (from `apps/backend/functions`)

```bash
npm ci
npm run lint && npm run format:check && npm run build && npm run typecheck
npm test                  # unit tests, no emulator
npm run test:rules:emul   # rules tests on the Firestore emulator
npm run test:online:emul  # functions against the Firestore and Auth emulators
npm run serve             # builds, then starts all emulators; UI on http://127.0.0.1:4000
```

`npm run test:rules` and `npm run test:online` expect the emulators to be running already.

## Functions

All callables require a signed-in user, validate input with zod and fail with `HttpsError`; `details.code` carries a `TN_*` code from `functions/src/constants/tn_error_codes.ts`.

| Function | Type | What it does |
|---|---|---|
| `addMember` | callable `{teamId, email, role, opId?}` | Owner adds a user with a verified email as `editor` or `viewer`; writes `member.added` |
| `removeMember` | callable `{teamId, uid, opId?}` | Owner removes a member, or a member leaves; the owner can never be removed; writes `member.removed` |
| `onNoteWritten` | Firestore trigger (auth context, retried) | Writes `note.created/updated/deleted` audit entries with ids only, never note content; the actor is the signed-in writer or `system` |
| `onTeamDeleted` | Firestore trigger (retried, 540 s) | Deletes the team's `notes` and `auditLog` subcollections |
| `exportMyData` | callable `{}` | GDPR Art. 15/20: the caller's profile, teams (name, role), and from those teams the notes they wrote or last edited and the audit entries they made, as JSON |
| `deleteMyAccount` | callable `{}` | GDPR Art. 17: refuses while the caller owns a team with other members; otherwise deletes solo teams, leaves other teams, anonymises notes and audit entries to `deleted-user`, deletes the profile and the Auth user, then leaves any team joined meanwhile |
| `purgeAuditLog` | scheduled, daily 03:00 Europe/Amsterdam | Deletes audit entries older than 365 days (collection-group query) |

`opId` is optional: a retry with the same `opId` returns the first call's result instead of failing or changing anything twice.
