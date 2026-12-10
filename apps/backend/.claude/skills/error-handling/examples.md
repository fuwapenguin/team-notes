# Error handling examples

Neutral templates. Replace `your_app` with the package name and check real helper names
(mapper, snack bar, reporter provider) before copying.

## 9. Backend error-code constants

```ts
// functions/src/constants/error_codes.ts
export const ERROR_CODES = {
  APP_UNAUTHENTICATED: "APP_UNAUTHENTICATED",
  APP_INVALID_INPUT: "APP_INVALID_INPUT",
  APP_TASK_NOT_FOUND: "APP_TASK_NOT_FOUND",
  APP_TASK_RUN_FAILED: "APP_TASK_RUN_FAILED",
  APP_INVITE_SEND_FAILED: "APP_INVITE_SEND_FAILED",
  APP_UNKNOWN_INTERNAL: "APP_UNKNOWN_INTERNAL",
} as const;
```

## 10. Business error vs unexpected error

```ts
const snap = await db.collection(COLLECTIONS.TASKS).doc(taskId).get();
if (!snap.exists) {
  logger.warn("runTask: task not found", {taskId, code: ERROR_CODES.APP_TASK_NOT_FOUND});
  throw new HttpsError("not-found", "Task not found",
    { code: ERROR_CODES.APP_TASK_NOT_FOUND });
}
```

## 11. External API failure with retry

```ts
async function withRetry<T>(fn: () => Promise<T>, attempts = 3): Promise<T> {
  let lastError: unknown;
  for (let i = 0; i < attempts; i++) {
    try {
      return await fn();
    } catch (err) {
      lastError = err;
      if (i < attempts - 1) await new Promise((r) => setTimeout(r, 2 ** i * 500));
    }
  }
  throw lastError;
}

try {
  await withRetry(() => mailClient.send(message));
} catch (err) {
  logger.error("sendInvite: mail provider failed", {inviteId, error: String(err)});
  throw new HttpsError("unavailable", "Could not send invite",
    { code: ERROR_CODES.APP_INVITE_SEND_FAILED });
}
```

Retry only transient failures (timeouts, 429, 5xx); a 4xx validation error will fail the
same way every time.

## 12. Validation error without echoing input

```ts
// Wrong: sends the validator's error object, including the rejected input, to the client.
throw new HttpsError("invalid-argument", "Invalid input", {code, error: validationError});

// Right
logger.warn("createTask: invalid input", {issues: parsed.error.issues.map((i) => i.path.join("."))});
throw new HttpsError("invalid-argument", "Invalid input",
  { code: ERROR_CODES.APP_INVALID_INPUT });
```
