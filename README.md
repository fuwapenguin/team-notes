# Team Notes

A Flutter app and a Firebase backend for shared team notes: sign up, create a team, add members as editor or viewer, write notes together, rename a team you own or delete it once you are its only member, and export or delete your own data (GDPR). Everything runs on the Firebase Emulator Suite with the demo project `demo-team-notes`; no real Google Cloud project is needed.

| Path | What |
|---|---|
| `apps/app/` | The Flutter app (Riverpod, GoRouter, Freezed, flutter_hooks), English and Dutch, with its tests |
| `apps/backend/` | Firestore rules and Cloud Functions; see [apps/backend/README.md](apps/backend/README.md) |
| `docs/` | Shared: architecture (data model, ADRs), compliance and development notes |
| `.github/workflows/` | `pr_checks.yml` (runs on every PR into `main`) and `example-*.yml`: release workflows and a branch-order check, all switched off |

Each app has its own Claude Code setup; see [Working with Claude Code](#working-with-claude-code).

The data contract the app and the backend share is [docs/architecture/data/data-model.md](docs/architecture/data/data-model.md).

## Requirements

- Flutter 3.50.2 (the version CI uses)
- For the backend: Node 24, Java 21 and the Firebase CLI 15.38.1: `npm i -g firebase-tools@15.38.1`

## Run it locally

1. Start the emulators (Auth 9099, Firestore 8080, Functions 5001, UI 4000):

   ```bash
   cd apps/backend/functions
   npm ci
   npm run serve
   ```

2. In a second terminal:

   ```bash
   cd apps/app
   flutter pub get
   flutter run -d chrome
   ```

A debug build connects to the emulators on `127.0.0.1` by default. On the Android emulator the host machine is `10.0.2.2`:

```bash
flutter run --flavor dev -t lib/main_dev.dart -d emulator-5554 --dart-define=EMULATOR_HOST=10.0.2.2
```

The debug Android manifest allows cleartext traffic for this; release builds do not. The app refuses any other `EMULATOR_HOST`, so sign-ins never cross a network in plain HTTP. On a physical Android device over USB, forward the ports and keep the default host:

```bash
adb reverse tcp:9099 tcp:9099 && adb reverse tcp:8080 tcp:8080 && adb reverse tcp:5001 tcp:5001
```

Create an account in the app. New accounts must verify their email before they can use the app or be added to a team (the Firestore rules enforce this too); until then only the verify screen and "Account and data" (export, delete, sign out) are open. The Auth emulator sends no real email: it prints the verification link in the emulator terminal, and lists pending links at http://127.0.0.1:9099/emulator/v1/projects/demo-team-notes/oobCodes. Open the link, then tap "I've verified my email" in the app. The members screen adds people by email, so create and verify a second account to try roles.

If the emulator terminal shows `Failed to load function definition from source ... Timeout after 10000` (a busy machine, for example while Flutter compiles), the app's calls to the functions fail. Run `npm run build` in `apps/backend/functions` to make the emulator load them again, or start it with a longer limit in seconds: `FUNCTIONS_DISCOVERY_TIMEOUT=30 npm run serve`.

On Windows, an Android build can fail with `Could not close incremental caches` and, further down the stack trace, `this and base files have different roots`. That happens when the project and the pub cache (by default `%LOCALAPPDATA%\Pub\Cache`) are on different drives: Kotlin's incremental compiler cannot relate paths across drives. Either keep both on one drive (set `PUB_CACHE` to a folder on the project's drive and run `flutter pub get` again), or turn off Kotlin incremental builds for your machine only by adding `kotlin.incremental=false` to `%USERPROFILE%\.gradle\gradle.properties`.

## Checks

The same checks run in CI (`.github/workflows/pr_checks.yml`). App, from `apps/app`:

```bash
flutter pub get
flutter gen-l10n
dart run build_runner build --delete-conflicting-outputs
dart analyze --fatal-infos
dart format --output=none --set-exit-if-changed lib test
flutter test --coverage
```

Run `dart analyze` without a path: a scoped run skips the riverpod_lint plugin. Generated files (`*.g.dart`, `*.freezed.dart`, `apps/app/lib/localization/app_localizations*.dart`) are committed; regenerate them with the full `build_runner build`, never with `--build-filter`.

