---
name: handle-validation
description: Validation of user-chosen identifiers (usernames, nicknames, workspace handles) in Team Notes - format rules, case handling, reserved words, server-side profanity filtering, the check callable, the atomic claim in a transaction, error codes and the debounced client availability check. Use when adding a username or handle field, or touching any flow that accepts or reserves a user-chosen identifier.
user-invocable: false
---

# Handle and username validation

**Double-check pattern**: the client validates format instantly for UX; the backend is the
authority (format, reserved words, profanity, uniqueness) and claims the handle atomically.
Never trust the client alone. General input validation (Zod) is in `zod-validation`.

## The rules (decide once, keep in one constants file per side)
| Rule | Default |
|---|---|
| Characters | `a-z`, `0-9`, `_` |
| Length | 3 to 30 (pick the project's bounds once; client and server identical) |
| Regex | `^[a-z0-9_]{3,30}$` on the normalised value |
| Case | Normalise to lowercase before every check and every write (see variants below) |
| Reserved words | blocked case-insensitively (server list) |
| Profanity | server-side only (`obscenity` with the English dataset and recommended transformers) |
| Uniqueness | server-side, claimed in a transaction |

Case variants (choose one per project):
- **Lowercase-only** (simplest): the field lowercases every keystroke; stored lowercase.
- **Case-preserving display**: store `handle` as typed plus `handleLower`; uniqueness and queries
  use `handleLower` only.

## Server: shared validator
```ts
import {RegExpMatcher, englishDataset, englishRecommendedTransformers} from "obscenity";

const matcher = new RegExpMatcher({...englishDataset.build(), ...englishRecommendedTransformers});
const HANDLE_RE = /^[a-z0-9_]{3,30}$/;
const RESERVED = new Set([
  "admin", "administrator", "moderator", "mod", "support", "system", "help", "official",
  "staff", "team", "root", "superuser", "null", "undefined", "anonymous", "deleted", "unknown",
  "team-notes",
]);

export type HandleProblem = "format" | "reserved" | "profanity";

/**
 * Checks a normalised handle against format, reserved words and profanity.
 * @param {string} lower The lowercased, trimmed handle.
 * @return {HandleProblem | null} The first problem, or null when valid.
 */
export function handleProblem(lower: string): HandleProblem | null {
  if (!HANDLE_RE.test(lower)) return "format";
  if (RESERVED.has(lower)) return "reserved";
  if (matcher.hasMatch(lower)) return "profanity";
  return null;
}
```
Add product and brand names to `RESERVED`. Do not mock `obscenity` in tests; it is fast and
deterministic.

## Server: availability callable
`checkUsername` / `checkHandle`: auth required, Zod-validated input, returns
`{available: boolean, reason?: "format" | "reserved" | "profanity" | "taken"}`. Return a reason
CODE, not an English sentence; the client localises it. The caller's own current handle counts as
available (profile edit). Rate-limit it if it is public-facing.

Uniqueness index: one doc per claimed handle, id = the lowercase handle
(`handles/{lower}` → `{uid, kind, dateCreated}`), or a query on `handleLower`. The index doc is
what makes the transactional claim possible.

## Server: atomic claim (on submit)
Checking availability is not enough: two users can pass the check at the same time. The claim
happens in the SAME transaction that writes the profile / workspace:
```ts
await db.runTransaction(async (tx) => {
  const handleRef = db.collection(COLLECTIONS.HANDLES).doc(lower);
  const existing = await tx.get(handleRef);
  if (existing.exists && existing.get("uid") !== uid) {
    throw new HttpsError("already-exists", "Handle taken.", { code: ERROR_CODES.TN_USERNAME_TAKEN });
  }
  tx.set(handleRef, {uid, dateCreated: FieldValue.serverTimestamp()});
  tx.update(userRef, {username: lower, onboardingStatus: "complete"});
});
```
Run `handleProblem` before the transaction and throw `invalid-argument` /
`TN_PROFANITY_DETECTED` as appropriate. On a handle change, delete the old index doc
in the same transaction.

## Error codes
| Situation | Firebase code | Error code in `details` |
|---|---|---|
| Taken | `already-exists` | `TN_USERNAME_TAKEN` / `_HANDLE_TAKEN` |
| Profanity | `invalid-argument` | `TN_PROFANITY_DETECTED` |
| Reserved | `invalid-argument` | `TN_HANDLE_RESERVED` |
| Bad format | `invalid-argument` | `TN_VALIDATION_ERROR` |
The client maps each to a typed exception and a localised message (`error-handling`).

## Forbidden
- Skipping the server check because the client regex passed.
- Non-atomic check-then-write.
- Storing mixed case where uniqueness is case-insensitive.
- A feature flag or dev mode that bypasses handle rules.
- Returning hardcoded English reasons from the server.

## Related skills
`account-management`, `authentication`, `zod-validation`, `exception-handling`.
