---
name: firebase-gcp
description: Firebase and Google Cloud setup for Team Notes — one project per environment, region and data location, core services (Firestore, Auth, Functions 2nd gen, Storage, App Check, FCM, Secret Manager), emulators, deploy targeting and prod safety, secrets, API key restrictions. Use when deploying, running emulators, touching infrastructure, adding a Firebase or GCP service, or running a script against a real project.
---

# Firebase and Google Cloud

The project's real configuration lives in `.firebaserc`, `firebase.json`, `../backend/functions/package.json` and the functions entry point. Read them before relying on anything below; this skill holds the conventions, the files hold the values.

## Projects

One Firebase/GCP project per environment, never shared:

| Environment | Project id | Notes |
|---|---|---|
| dev / staging | `demo-team-notes` | Daily work, QA, emulator debug tokens |
| prod | `none` | Live users. Handle with extreme care |

- `.firebaserc` defines the aliases (`dev`, `staging`, `prod`). Its `default` alias must point to dev, never prod.
- Each flavor (none (single emulator build)) has its own entry point (`main_<flavor>.dart`), `firebase_options_<flavor>.dart`, `google-services.json` (`android/app/src/<flavor>/`) and `GoogleService-Info.plist` per scheme. Regenerate with `flutterfire configure --project=<id> --out=...`; see `flutter-flavors`.
- A demo that shares a pre-existing project with another app: that app's collections, rules blocks and indexes are not yours. Write only to new collection names; rules and index files are append-only.

## Region and data location

- Functions region: `europe-west4`, set once with `setGlobalOptions({ region: ... })` in the functions entry point and read from a constants file. No per-function overrides (flag them in review). Functions deployed without a region land in `us-central1`: extra latency and possibly data outside the agreed location.
- Firestore location: `eur3`. It cannot be changed after the database is created. Storage bucket in a matching region.
- For EU personal data, every service that stores or processes it stays in the EU; see `privacy-and-compliance`.
- Never change a region without explicit approval from the owner.
- Client callables use the same region constant: `FirebaseFunctions.instanceFor(region: ...)`. Never hardcode the region string at call sites.

## Core services

**Firestore (Native mode).**
- Field names mirror model field names exactly (camelCase). Collection names come from one constants source per language (Dart and TypeScript mirror each other).
- If the project uses a named database instead of `(default)`, `FirebaseFirestore.instance` and a bare `getFirestore()` silently hit `(default)`. Route every access through one provider (`getDb()` / a Firestore provider) that selects the database.
- Enable point-in-time recovery and scheduled backups on prod before launch.
- Multi-document updates use a transaction or batched write.

**Authentication.** Providers as configured in the console; user profile documents live in Firestore and are created by the backend. See `authentication-flow`.

**App Check.**
- Providers: Play Integrity (Android), App Attest with DeviceCheck fallback (iOS), reCAPTCHA Enterprise (web, site key per flavor), debug provider in dev with registered debug tokens.
- Enforced on callables (`enforceAppCheck: true` in function options) and on Firestore/Storage in the console, in every environment that real users touch.
- Client and server must change together. Turning enforcement on server-side before the client initialises App Check makes every call fail with `unauthenticated`. An env-flag toggle (`enforceAppCheck: process.env.APP_CHECK === 'true'`) is acceptable only if prod has it on; verify per environment.
- A callable returning `unauthenticated` after a fresh build: check App Check first (function logs).

**Cloud Storage.** Paths come from one storage-paths helper; rules in `storage.rules`. See `media-image-handling` and `firestore-security-patterns`.

**Cloud Messaging (FCM).** Tokens synced to the user's document by the notification service. See `notifications`.

**Other services** (enable only when used): Cloud Scheduler for scheduled functions, Remote Config for feature flags, Pub/Sub, Cloud Tasks.

## Secrets

- All API keys and secrets in Google Cloud Secret Manager, per project. Never in code, `.env` files committed to git, Firestore, or the client bundle.
- 2nd gen: `defineSecret('NAME')`, bound per function in the options (`secrets: [mySecret]`), read with `mySecret.value()` inside the handler. Never `process.env.NAME` for a secret, and never read it at module load.
- Set with `firebase functions:secrets:set NAME --project <id>`. The legacy `functions:config` API does not exist for 2nd gen; use params and secrets.
- Emulator secrets come from `.secret.local` (gitignored). Keystores and service-account JSON live in a gitignored folder, never committed.

