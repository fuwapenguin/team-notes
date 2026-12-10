---
name: run-tests
description: Run the Team Notes Cloud Functions test suites - offline (mocked, default), online (Firebase emulators via emulators:exec), all, or watch - and report the results. Use when you need to run tests, check results or verify a backend change.
argument-hint: "[offline|online|all|watch]"
disable-model-invocation: true
---

# Run Cloud Functions tests

Default is **offline** when no argument is given. Scripts live in `functions/package.json`;
read them first. Expected scripts: `test` (offline), `test:online`, `test:watch`. If they do not
exist yet, scaffold them with the `write-tests` skill before running.

## Commands (`$ARGUMENTS`)

### offline (default)
Fast, fully mocked, no emulator:
```bash
npm --prefix functions/ test
```

### online
Needs the emulators. Run from the directory with `firebase.json`; `emulators:exec` starts the
emulators, runs the command and shuts them down:
```bash
npx firebase emulators:exec --only firestore,auth --project demo-team-notes "npm --prefix functions/ run test:online"
```
Add `storage` / `functions` to `--only` only when the online tests need them. A port already in
use means an earlier emulator still runs: `/emulator stop`, then retry.

### all
Offline first; online only if offline passes:
```bash
npm --prefix functions/ test && npx firebase emulators:exec --only firestore,auth --project demo-team-notes "npm --prefix functions/ run test:online"
```
If offline fails, stop. Do not run online tests on top of broken units.

### watch
```bash
npm --prefix functions/ run test:watch
```

## Rules
- Never run tests against a real project's live resources (`demo-team-notes`,
  `none`); online means emulator only (a real dev id as the emulator project id is
  acceptable if the project's scripts use one; a prod id never is).
- Live AI or paid third-party calls never run by default; they are opt-in behind an env flag (e.g.
  `RUN_LIVE_AI=true`) and need the owner's yes because they spend credits.
- Ports come from `firebase.json`; if they change, update the online setup file and the
  `emulator` skill in the same change.

## After running
- Report totals (passed / failed / skipped) quoted from the actual output, and the failing test
  names.
- On failure: read the error, find the cause, propose or apply a fix. Do not silently re-run
  hoping for green.
- Online failures: first suspect a port conflict or a stale emulator (`/emulator status`).
- Offline failures that look like mock setup: check `__tests__/setup.ts` and the helpers (see
  `write-tests`).
- Lint is separate: `cd functions && npm run typecheck`.

## Related skills
`write-tests`, `emulator`.
