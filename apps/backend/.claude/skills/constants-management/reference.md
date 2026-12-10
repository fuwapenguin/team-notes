# Constants reference

Template shapes for a new project. In an existing project, read the real files in
`lib/domain/constants/` and the backend constants folder first; they are the source of
truth, this file is not.

## Backend mirror

```ts
// src/constants/firestore_collections.ts
export const COLLECTIONS = {
  USERS: "users",
  PROJECTS: "projects",
  PROJECT_MEMBERS: "projectMembers",
  TASKS: "tasks",
  SCHEDULED_JOBS: "scheduledJobs",
} as const;

// src/constants/error_codes.ts
export const ERROR_CODES = {
  APP_VALIDATION_ERROR: "APP_VALIDATION_ERROR",
  APP_FIRESTORE_WRITE_ERROR: "APP_FIRESTORE_WRITE_ERROR",
  APP_UNKNOWN_INTERNAL: "APP_UNKNOWN_INTERNAL",
  APP_TASK_NOT_FOUND: "APP_TASK_NOT_FOUND",
  APP_TASK_RUN_FAILED: "APP_TASK_RUN_FAILED",
} as const;

export type ErrorCode = (typeof ERROR_CODES)[keyof typeof ERROR_CODES];
```

Plain JavaScript equivalent:

```js
module.exports = Object.freeze({
  USERS: "users",
  PROJECTS: "projects",
});
```

## Drift check

Compare values, not names, between the two sides, e.g. extract every quoted value from
`database_constants.dart` and `firestore_collections.ts` and diff the sorted lists. Any
line on one side only is a bug or an intentional client-only/backend-only constant that
deserves a comment.