Backend, from `apps/backend/functions`:

```bash
npm ci
npm run lint && npm run format:check && npm run build && npm run typecheck
npm test
npm run test:rules:emul
npm run test:online:emul
```

Test counts on 2026-12-09:

| Suite | Tests |
|---|---|
| App (unit and widget) | 332 |
| Backend unit | 67 |
| Firestore rules (emulator) | 76 |
| Functions online (emulators) | 31 |

What the suites do not cover is listed in [docs/development/testing.md](docs/development/testing.md).

Before pushing, enable the git hooks once per clone. `.githooks/pre-push` scans pushed commits for secrets with [gitleaks](https://github.com/gitleaks/gitleaks) (install it first) and runs the app and backend checks before a push to `main`:

```bash
git config core.hooksPath .githooks
```

## Firebase options and a real project

The app ships with emulator-only options in `apps/app/lib/data/firebase/firebase_options_emulator.dart`: a `demo-` project id and placeholder keys. Firebase treats a `demo-` project as one with no live resources, so the keys open nothing; they are safe to publish and work only against the emulators.

To point the app at a real Firebase project (with flavors, once per flavor and project, as in [docs/development/flavors.md](docs/development/flavors.md#point-a-flavor-at-a-real-firebase-project)):

1. Create the project and enable Email/Password sign-in, Firestore and Cloud Functions in region `europe-west4`.
2. Generate one options file per flavor with the FlutterFire CLI, from `apps/app`, using the per-flavor `flutterfire configure` command in [docs/development/flavors.md](docs/development/flavors.md#point-a-flavor-at-a-real-firebase-project) (`firebase_options_dev.dart`, `firebase_options_staging.dart`, `firebase_options_prod.dart`).
3. In `apps/app/lib/flavor_config.dart`, import each file with a prefix (`as dev_options`, `as staging_options`, `as prod_options`; all three define `DefaultFirebaseOptions`), give the flavor `dev_options.DefaultFirebaseOptions.currentPlatform` (and so on) instead of `emulatorFirebaseOptions`, and set its `useEmulators` to `false`. The configs are already `static final`, so the getter compiles there.
4. Deploy the rules and functions from `apps/backend/` to that project.

Firebase web and mobile API keys identify the project; they are not secrets, but restrict them in the Google Cloud console and add App Check. [docs/development/production-checklist.md](docs/development/production-checklist.md) lists what a real deployment adds.

## Environments and releases

The app has three flavors, `dev`, `staging` and `prod` (Android and web; iOS schemes still to add), each meant for its own Firebase project and branch: `dev` -> `staging` -> `main`. In this template all three run on the emulators. The release workflows in `.github/workflows/example-*.yml` are examples: they only start by hand and stop unless the repository variable `TN_ENABLE_RELEASE_WORKFLOWS` is `true`. `example-branch-flow.yml` (PRs into `staging` only from `dev`, into `main` only from `staging`) runs on PRs but skips its job unless `TN_ENFORCE_BRANCH_FLOW` is `true`.

| Doc | What |
|---|---|
| [docs/development/flavors.md](docs/development/flavors.md) | The flavors, how to run each, pointing one at a real project, adding the iOS schemes |
| [docs/development/git-workflow.md](docs/development/git-workflow.md) | Branches, rulesets, promotion order check, commits, PRs, pre-push hook, tags |
| [docs/development/deployment.md](docs/development/deployment.md) | Environments, what each merge deploys, signing, secrets, the production gate, rollback, release checklists |

## Working with Claude Code

`apps/app/.claude/` and `apps/backend/.claude/` hold the [Claude Code](https://docs.claude.com/en/docs/claude-code/overview) setup this project is built with: review agents (code-reviewer, bug-hunter, security, data-architect, compliance), skills with the project's conventions, hooks that format code, run the analyzer or linter and block secrets, and path-scoped rules. Each app's `CLAUDE.md` holds its architecture and standards; the root `CLAUDE.md` holds what applies to both. Start a session inside `apps/app` or `apps/backend` so the matching setup loads. The setup comes from a private shared library; `.claude/library.lock.json` records the project values it was installed with.

## License

See [LICENSE](LICENSE).
