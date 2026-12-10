# Data model and access contract

This is the contract between the Flutter app (`apps/app/lib/`), the Cloud Functions (`apps/backend/functions`) and the Firestore security rules (`apps/backend/firestore.rules`). Change it here first, then in all three places, in one pull request.

Firebase project id: `demo-team-notes`. The `demo-` prefix makes the Emulator Suite treat it as a demo project: nothing can reach a real Google Cloud project. Functions region: `europe-west4`.

## Verified email
Every client write needs a verified email (`request.auth.token.email_verified == true`), with one exception: a user may create their own `users/{uid}` profile before verifying, because sign-up writes the profile first and sends the verification email after it. Reads do not check verification: an unverified sign-in can create no team or note and cannot be added by `addMember`, so it can only read its own profile, plus the teams of a member whose verified status was reset later (an email change resets it) and who was a legitimate member when added. `addMember` refuses an unverified user to add (`TN_USER_NOT_VERIFIED`). The app's verification gate is UX on top of these checks, not the control.

## Collections

### `users/{uid}`
| Field | Type | Rules |
|---|---|---|
| `displayName` | string, 1–80 chars | |
| `email` | string | must equal `request.auth.token.email` |
| `createdAt` | timestamp | must equal `request.time` on create; immutable for clients |

Read/write: only the user themself (`request.auth.uid == uid`). No other user can read another profile. Create: also before the email is verified (see Verified email). Update: needs a verified email. Delete: through the `deleteMyAccount` function only.

### `teams/{teamId}`
| Field | Type | Rules |
|---|---|---|
| `name` | string, 1–80 chars | |
| `ownerId` | string (uid) | immutable for clients |
| `memberIds` | list of uid | always contains `ownerId` |
| `roles` | map uid → `"owner" \| "editor" \| "viewer"` | keys equal `memberIds`; exactly one `"owner"`, which is `ownerId` |
| `createdAt` | timestamp | `request.time` on create; immutable for clients |

- Read: members (`request.auth.uid in resource.data.memberIds`).
- Create, update and delete need a verified email.
- Create: signed in; `ownerId == auth.uid`; `memberIds == [auth.uid]`; `roles == {auth.uid: "owner"}`; only these fields + `name`, `createdAt`.
- Update by the client: owner only, and only `name`. Membership changes go through the `addMember` / `removeMember` functions (server-side validation, email lookup).
- Delete: owner only, and only when `memberIds.size() == 1` (the client cannot delete a team that still has other members; the `notes` and `auditLog` subcollections are cleaned up by the `onTeamDeleted` function).

### `teams/{teamId}/notes/{noteId}`
| Field | Type | Rules |
|---|---|---|
| `title` | string, 1–200 chars | |
| `body` | string, 0–10,000 chars | |
| `authorId` | uid | `== auth.uid` on create; immutable for clients (`deleteMyAccount` sets it to `"deleted-user"`) |
| `updatedBy` | uid | `== auth.uid` on every client write (`deleteMyAccount` sets it to `"deleted-user"`) |
| `createdAt` | timestamp | `request.time` on create; immutable for clients |
| `updatedAt` | timestamp | `request.time` on every write |

- Read: team members.
- Create, update and delete need a verified email.
- Create/update: role `owner` or `editor`; only the fields above (`hasOnly`).
- Delete: `owner`, or the author if they are still `editor`.
- Viewers can only read.

### `teams/{teamId}/auditLog/{entryId}`
| Field | Type |
|---|---|
| `action` | `"note.created" \| "note.updated" \| "note.deleted" \| "member.added" \| "member.removed"` |
| `actorId` | uid of the signed-in user who made the change, `"system"` for an Admin SDK change, `"unknown"` for a note write whose writer could not be identified (see `onNoteWritten`), or `"deleted-user"` after that user's account deletion |
| `targetId` | noteId for `note.*`, uid (or `"deleted-user"`) for `member.*` |
| `at` | server timestamp |

- Read: team owner only. Write: never from a client (functions use the Admin SDK).
- Note entries use the trigger's event id as document id, so a redelivered event writes no second entry.
- `deleteMyAccount` writes `member.removed` (actor `"system"`) for each team the user leaves, then replaces the user's uid with `"deleted-user"` in `actorId` of every entry and in `targetId` of every `member.*` entry, outside the teams it deletes.
- Data minimisation: the log holds ids and actions, never note titles or bodies.
- Retention: entries older than 365 days are deleted daily by `purgeAuditLog`.

### `idempotencyKeys/{keyId}`
| Field | Type |
|---|---|
| `uid` | caller uid |
| `fingerprint` | SHA-256 of the validated request without `opId` |
| `result` | the callable's stored result |
| `createdAt` | server timestamp |
| `expiresAt` | the function's clock at write time + 24 hours (TTL field) |

- Read/write: never from a client. The doc id is a SHA-256 of callable, caller and `opId`, so keys never collide across callables or users.
- A retried call with the same `opId` and payload returns the stored result; the same `opId` with another payload fails with `TN_IDEMPOTENCY_KEY_REUSED`.
- A key past `expiresAt` counts as absent, even before TTL deletes it.

