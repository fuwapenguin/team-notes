---
name: write-tests
description: Write Vitest tests for Team Notes Cloud Functions in two modes - offline (mocked Admin SDK, callables invoked as raw handlers) and online (Firebase emulators, real Firestore state) - with the helper set, what every callable must cover, and rules for triggers, AI flows and external APIs. Use when adding tests or coverage for callables, triggers, scheduled jobs or Genkit flows.
argument-hint: "[function-name] [offline|online|both]"
---

# Writing Cloud Functions tests (Vitest)

Two modes:
- **Offline**: fast, fully mocked, no emulator. Default `npm test`.
- **Online**: real Firestore/Auth emulators; asserts actual stored state. Files end in
  `.online.test.ts`; run via `firebase emulators:exec` (see `run-tests`).

Use **Vitest**. `firebase-functions-test` only while its `firebase-admin` peer range covers the
repo's version (3.5.0 stops at `^13`; check `npm view firebase-functions-test peerDependencies`).
Without it, call a 2nd-gen function's own `run()`: `onCall` exposes `run(request)`, every event
function `run(event)`. If the
infrastructure does not exist yet, scaffold in ONE change: `vitest.config.ts`, the offline
`setup.ts`, the online `setup.ts`, the helper modules and the `package.json` scripts. Templates:
[helpers.md](helpers.md).

## Layout
Mirror the source tree. Keep the repo's existing root (`src/__tests__/` or `test/`).
```text
functions/src/__tests__/
  setup.ts                       # global mocks: firebase-admin, functions, params/secrets, AI
  helpers/
    firestore.mock.ts            # setupFirestoreMock, createMockDocSnapshot, createMockQuerySnapshot
    auth.mock.ts                 # authenticatedRequest, unauthenticatedRequest
    fetch.mock.ts                # mockFetchSuccess, mockFetchError, mockFetchSequence
    genkit.mock.ts               # mockFlowResult (only if Genkit is used)
  <domain>/<file>.test.ts
  online/
    setup.ts                     # emulator env vars + Admin init + external mocks
    helpers/emulator.helper.ts   # clearFirestore, seed*, getDoc, queryCollection
    <domain>/<file>.online.test.ts
  rules/                         # security-rules tests (@firebase/rules-unit-testing)
```

## Offline patterns
1. **Callables run as raw handlers**: `setup.ts` mocks `onCall` to return the handler, so tests
   call it directly.
   ```ts
   type CallableHandler = (request: {auth: {uid: string} | null; data: unknown}) => Promise<unknown>;
   const handler = createWorkspace as unknown as CallableHandler;
   const result = await handler(authenticatedRequest("user-1", {displayName: "Acme"}));
   ```
2. **Firestore** through `setupFirestoreMock`; configure per collection per test, `vi.clearAllMocks()`
   in `beforeEach`.
3. **Auth** only through `authenticatedRequest` / `unauthenticatedRequest`.
4. **External HTTP** through the fetch helpers; never a real network call.
5. **AI flows**: mock at the flow / `ai.generate` boundary, not Genkit internals.
6. **Assert both error codes**:
   ```ts
   await expect(handler(req)).rejects.toMatchObject({
     code: "permission-denied",
     details: { code: "TN_NOT_MEMBER" },
   });
   ```
7. **Do not mock** pure, deterministic libraries: Zod schemas (exercise real validation), profanity
   matchers such as `obscenity`, date libraries.
8. **Never hardcode real keys** in tests; secrets are mocked in `setup.ts`.

### Every callable covers (offline)
- Unauthenticated request rejected (`unauthenticated` + `_NOT_AUTHENTICATED`) unless public by design.
- Membership / role / ownership rejected with the right code.
- Invalid and missing input rejected by Zod (`_VALIDATION_ERROR`), including boundary values.
- Happy path: return value AND the writes/calls made with the right arguments.
- Every external failure path (Firestore write fails, provider 4xx/5xx, flow throws, timeout) maps
  to a project code; every `catch` has a test.
- Idempotency: a repeat call with the same key does not apply twice.
- Business rules (uniqueness, status transitions, limits).
- No PII in log calls (assert on the logger mock where it matters).

## Online patterns
Reserve for Firestore-heavy logic: multi-doc writes, transactions, queries that drive
authorisation, compound / collection-group queries, migrations. Pure helpers and external-API
callables stay offline.

1. `beforeEach(clearFirestore)`: clears all data via the emulator REST endpoint.
2. Seed with helpers (`seedUser`, `seedWorkspace`, `seedMember`, ...). Seed Firestore timestamps as
   `Timestamp`, matching what production writes.
3. Assert on real stored state (`getDoc`, `queryCollection`): fields, types, parent paths.
4. Batches are atomic: all docs exist after success, none after an injected failure.
5. Status transitions (`pending -> running -> succeeded/failed`).
6. Concurrency: two parallel transactions on the same key, exactly one wins.
7. Mock what the emulator does not cover (secrets, mailer, AI models, third-party fetch, uuid) in
   `online/setup.ts`, centrally, so no test reaches a live service.

## Triggers and scheduled functions
- Build before/after snapshots and call the wrapped handler; assert the no-op guard (unchanged
  field returns early), the side effect, and idempotency (second delivery does nothing).
- Scheduled jobs: freeze time (`vi.useFakeTimers()` / injected clock) and assert the selected
  documents.

## Security rules
A change to `firestore.rules` or `storage.rules` needs rules tests: allowed reads for members,
denied cross-tenant reads, denied client writes to backend-only collections.

## AI flows
- Input and output schema tests (rejects bad input; output schema enforced).
- Prompt-construction helpers tested as pure functions, including injection-mitigation logic.
- Tool-calling flows: assert the tools were called in the expected order with validated args.
- Live model tests are opt-in only (`RUN_LIVE_AI=true`), cheapest model, hard token cap, never in
  default CI, and only with the owner's yes (they cost credits).

## Coverage target
Every callable, blocking trigger, Firestore/Storage trigger, scheduled job and AI flow has offline
tests. Add online tests for non-trivial Firestore behaviour. Do not pad: a test that asserts
nothing new is noise.

## Emulator settings
Ports and project id come from `firebase.json`; the online setup exports
`FIRESTORE_EMULATOR_HOST`, `FIREBASE_AUTH_EMULATOR_HOST` (and storage if used) and
`GCLOUD_PROJECT=demo-team-notes` before initialising the Admin SDK. See `emulator`.

## Rules
- Test files only in `functions/src/__tests__/`.
- Never delete or skip a test to get green; a skip needs the owner's approval and a linked issue.
- Quote the real test output when reporting.

## Related skills
`run-tests`, `emulator`, `exception-handling`, `zod-validation`, `genkit-ai`.
