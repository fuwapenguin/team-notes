---
metadata:
  verified: "2026-10-10"
  review-every: "90d"
  sources: "https://firebase.google.com/docs/auth/admin/manage-users https://firebase.google.com/docs/firestore/manage-data/delete-data https://docs.cloud.google.com/bigquery/docs/data-manipulation-language https://developer.apple.com/support/offering-account-deletion-in-your-app/ https://support.google.com/googleplay/android-developer/answer/13327111"
---

# Account deletion cascade

Fill one row per place a user's data lives, from `../../docs/architecture/data/data-classification.md` and `data-flows.md`.
The deletion job, the export generator and the deletion test all read the same list.

## Inventory
| # | Store | Location (collection / path / table / vendor) | Key | Action | Step | Test covers |
|---|---|---|---|---|---|---|
| 1 | Firestore | `users/{uid}` + subcollections | uid | recursiveDelete | 3 | yes/no |
| 2 | Firestore | `<tenant>/{id}/members/{uid}` | uid | delete | 3 | |
| 3 | Firestore | shared records (`bookings` of other users) | `customerId` | anonymise fields: … | 3 | |
| 4 | Storage | `users/{uid}/` | prefix | delete all objects | 4 | |
| 5 | BigQuery | `<dataset>.<table>` | `user_id` | DML delete (retry after 30 min for recent Storage Write API REST rows) | 5 | |
| 6 | none (debugPrint + ErrorReportingService seam) | user data / events | user id | vendor API or manual | 6 | |
| 7 | none | user properties / events | app instance or user id | vendor API or manual | 6 | |
| 8 | Push | device tokens | uid | delete | 2 | |
| 9 | Payment provider | customer | customer id | cancel subscriptions, delete or keep per pack | 2 / 6 | |
| 10 | Auth | user | uid | `deleteUser` (single; batch delete fires no events) | 7 | |
| 11 | Sign in with Apple | tokens | — | revoke via Sign in with Apple REST API | 7 | |

## Job shape (TypeScript sketch)
```ts
const STEPS = ["block", "external", "firestore", "storage", "exports", "vendors", "auth", "audit"] as const;
type Step = typeof STEPS[number];

export async function runDeletion(requestId: string): Promise<void> {
  const ref = db.collection(COLLECTIONS.DELETION_REQUESTS).doc(requestId);
  const req = (await ref.get()).data() as DeletionRequest;
  for (const step of STEPS) {
    if (req.done.includes(step)) continue;          // resumable
    await HANDLERS[step](req.userId);               // each handler idempotent
    await ref.update({done: FieldValue.arrayUnion(step), dateModified: FieldValue.serverTimestamp()});
  }
  await ref.update({status: "completed"});
}
```
- Each handler tolerates "already gone" (not-found is success).
- Failures leave `status: "failed"` with the step and an error code; an alert fires; a retry
  resumes from the failed step.
- Logs carry the request id and step names, never the user's email or name.

## User communication
- Confirm the request at once; say what is deleted, what is kept and why, and how long it takes.
- Confirm completion.
- Both texts: content-designer drafts; compliance checks the legally binding parts.
