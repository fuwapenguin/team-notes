---
name: api-contracts
description: Contracts for callable and HTTP APIs between the Team Notes app and backend - request/response schemas, TN_* error codes, additive versioning, old app versions still in the stores, minimum-version gate, deprecation, and contract tests on both sides. Use when adding or changing an endpoint, a response shape or an error code. Not for one function's internals (use bff-callable-pattern).
user-invocable: false
metadata:
  verified: "2026-10-10"
  review-every: "180d"
  sources: "https://firebase.google.com/docs/functions/callable?gen=2nd https://firebase.google.com/docs/functions/callable-reference"
---

# API contracts

Every app version ever shipped may still be calling the backend: store users update late or
never. The backend deploys in minutes; the app does not. So the backend owns compatibility.

Who does what: solution-architect drafts new or changed contracts
(`../../docs/architecture/api/<function>.md`, template in
[references/contract-template.md](references/contract-template.md)); the main session writes the
schemas, code and contract tests. Handler shape: `bff-callable-pattern`. Error mechanics:
`exception-handling` (backend), `error-handling` (client). Validation: `zod-validation`.

## The callable protocol (verified 2026-10-10)
- Request body is `{"data": <any JSON>}`; success is `{"result": ...}`; failure is
  `{"error": {status, message, details?}}`. Unknown top-level request fields make the request
  malformed; unknown top-level response fields are ignored by clients.
- Error codes come from the gRPC status list (`invalid-argument`, `not-found`,
  `permission-denied`, ...). The client receives `code`, `message` and `details` of an
  `HttpsError`. Any other thrown error reaches the client as `internal` with message `INTERNAL`.
- `long` values travel as `@type`-tagged objects; `NaN` and `Infinity` are not supported. Send
  integers within the safe range, money as integer minor units (`money-handling`), time as ISO
  8601 strings or epoch millis, never Firestore `Timestamp` objects.

## What a contract states
1. Name, transport (callable / HTTP / webhook), auth (signed in, role, App Check, admin claim).
2. Request schema: every field, type, required or optional, bounds, enum values.
3. Response schema: same detail. Plain data only; no internal ids the client does not need.
4. Errors: each `TN_*` code, its gRPC status, when it happens, what the client
   shows or does (retry, sign in again, update app, contact support).
5. Idempotency: key field and scope (`bff-callable-pattern`).
6. Side effects and limits: what is written, rate limits, timeouts.
7. Version history: added fields with the app version that started using them.

The schema in code is the source of truth (Zod on the backend). The doc links to it and never
restates types that can drift; the client models mirror it (Freezed on Flutter).

## Compatibility rules
Safe (additive) changes:
- Add an optional request field with a server-side default.
- Add a response field. Old clients ignore it only if they parse leniently (see client rules).
- Add an error code, if old clients have a generic fallback for unknown codes.
- Add an enum value to a **request** field.

Breaking changes (need a new function or a minimum-version gate first):
- Add a required request field, remove or rename any field, change a type or unit.
- Add an enum value to a **response** field that old clients parse strictly.
- Tighten validation on an existing field (old clients send what used to be valid).
- Change the meaning of a field or an error code; change auth or App Check requirements.

When a change is breaking:
1. Prefer a new function name (`createOrderV2`); keep the old one working and mapping onto
   the new code path until removal.
2. Or gate: raise the minimum supported app version first (below), wait for adoption, then change.

### Unknown keys
`zod-validation` sets the project's unknown-key policy. For client-facing request schemas a
strict policy turns every new client field into an error on an older backend; that matters when
a new app version is released before its backend. Deploy backend first, always.

## Client rules (Flutter)
- Parse responses leniently: unknown fields ignored; new enum values fall back to an `unknown`
  member (`@JsonKey(unknownEnumValue: ...)`) instead of throwing.
- Map unknown `TN_*` codes to a generic, translated error; never crash on them.
- Function names and region from the backend-function constants; request maps built from typed
  models, not ad-hoc literals.
- Send the app version with every call that may need gating (an optional `appVersion` field in
  `data`, or the convention the project already uses), so the backend can log usage by version.

## Minimum supported version
- Keep `minSupportedVersion` (per platform) in Remote Config or a config document the app reads
  at start-up. Below it, the app shows a blocking "update required" screen with a store link.
- The backend can refuse calls from versions below the minimum with
  `failed-precondition` + `TN_APP_VERSION_UNSUPPORTED` (the client maps it to the
  same screen).
- Raise the minimum only when usage of older versions is acceptable to lose; check usage by
  version in none or the backend logs first. The owner decides.
- The gate itself ships in the first release; it cannot be added to versions already out.

## Deprecation and removal
1. Mark deprecated in the contract doc with the planned removal condition (a minimum version,
   not a date alone).
2. Log each call to the deprecated path with the app version (no PII).
3. Raise the minimum supported version past the last version that uses it.
4. Remove after calls drop to zero for an agreed period; keep the error code reserved.

## Contract tests
- **Backend:** for each function, tests that valid requests pass, every invalid shape returns
  `invalid-argument` with the right code, and the response parses with the exported response
  schema. A snapshot of the request and response JSON Schema (generated from Zod) is committed;
  a diff in review shows a contract change. See `write-tests`.
- **Old-client fixtures:** keep request fixtures recorded from each supported app version
  (`test/contracts/<function>/<version>.json`); the backend test replays them and must still
  succeed. Delete a fixture only when that version is below the minimum.
- **Client:** model tests parse response fixtures, including one with an extra unknown field
  and an unknown enum value.
- **Error codes:** a test asserts that every backend `TN_*` code has a client
  mapping (or the generic fallback is intentional).

## Checklist
- [ ] Contract doc written or updated; schema in code is the source.
- [ ] Change classified safe or breaking; breaking has a V2 or a version gate.
- [ ] Backend deploys before the app release that uses the change.
- [ ] Old-client fixtures still pass; new fixture added for this version.
- [ ] New error codes mapped on the client; unknown-code fallback exists.
- [ ] Deprecated paths logged by app version.

## Related skills
`bff-callable-pattern`, `zod-validation`, `exception-handling`, `error-handling`,
`freezed-models`, `firestore-migrations`, `write-tests`.
