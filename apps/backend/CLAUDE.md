# Team Notes Backend - Project Guidelines

Firestore rules, indexes and Cloud Functions for Team Notes. The app lives in `../app`; shared docs are in `../../docs`. The repo-wide discipline is in [`../../CLAUDE.md`](../../CLAUDE.md). Layout, commands and the function list: [`README.md`](README.md).

## Project Overview
- **Database:** Cloud Firestore. Contract: [`../../docs/architecture/data/data-model.md`](../../docs/architecture/data/data-model.md).
- **Functions:** Cloud Functions 2nd gen, Node.js 24, TypeScript, region `europe-west4` (ADR 0001), `maxInstances` 10. Never set `minInstances` (ADR 0002).
- **Identity:** Firebase Authentication (email and password).
- **Security boundary:** Firestore rules, with callables for anything rules cannot check (ADR 0004).
- **Environments:** emulators only, project `demo-team-notes` (ADR 0005).

## Guidelines

### 1. TypeScript and Firebase v2
- ES modules only (`import` / `export`), no `require()`.
- v2 APIs from `firebase-functions/v2/*`; the logger from `firebase-functions/v2`.
- `initializeApp()` once in `index.ts`; modular Admin entry points (`firebase-admin/firestore`, `firebase-admin/auth`).
- Minimise `any`; use Zod-inferred types.

### 2. Styling and linting
Prettier (`functions/.prettierrc`) formats, ESLint (`functions/eslint.config.js`) checks the rest: 2 spaces, no spaces inside braces (`import {onCall} from ...`), double quotes, line length 160. Verify with `npm run lint` and `npm run format:check`.

### 3. Validation with Zod
Every callable checks sign-in first (`requireAuth`), then validates `request.data` with `validateData(schema, request.data)` from `helpers/zod_helper.ts`. Schemas live in `src/schemas/`, one file per domain.

### 4. Errors
- Only throw `HttpsError` in callables. `details.code` carries a `TN_*` code from `constants/tn_error_codes.ts`; never hardcode error strings.
- Collection names come from `constants/firestore_collections.ts`.
- Every catch logs with the logger and maps to a typed `HttpsError`.

### 5. Retries
A mutating callable the client can retry takes an optional `opId` and goes through `helpers/idempotency.ts`: a retry returns the first result instead of changing anything twice. Exempt: `deleteMyAccount`, which takes no `opId` because repeating it is safe by design (every step tolerates a previous partial run; ADR 0006).

## No shortcuts — production-ready or stop
Forbidden without explicit approval: `TODO` / placeholder code, empty catches, a callable without Zod validation or without `TN_*` codes, a retryable mutation without idempotency, a new collection or write path without rules tests (allow and deny), new code without a happy-path and a failure test, weakening a rule or check to make a test pass.

## Testing
All from `functions/`. The `:emul` scripts start the emulators (project `demo-team-notes`), run the suite and stop them.

```bash
npm run lint && npm run format:check && npm run build && npm run typecheck
npm test                   # unit, no emulator
npm run test:rules:emul    # security rules
npm run test:online:emul   # functions against the Firestore and Auth emulators
```

Emulator ports (do not change): Auth 9099, Firestore 8080, Functions 5001, UI 4000.

- Unit tests in `functions/src/__tests__/` mirror `src/`.
- Online tests in `functions/src/__tests__/online/`, rules tests in `functions/src/__tests__/rules/`.

Before ending a turn that touched code: lint, format check, build, typecheck and `npm test` green, and the rules or online suite when rules or functions changed. State which passed.

## Review: "run the sub agents" means all of them
Dispatch in parallel, in one message, scoped to the same change: `code-reviewer`, `bug-hunter`, `security`, and `data-architect` (review mode) when a data path changed (`DATA_PATHS` in `.claude/library.lock.json`). Re-run them after fixes and ask for a CLOSED / still-open verdict per finding. Verify each finding in the code before acting on it.

## Skills and automation
- Skills in `.claude/skills/`; read `privacy-and-compliance` before touching personal data, deletion, rules or logging.
- Hooks in `.claude/hooks/` (wired in `.claude/settings.json`) protect secrets and prod actions, format TS after edits and run lint at the end of a turn.
- The Claude setup comes from a shared library; `.claude/library.lock.json` records the version and the project values.
