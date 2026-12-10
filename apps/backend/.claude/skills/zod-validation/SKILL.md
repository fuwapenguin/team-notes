---
name: zod-validation
description: Input validation at every Team Notes backend boundary with Zod - the validateData helper, schema conventions, tight bounds and enums, z.infer types, what to log and return on failure, webhook order (signature first), lenient mapping of upstream data, and notes for legacy Joi code. Use when adding or changing any Cloud Function that accepts client or webhook input.
user-invocable: false
---

# Zod validation

Every callable and webhook validates its input at the boundary, before the data touches
Firestore, Storage or a provider. Unvalidated input is a security and correctness hole.

## The helper (`helpers/zod_helper.ts`)
```ts
import {z} from "zod";
import {HttpsError} from "firebase-functions/https";
import * as logger from "firebase-functions/logger";
import {ERROR_CODES} from "../constants/error_codes.js";

/**
 * Validates data against a schema or throws invalid-argument.
 * @param {z.ZodTypeAny} schema The Zod schema.
 * @param {unknown} data The untrusted input.
 * @return {Object} The parsed, typed value.
 */
export function validateData<T extends z.ZodTypeAny>(schema: T, data: unknown): z.infer<T> {
  const result = schema.safeParse(data);
  if (!result.success) {
    const issues = result.error.issues.map((i) => ({path: i.path.join("."), code: i.code}));
    logger.warn("validation failed", {issues: issues.map((i) => `${i.path}:${i.code}`)});
    throw new HttpsError("invalid-argument", "Validation failed.", {
      code: ERROR_CODES.TN_VALIDATION_ERROR,
      issues,
    });
  }
  return result.data;
}
```
- Log and return issue **paths and codes**, never the rejected values (they may be a date of birth,
  a phone number, a password). Do not spread `error.format()` or the whole error object into
  `details`; Zod issue objects, and messages such as Zod 3's `invalid_enum_value`, can carry
  received values.
- Callers use only the returned value, never `request.data` afterwards.

## Schemas
In `schemas/`, one file per domain, named `<thing>Schema`:
```ts
export const createBookingSchema = z.object({
  workspaceId: z.string().min(1).max(128),
  startsAt: z.string().datetime(),
  durationMinutes: z.number().int().min(5).max(480),
  channel: z.enum(["app", "web"]),
  note: z.string().trim().max(2000).optional(),
  idempotencyKey: z.string().uuid(),
}).strict();
export type CreateBookingInput = z.infer<typeof createBookingSchema>;
```
- Types via `z.infer`; never a hand-written parallel interface.
- Tight: `.min/.max` on every string and array, `.int()` on counts, `.email()`, `.uuid()`,
  `.url()`, `.datetime()`, `.enum([...])`. A bare `z.string()` where a bounded value is expected
  is a review finding.
- `.trim()` free text.
- Check the installed Zod major: Zod 4 adds top-level `z.email()`, `z.uuid()`, `z.iso.datetime()`
  and deprecates some string methods; follow the style the repo's major prefers.
- Unknown keys: decide per project and apply everywhere. Default `.strict()` (a typo in a key
  fails loudly); Zod's default `strip` silently drops extras.
- Enum values match the client's serialisation exactly (e.g. Dart `enum.name`, camelCase). Out of
  sync means valid requests rejected; keep the values in one shared constants list.
- Schemas are unit-tested with valid, boundary and invalid cases; never mocked in callable tests.

## Where to validate
- **Every `onCall`**: first statement after the auth check.
- **Webhooks**: verify the signature on the raw body FIRST, then validate the parsed payload.
- **Triggers** reading documents written by clients: parse with a schema (`safeParse`) and skip
  invalid docs with a logged warning.
- **Data read back from an upstream API** (POS, ERP, payment provider) is mapped with lenient
  mappers that tolerate unknown fields, not strict schemas that break when the provider adds a
  field. Validate only the fields you depend on.

## Wrong vs right
```ts
const {workspaceId} = request.data;                                // unvalidated
```
```ts
if (!request.auth) throw new HttpsError("unauthenticated", "Sign-in required.", { code: ERROR_CODES.TN_NOT_AUTHENTICATED });
const {workspaceId} = validateData(createBookingSchema, request.data);
```

## Legacy Joi code
Some older JavaScript backends validate with Joi. When touching them (or until migrated):
- Use the validated `value` from `schema.validate(data)`, never `req.data`.
- Call the error handler right after `validate`; a forgotten call accepts bad input silently.
- Never put Joi's full `ValidationError` in `details` (it contains `_original`, the raw input);
  return `error.details.map((d) => ({path: d.path, message: d.message}))`.
- Choose `.unknown(false)` or `stripUnknown` consciously.
- Callables import `HttpsError` from the `https` module, not `identity` (that one is for blocking
  auth functions).
New code uses Zod.

## Checklist
- [ ] Every callable validates via `validateData` (or the project's existing validation helper) before use.
- [ ] Schema in `schemas/`, type via `z.infer`.
- [ ] Bounds and enums tight; unknown-key policy applied.
- [ ] Failure output has paths and codes only.
- [ ] Webhooks validate after signature verification.
- [ ] Enum values match the client serialisation.

## Related skills
`bff-callable-pattern`, `exception-handling`, `handle-validation`, `write-tests`.