## Cloud Functions (v2, `europe-west4`)

All callables require auth, validate input with zod, and throw `HttpsError` with a Firebase code (`unauthenticated`, `invalid-argument`, `permission-denied`, `not-found`, `failed-precondition`, `internal`) and a typed project code in `details.code`. The registry is `apps/backend/functions/src/constants/tn_error_codes.ts`, mirrored by `BackendErrors` in the app:

`TN_UNAUTHENTICATED`, `TN_VALIDATION_ERROR`, `TN_NOT_TEAM_OWNER`, `TN_REMOVE_NOT_ALLOWED`, `TN_USER_NOT_FOUND`, `TN_USER_NOT_VERIFIED`, `TN_ALREADY_MEMBER`, `TN_MEMBER_NOT_FOUND`, `TN_CANNOT_REMOVE_OWNER`, `TN_OWNS_TEAM_WITH_MEMBERS` (details also carry `teamIds`), `TN_IDEMPOTENCY_KEY_REUSED`, `TN_TEAM_DATA_INVALID`, `TN_AUTH_LOOKUP_FAILED`, `TN_ACCOUNT_DELETION_INCOMPLETE`.

| Function | Type | What it does |
|---|---|---|
| `addMember` | callable `{teamId, email, role: "editor"\|"viewer", opId?}` | Caller must be the team owner. A retry with a stored `opId` result returns it before anything else. Looks up the user by email (Admin Auth): `not-found` (`TN_USER_NOT_FOUND`) if there is none, `failed-precondition` (`TN_USER_NOT_VERIFIED`) if their email is not verified. In the same transaction as the change it reads `users/{uid}` of that user and refuses with `not-found` (`TN_USER_NOT_FOUND`) when the profile is missing: `deleteMyAccount` deletes the profile before the sign-in, so a lookup that raced it cannot add a ghost member. Adds to `memberIds` + `roles`. Writes `member.added` audit entry. |
| `removeMember` | callable `{teamId, uid, opId?}` | Owner removes a member, or a member removes themself. The owner cannot be removed. Writes `member.removed`. |
| `onNoteWritten` | Firestore trigger `teams/{teamId}/notes/{noteId}` | Auth-context trigger, retried on failure. Writes `note.created/updated/deleted`. `actorId`: for a create or update, `authId` when the auth type is a user type (`api_key`, `app_user`, `user`) and `authId` equals the new `updatedBy` (which the rules pin to the writer); for a delete, `authId` when the auth type is a user type and `authId` has the shape of a uid; `"system"` for the Admin SDK types (`service_account`, `system`); otherwise `"unknown"`, logged as a warning with team id, note id and auth type only. Which auth type a client SDK write gets in production is unverified: the `AuthType` doc in firebase-functions 7.4.0 (`lib/v2/providers/firestore.d.ts`) calls `api_key` "a non-user client API key" and lists no user type at all, and the Firestore emulator cannot show it (see "Note audit actor, observed" below). Skips the write when the team no longer exists (checked in the same transaction). |
| `onTeamDeleted` | Firestore trigger `teams/{teamId}` delete | Deletes the `notes` and `auditLog` subcollections; retried on failure, 540 s timeout. |
| `exportMyData` | callable `{}` | GDPR Art. 15/20: returns, as JSON, the caller's profile, the teams they are in (name, role), and from those teams only: the notes where `authorId` or `updatedBy` is the caller (title, body, timestamps) and the audit entries where `actorId` is the caller (action, targetId, at). Notes and entries in teams the caller has left are not included. |
| `deleteMyAccount` | callable `{}` | GDPR Art. 17: fails with `failed-precondition` if the caller owns a team that has other members (transfer or remove them first). Otherwise: deletes teams they solely own, removes them from other teams (`member.removed`), sets `authorId`/`updatedBy` of their remaining notes to `"deleted-user"`, replaces their uid with `"deleted-user"` in the audit log (see `auditLog`), deletes `users/{uid}`, deletes the Auth user, then leaves any team they were added to meanwhile. A failed step fails with `internal` (`TN_ACCOUNT_DELETION_INCOMPLETE`); the first step (leave or delete teams) can also fail with `internal` (`TN_TEAM_DATA_INVALID`) when a team document is malformed. Calling it again resumes. No `opId`: repeating it is safe by design. |
| `purgeAuditLog` | scheduled, daily | Deletes audit entries older than 365 days (collection group query). |

**Note audit actor, observed in emulator v1.22.0** (Firestore emulator, firebase-tools 15.38.1): every write, from a verified client SDK user and from the Admin SDK alike, arrives with `authType` `"unknown"` and `authId` `"fake-auth-id@gmail.com"`, a placeholder hardcoded in the emulator's `FunctionsEmulatorEventPublisher`. Under the Functions emulator every note audit entry therefore has actor `"unknown"`; the online tests feed the auth context in directly. The production values stay unverified until checked on a real project.

## App ↔ emulator
The app connects to the emulators when built with `--dart-define=USE_EMULATOR=true` (default in debug). Ports: Auth 9099, Firestore 8080, Functions 5001, Emulator UI 4000.
