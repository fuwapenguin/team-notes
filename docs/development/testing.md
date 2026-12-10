# Testing strategy

Every layer has its own suite, and CI (`.github/workflows/pr_checks.yml`) runs all of them, except the golden tests, on every pull request. `example-nightly.yml` can run the same suite every night on `dev`. A change is not done until its tests are.

| Layer | Suite | Runs on | What it proves |
|---|---|---|---|
| Firestore rules | `apps/backend/functions/src/__tests__/rules` (vitest + `@firebase/rules-unit-testing`, `vitest.config.rules.ts`) | Firestore emulator | Every allow **and** every deny in the contract: outsiders, viewers, field whitelists, length limits, server-only collections |
| Functions logic | `apps/backend/functions/src/__tests__` (vitest, `vitest.config.ts`) | Node, Firebase mocked | Validation, error codes, pure logic (export assembly, retention cutoff, idempotency fingerprints) |
| Functions online | `apps/backend/functions/src/__tests__/online` (`vitest.config.online.ts`) | Auth + Firestore emulators | Callable and trigger handlers against emulated services: permissions, audit entries, idempotent retries, GDPR export and delete |
| App data and domain | `apps/app/test/data`, `apps/app/test/domain` | Dart VM | Entity mapping, repositories against `fake_cloud_firestore` / `firebase_auth_mocks`, services, error-code mapping |
| App presentation | `apps/app/test/presentation` | Flutter test | Controllers, form validation, router redirect, role-based UI, delete-account flow |
| App visuals (golden) | `apps/app/test/golden` (tag `golden`) | Flutter test, Windows | Screens render pixel for pixel as the stored reference images; run by label or by hand, not in the normal suite ([why](../workflow/push-and-pull-requests.md#golden-tests)) |

## Rules of thumb
- **Test the deny paths.** A rule that allows too much passes every happy-path test. Each rule change adds at least one test that must be rejected.
- **The contract is tested from both sides.** The app's repository tests check the exact fields it writes; the rules tests check exactly which fields are accepted.
- **No real services.** Everything runs on the emulators with the `demo-team-notes` project id, so tests are free, repeatable and cannot touch production.
- **Generated code is committed**, and CI fails if `build_runner` or `gen-l10n` output differs.

## Known gap
The online tests call trigger handlers directly; the Functions emulator does not run in tests, so a real Firestore write firing a deployed trigger is not covered end to end. Running the Functions emulator does not close the gap for the audit actor: the Firestore emulator sends a placeholder auth context (`data-model.md`, `onNoteWritten`).

## Run everything locally
```bash
# app (from apps/app)
flutter pub get
dart analyze --fatal-infos
flutter test --coverage --exclude-tags golden
flutter test --tags golden test/golden   # reference images are made on Windows

# backend (from apps/backend/functions)
npm ci
npm run lint && npm run format:check && npm run build && npm run typecheck
npm test
npm run test:rules:emul
npm run test:online:emul
```
The emulator suites need Java 21 or newer and the `firebase` CLI on PATH (`npm i -g firebase-tools@15.38.1`, or the pinned copy in `apps/backend/ci/firebase-cli`).
