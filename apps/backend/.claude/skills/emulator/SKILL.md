---
name: emulator
description: Manage the Firebase Emulator Suite for Team Notes (Auth, Firestore, Functions, Storage, Hosting) - start, stop, restart or status, plus the env vars online tests need and the usual failures. Use when running online tests or local backend development.
argument-hint: <start|stop|restart|status>
disable-model-invocation: true
---

# Firebase Emulator Suite

Run from the directory that holds `firebase.json` (the project root). Read the `emulators`
block in `firebase.json` first: the ports there are the truth. Never change them without
updating every test setup file that references them (and this skill).

## Ports (Firebase defaults; confirm in firebase.json)
```text
auth:      127.0.0.1:9099
functions: 127.0.0.1:5001
firestore: 127.0.0.1:8080
hosting:   127.0.0.1:5000
storage:   127.0.0.1:9199
ui:        127.0.0.1:4000
```
`singleProjectMode: true` keeps every emulator on one project id.

## Project id
Use `demo-team-notes`. A `demo-` prefixed id is recommended: the emulators then cannot
reach real cloud resources. Online test setup must use the same id.

## Commands (`$ARGUMENTS`)

### start
Interactive development (foreground):
```bash
npx firebase emulators:start --only firestore,auth,functions --project demo-team-notes
```
Add `storage`, `hosting` only when needed. Build first: the Functions emulator runs the compiled
output (`lib/`), not `src/`:
```bash
npm --prefix functions/ run build
```
For automated test runs do NOT use `start`; use `firebase emulators:exec` (see `run-tests`), which
starts, runs and shuts down in one go.

### stop
Kill whatever holds the configured ports.

PowerShell (Windows):
```powershell
foreach ($port in 9099, 5001, 8080, 5000, 9199, 4000) {
  $owners = (Get-NetTCPConnection -LocalPort $port -ErrorAction SilentlyContinue).OwningProcess | Sort-Object -Unique
  foreach ($p in $owners) { Stop-Process -Id $p -Force -ErrorAction SilentlyContinue }
}
```
Git Bash (Windows):
```bash
for port in 9099 5001 8080 5000 9199 4000; do
  pid=$(netstat -ano | grep ":$port " | grep LISTENING | awk '{print $5}' | head -1)
  [ -n "$pid" ] && cmd //c "taskkill /PID $pid /F"
done
```
macOS / Linux:
```bash
for port in 9099 5001 8080 5000 9199 4000; do lsof -ti tcp:$port | xargs -r kill -9; done
```
Then confirm the ports are free (see status). A leftover `java` process (Firestore emulator)
holding 8080 after a test run is the most common culprit on Windows.

### restart
Run stop, then start.

### status
```bash
netstat -ano | grep -E ":(9099|5001|8080|5000|9199|4000) " || echo "No emulators running"
```
(macOS/Linux: `lsof -i -P | grep -E ':(9099|5001|8080|5000|9199|4000)'`.) Report which ports are
bound and by which PID.

## Env vars for online tests
Set them in the online test setup file (e.g. `functions/src/__tests__/online/setup.ts`),
before the Admin SDK initialises:
```text
FIRESTORE_EMULATOR_HOST=127.0.0.1:8080
FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099
FIREBASE_STORAGE_EMULATOR_HOST=127.0.0.1:9199
GCLOUD_PROJECT=demo-team-notes
```
`firebase emulators:exec` also exports the host vars to the child process.

## Troubleshooting
- **"Port X is not open" / "port taken"**: an earlier emulator still runs. Stop, then retry.
- **`emulators:exec` hangs**: an emulator crashed. Stop everything and rerun.
- **Tests cannot connect**: env vars missing or set after `initializeApp()`; project id differs
  from the emulator's (check `singleProjectMode` and `GCLOUD_PROJECT`).
- **App Check rejections**: tests must not depend on App Check; check that enforcement is not
  read from a non-emulator config.
- **Stale functions code**: rebuild; the emulator serves `lib/`.
- **Never point online tests at a real project's live resources** (`demo-team-notes`, `none`). If the project's scripts use a real dev id as the emulator project id, keep it, but only behind the emulators; never use a prod id.

## Related skills
`run-tests`, `write-tests`.