## API keys and Google Cloud APIs

- Enable only the APIs the product uses, on each project.
- Client keys (Maps SDK etc.): restricted by Android package + SHA-1 and iOS bundle id, and to the specific APIs.
- Server keys: restricted to the server-side APIs they call, stored in Secret Manager, called only from functions (a proxy callable for Places/Geocoding etc.).
- Restrict by referrer or IP where the platform allows.
- Service accounts and domain-wide delegation: least scopes, documented, keys rotated; prefer workload identity over downloaded keys.

## Emulators

```bash
firebase emulators:start --project <dev project id>   # one id from demo-team-notes
```

- Default ports: Auth 9099, Functions 5001, Firestore 8080, Storage 9199, UI 4000. Check for collisions before starting. `firebase.json` is authoritative.
- `singleProjectMode: true` makes the emulator use the active alias.
- A `serve` script that starts only the functions emulator does not start Auth/Firestore; run `firebase emulators:start` for the full suite.
- Flutter connects via a dart-define (e.g. `--dart-define=USE_EMULATORS=true --dart-define=EMULATOR_HOST=10.0.2.2`). `10.0.2.2` is the Android emulator's loopback to the host; a USB device needs the machine's LAN IP; desktop and iOS simulator use `localhost`.

## Deploy

<dev> = one dev project id from demo-team-notes (one id per command, never the whole list):

```bash
firebase deploy --only functions --project <dev>
firebase deploy --only functions:<group> --project <dev>          # one group
firebase deploy --only functions:<group>.<name> --project <dev>   # one function
firebase deploy --only firestore:rules --project <dev>
firebase deploy --only firestore:indexes --project <dev>
firebase deploy --only storage --project <dev>
```

- **Always pass `--project`.** A bare `firebase deploy` uses whatever alias is active.
- Order: dev, then staging, then prod. Rules, indexes and functions are per project; a change on dev does not propagate.
- Before deploying functions: lint, build and test pass (`firebase.json` `predeploy` should run lint/build so a failure blocks the deploy).
- Security rules are reviewed and emulator-tested before staging or prod.
- A full `firebase deploy` deploys functions, rules, indexes and storage rules together; prefer `--only`.

## Prod safety

- Development work always targets dev. Never run one-off scripts, imports, deletes or deploys against `none` without explicit confirmation from the owner for that operation.
- The `protect-prod` hook stops prod-targeting commands. In Default or Accept-edits mode the app asks the owner to approve that one command; in bypass, auto or dontAsk mode it blocks, and the owner runs the command in their own terminal. Claude has no override of its own.
- What the hook does and does not do:
  - It blocks known verbs (deploy, import, delete, gcloud) and any interpreter (`node`, `npm`, `python`, `dart`, ...) when the command also names a prod project id. A dry run or a count against prod needs the owner's approval too.
  - It does not block every command that merely contains the id; verify against the hook's config before planning around it.
  - It matches command text, so it also fires on a command that only quotes those words.
  - It cannot see what a script does once running, or which project a script resolves from its own config.
- So one-off and migration scripts carry their own guard: dry-run by default, an explicit `--apply` flag, print and verify the target project id before writing, refuse prod unless a dedicated flag is set.

## Data layer standards

- Only repositories touch Firebase SDKs (`FirebaseFirestore`, `FirebaseAuth`, `FirebaseFunctions`, `FirebaseStorage`). See `firebase-helper` and `flutter-clean-architecture`.
- Date fields use `@TimestampConverter()` / `@NullableTimestampConverter()`; errors go through the error mapper.
- Scoped data (active tenant/project) comes from a provider, never a hardcoded id or a global.
- Money is integer minor units or a decimal type, never floating point. See `money-handling`.

## Verify when in doubt

- `.firebaserc`, `firebase.json`, functions `package.json` and entry point.
- `firebase projects:list` for project status.
- `gcloud firestore databases describe --database='(default)' --project=<id>` for database location and mode.

## Common mistakes

1. Deploying without `--project`.
2. Working around a protect-prod block (rewording the command, a script, an override file) instead of asking the owner.
3. Lint failure discovered at deploy time.
4. App Check enforced server-side without the client init (or the reverse in prod).
5. Per-function region overrides.
6. Emulator port collisions.
7. Secrets in env files, Firestore or code.
8. Assuming a rules change on dev reached staging or prod.
