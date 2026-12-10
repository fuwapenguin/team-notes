# Threat model

A lightweight STRIDE pass over the sample app. It shows the method; a real product repeats it for its own data and users and keeps it next to the code.

## Assets
- Note content (may contain personal or confidential text)
- Team membership and roles
- User profile (name, email)
- The audit log (integrity matters more than secrecy)

## Trust boundaries
1. Device ↔ Firebase (the client is untrusted; anyone can call the APIs with a modified app)
2. Firestore rules ↔ data (the enforcement point for client access)
3. Cloud Functions ↔ Admin SDK (trusted, bypasses rules, so input validation lives here)

## Threats and mitigations
| STRIDE | Threat | Mitigation | Verified by |
|---|---|---|---|
| Spoofing | Writing a note as someone else | `authorId`/`updatedBy` must equal `request.auth.uid` | rules tests |
| Tampering | Viewer edits a note; member escalates own role | Role checks in rules; role changes only through `addMember`/`removeMember` (owner-only) | rules + online tests |
| Tampering | Forged or deleted audit entries | Clients can never write `auditLog`; entries come from triggers | rules tests |
| Repudiation | "I never deleted that note" | `note.deleted` audit entry with the deleting user (trigger auth context) and server time. The actor is the user only when the trigger's `authId` matches `updatedBy` (create/update) or is uid-shaped (delete); otherwise `unknown`, with a warning. Which auth type production reports for client writes is unverified, and the emulator sends a placeholder (`data-model.md`) | unit + online tests |
| Information disclosure | Outsider lists teams or notes | Reads require membership; queries must filter on `memberIds` (rules are not filters) | rules tests |
| Information disclosure | Note text leaking into logs or audit | Audit stores ids and actions only; function logs carry ids and codes, not content. The app's `debugPrint` calls print exception text, which can contain personal data in debug builds | online tests, code review |
| Information disclosure | Email enumeration via `addMember` | Any user with a verified email can create a team and so become an owner, so owner-only is no real barrier. In place: only verified emails can be added (`TN_USER_NOT_VERIFIED`), and only users who still have a profile (`TN_USER_NOT_FOUND`). Not in place in the template: App Check (off), rate limiting (none). Rate limiting and an invite/accept flow are production items (`production-checklist.md`) | online tests |
| Spoofing | Unverified or throwaway accounts writing data | Rules require `email_verified == true` on every client write except creating the own profile (sign-up writes it before the verification email is sent); `addMember` refuses unverified users. The app's verification gate is UX, not the control. Reads do not check verification (see `data-model.md`, Verified email) | rules + online tests |
| Denial of service | Huge documents or spam writes | Length limits in rules; a real deployment adds App Check and quotas | rules tests |
| Elevation of privilege | Client calls Admin-only operations | Callables check auth and ownership server-side before any Admin SDK call | online tests |

## Not covered by this template
Device compromise, App Check enforcement (needs a real project), rate limiting, backup/restore, incident response. These are listed so nobody assumes they are handled.
