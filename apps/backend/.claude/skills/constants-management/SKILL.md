---
name: constants-management
description: Identifier discipline for Team Notes — every Firestore collection name, Cloud Function name, backend error code, storage path, asset path and region resolves through one named constant, and collection names and error codes are mirrored line-for-line between the client and the backend. Use when adding or renaming a collection, callable, error code, storage path or asset, or when you are about to type an identifier string.
---

# Constants management

**No magic strings for identifiers.** Collection names, Cloud Function names, error
codes, storage paths, asset paths and the functions region each live in exactly one
constants file per side. Code references the constant, never the literal.

Constants drift is the most common cross-stack bug, and it is silent: Firestore does not
say a collection does not exist, it returns an empty stream and the UI shows a permanent
empty state. An error code that exists on one side only degrades to a generic message.

Read the existing constants files before adding anything. The codebase wins on file
names and naming style; this skill wins on the rules.

## The mirror (critical)

| Concept | Client (Dart) | Backend (TS/JS) |
|---|---|---|
| Collection names | `DatabaseConstants` | `COLLECTIONS` (`firestore_collections.ts`) |
| Error codes | `BackendErrors` | `ERROR_CODES` (`<prefix>_error_codes.ts`) |
| Callable names | `BackendFunctions` | the exported function names |
| Functions region | `BackendFunctions.region` | region constant / `setGlobalOptions` |

- **Values match exactly.** If the backend writes `COLLECTIONS.TASK_RUNS = "taskRuns"`,
  the client reads `DatabaseConstants.taskRunsCollection = 'taskRuns'`.
- **Both sides in the same change** (same commit or PR). Never one side "for now".
- A backend that is shared with other apps may hold collections that are not yours. They
  do not go in your constants file and your code never touches them.

## Naming

| Kind | Name | Value |
|---|---|---|
| Collection (Dart) | `<name>Collection` | camelCase, e.g. `'taskRuns'` |
| Collection (TS) | `UPPER_SNAKE` key | same camelCase value |
| Callable | camelCase = exported function name | `'runTask'` |
| Error code (Dart) | camelCase | `'<PREFIX>_UPPER_SNAKE'`, e.g. `taskNotFound = 'APP_TASK_NOT_FOUND'` |
| Error code (TS) | `<PREFIX>_UPPER_SNAKE` key | same value |
| Asset | descriptive camelCase | `logoMark` |
| Storage path builder | `<subject><Kind>` method | `projectLogo(...)` |

- Collection and field names are camelCase, never snake_case, to match Dart field names.
- Custom error codes carry one short project prefix so they never clash with Firebase's
  own codes. If the project already uses another format, keep it consistent.
- Class names stay vendor-neutral so the backend can change without renaming callers:
  `DatabaseConstants` (not `FirestoreConstants`), `BackendFunctions` (not
  `CloudFunctionsConstants`), `BackendErrors` (not `FirebaseErrors`).

## Forbidden

- Literal collection names: `_firestore.collection('tasks')`.
- Literal callable names: `httpsCallable('runTask')`.
- Literal error codes in a mapper or comparison: `case 'APP_TASK_NOT_FOUND':`,
  `e.details['code'] == 'X'`, `throw new HttpsError("not-found", "X")` with the code as a
  literal.
- Inline storage paths: `'projects/$id/logo.png'`.
- Raw asset paths in widgets: `Image.asset('assets/icons/foo.png')`.
- A hardcoded region string outside the region constant.
- The same constant defined in two files on one side.
- A different value for the same concept on the two sides.

## Adding one

1. Add the constant on the side that owns it, in the right feature group.
2. Collection or error code: add the mirror on the other side in the same change.
3. New collection: add security-rule coverage (`firestore-security-patterns`) and any
   indexes it needs.
4. New error code: exception class + mapper case + localized strings
   (`error-handling` skill).
5. New storage path: update `storage.rules` to the same path shape.
6. Grep for existing hardcoded occurrences of the value and replace them.

## Renaming a collection or code

A rename is a data change, not a refactor:
1. Client constant value.
2. Backend constant value.
3. `firestore.rules` match path.
4. `firestore.indexes.json` entries.
5. Data migration of the existing documents. This can cost money: ask the owner first.

## Backend (TypeScript / JavaScript)

All in `functions/src/constants/` (or the project's constants folder):

```ts
// firestore_collections.ts
export const COLLECTIONS = {
  TASKS: "tasks",
  TASK_RUNS: "taskRuns",
} as const;

// error_codes.ts
export const ERROR_CODES = {
  APP_TASK_NOT_FOUND: "APP_TASK_NOT_FOUND",
  APP_UNKNOWN_INTERNAL: "APP_UNKNOWN_INTERNAL",
} as const;

// regions.ts
export const REGION = "europe-west4"; // the project's region
```

- `as const` makes each value a literal type (`"tasks"`, not `string`).
- Plain JavaScript modules: `module.exports = Object.freeze({...})`. Without `freeze`, a
  typo assignment silently mutates the shared export at runtime.
- The constants are plain strings: `COLLECTIONS.TASKS`, never `COLLECTIONS.TASKS.name`.
- The standard gRPC status codes may get their own constants (`FIREBASE_NOT_FOUND:
  "not-found"`) for the first `HttpsError` argument; custom codes go in the project's error-code field `details.code`.
- Storage path builders and default timeouts get constants too; no inline paths in
  function bodies.
- Audit for leftovers: `grep -rn '\.collection("' src/` (and `'` quotes). Every hit is a
  constant to extract.

## Checklist

- [ ] No raw identifier string in client or backend code.
- [ ] Collection / error-code change applied to both sides with identical values.
- [ ] New collection has rules (and indexes); new storage path has storage rules.
- [ ] New error code wired through the `error-handling` chain.
- [ ] Rename: rules, indexes and a data migration planned, with approval for any paid step.

## More

- Full example files for both sides: [reference.md](reference.md)
- Related skills: `error-handling`, `firestore-security-patterns`, `firebase-gcp`.
