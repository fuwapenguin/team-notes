# Deployment

Environments, what each merge deploys, versioning, signing, secrets, the production gate, rollback and release checklists. Branches and pull requests are in [git-workflow.md](git-workflow.md); the flavors in [flavors.md](flavors.md).

## What is real in this repo and what is an example

| Part | State |
|---|---|
| Emulators, tests, `pr_checks.yml` | Real; runs on every PR into and push to `dev`, `staging` and `main` |
| Branches `dev`, `staging`, `main` with rulesets | Real; `dev` is the default branch |
| `branch-flow.yml` | Real; required on PRs into `staging` and `main` |
| `example-golden.yml` | Real; runs on PRs into `staging` or `main` with the label `run-golden`, or by hand |
| `example-nightly.yml` | Runs by hand; the nightly schedule is switched off by `TN_ENABLE_SCHEDULED_CHECKS` |
| Flavors `dev`, `staging`, `prod` (Android, web) | Real; all three use the emulator-only Firebase options |
| iOS schemes | Not built; steps in [flavors.md](flavors.md#add-the-ios-schemes) |
| `.firebaserc` aliases `development`, `staging`, `production` | Real file, placeholder ids (`demo-team-notes-dev`, `-stg`, `-prod`) |
| `example-deploy-backend.yml`, `example-release-{android,ios,web}.yml` | Examples: manual dispatch only, switched off by `TN_ENABLE_RELEASE_WORKFLOWS`, placeholder secret names |
| `example-smoke.yml` | Example: called after a web deploy; the 6-hourly schedule is skipped unless `TN_SMOKE_URL` is set |
| Firebase projects, GitHub environments, store listings, signing keys | Do not exist; you create them |

Firebase uses the `demo-` prefix for demo projects, which have "no real Firebase configuration and no live resources" ([Firebase docs](https://firebase.google.com/docs/emulator-suite/use_hosting)); the placeholder ids are not projects you own, so the backend and web workflows have nothing of yours to deploy to even when switched on. The Android and iOS workflows use no project id; there only the switch and the missing secrets stop them.

## Environments

| Environment | Branch | Flavor | Firebase project (alias in `apps/backend/.firebaserc`) | GitHub environment | Android (Play) | iOS | Web |
|---|---|---|---|---|---|---|---|
| Development | `dev` | `dev` | `development` | `development` | Internal testing | none (local runs) | Firebase Hosting of the dev project |
| Staging | `staging` | `staging` | `staging` | `staging` | Closed testing (`alpha`) | TestFlight | Firebase Hosting of the staging project |
| Production | `main` | `prod` | `production` | `production`, required reviewers | Production, uploaded as a draft | TestFlight, then App Store by hand | Firebase Hosting of the production project |

Each Android flavor has its own application id, so each is its own Play Console app; the same goes for each iOS bundle id in App Store Connect. The `default` alias stays `demo-team-notes`, the project the emulators use; `npm run serve` and the emulator test scripts also pass `--project demo-team-notes` themselves.

## What a merge triggers

The target setup (ADR [0011](../architecture/adr/0011-deploys-run-in-ci-from-environment-branches.md)): the branch is the environment, and a merge deploys it after the checks pass.

| Merge into | Backend | Android | iOS | Web |
|---|---|---|---|---|
| `dev` | rules, indexes, functions to `development` | AAB to Play internal testing | none | Hosting on `development` |
| `staging` | the same to `staging` | AAB to Play closed testing | IPA to TestFlight | Hosting on `staging` |
| `main` | the same to `production`, after a reviewer approves | AAB to Play production as a draft | IPA to TestFlight | Hosting on `production`, after a reviewer approves |

The example workflows implement each column:

| Workflow | Does |
|---|---|
| `example-deploy-backend.yml` | `firebase deploy --only firestore,functions --project <environment>` after lint, build and unit tests, then checks that every exported function is deployed |
| `example-release-android.yml` | `flutter build appbundle --flavor <flavor>`, signs it, uploads to the Play track |
| `example-release-ios.yml` | `flutter build ipa --flavor <flavor>`, signs it, uploads to TestFlight |
| `example-release-web.yml` | `flutter build web -t lib/main_<flavor>.dart`, deploys to Firebase Hosting, then runs `example-smoke.yml` against `https://<project id>.web.app` |

Today they only run by hand (`workflow_dispatch`) and stop in their first job unless the repository variable `TN_ENABLE_RELEASE_WORKFLOWS` is `true`. Each one also refuses to run when the chosen environment does not match the branch it was started from (`production` only from `refs/heads/main`). That check lives in the workflow file, which anyone with write access can change on their own branch, so the real boundary is on the GitHub environments: limit each one to its branch (below; for a private repository this depends on your plan, see [the plan caveat](#the-explicit-yes-for-production)). To deploy on merge, replace `workflow_dispatch` with `push` on the matching branch and derive the environment from the branch name.

### Hosting

`apps/backend/firebase.json` has no `hosting` block yet; the web workflow stops with an error until you add one:

```json
"hosting": {
  "public": "web-dist",
  "ignore": ["firebase.json", "**/.*"],
  "rewrites": [{"source": "**", "destination": "/index.html"}]
}
```

The workflow copies `apps/app/build/web` to `apps/backend/web-dist` (ignored by git) before deploying. With a `hosting` block, `firebase emulators:start` also starts the Hosting emulator, so change the `serve` script in `apps/backend/functions/package.json` to pass `--only auth,firestore,functions` if you do not want it.

## Versioning

- `apps/app/pubspec.yaml` holds `version: X.Y.Z+build`. `X.Y.Z` is the version name users see; bump it by hand on `dev`.
- The build number must rise with every upload to a store. The Android and iOS workflows pass `github.run_number` plus the repository variable `TN_BUILD_NUMBER_OFFSET` as `--build-number`; the run number rises with each run of that workflow. The variable is required: the workflows stop when it is missing or not a whole number. Set it after the first manual upload (below) to at least the highest build number already in Play Console or App Store Connect, or `0` if there is none.
- Tag each production release `vX.Y.Z` on `main` ([git-workflow.md](git-workflow.md#release-tags)).

## Signing

### Android

1. Create an upload keystore once and keep it outside the repo:

   ```bash
   keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```

2. Enrol in Play App Signing; Google holds the app signing key, you keep the upload key.
3. Give `apps/app/android/app/build.gradle.kts` a `release` signing config that reads `android/key.properties` (`storeFile`, `storePassword`, `keyAlias`, `keyPassword`), and use it for the `release` build type. Today the release build type signs with the debug key so `flutter run --release` works without a keystore.
4. Locally, write `apps/app/android/key.properties` yourself. In CI the Android workflow writes it from secrets and deletes it at the end.

`key.properties`, `*.jks` and `*.keystore` are ignored by `apps/app/android/.gitignore`.

### iOS

1. In the Apple Developer portal, register one bundle id per flavor (`dev.example.teamNotes.dev`, `.stg`, and `dev.example.teamNotes`).
2. Create an Apple Distribution certificate and export it as `.p12` with a password.
3. Create an App Store provisioning profile per bundle id.
4. Create an App Store Connect API key (Users and Access, Integrations) for uploads.
5. Do the first upload of each app by hand from Xcode; CI uploads after that. Then set the repository variable `TN_BUILD_NUMBER_OFFSET` to at least the highest build number uploaded by hand on any store (Android's first bundle in Play Console counts too), so the first CI build is higher ([Versioning](#versioning)).

## Secrets and where they live

Never in the repo: gitleaks runs in CI (`secret-scan`) and in the pre-push hook. Store secrets as **environment secrets** on the GitHub environment that uses them (`development`, `staging`, `production`); GitHub only hands them to jobs that name that environment, and only after its protection rules pass. Environment secrets in a private repository need GitHub Pro, Team or Enterprise (see [the plan caveat](#the-explicit-yes-for-production)).

| Name (placeholder) | Kind | Used by |
|---|---|---|
| `TN_ENABLE_RELEASE_WORKFLOWS` | repository variable | all example release workflows (switch) |
| `TN_ENABLE_SCHEDULED_CHECKS` | repository variable | `example-nightly.yml` (switch for the schedule) |
| `TN_SMOKE_URL` | repository variable | `example-smoke.yml` (URL for the scheduled smoke test) |
| `TN_BUILD_NUMBER_OFFSET` | repository variable | Android and iOS release workflows (added to the run number) |
| `TN_GCP_WIF_PROVIDER`, `TN_GCP_DEPLOY_SA` | environment variables | backend and web deploys (Workload Identity Federation; no key file) |
| `TN_ANDROID_KEYSTORE_B64`, `TN_ANDROID_KEYSTORE_PASSWORD`, `TN_ANDROID_KEY_ALIAS`, `TN_ANDROID_KEY_PASSWORD` | environment secrets | Android signing |
| `TN_PLAY_SERVICE_ACCOUNT_JSON` | environment secret | Play upload |
| `TN_IOS_CERT_P12_B64`, `TN_IOS_CERT_PASSWORD`, `TN_IOS_PROFILE_B64` | environment secrets | iOS signing |
| `TN_ASC_KEY_ID`, `TN_ASC_ISSUER_ID`, `TN_ASC_KEY_P8_B64` | environment secrets | TestFlight upload |
| `TN_APPLE_TEAM_ID`, `TN_IOS_BUNDLE_ID`, `TN_IOS_PROFILE_NAME` | environment variables | iOS export options |

Rename them as you like; keep them per environment so a staging job can never read a production credential.

Lock the environments down, because the guard step in a workflow is only a convenience:

- **Deployment branches:** limit `development` to `dev`, `staging` to `staging` and `production` to `main` (environment settings, Deployment branches and tags, Selected branches). A workflow copied onto another branch then gets no secrets.
- **Workload Identity Federation:** give the provider an attribute condition that accepts only this repository and the matching branch or environment, so a token from another repo or branch cannot deploy.
- **Least privilege:** the Google Cloud deploy account gets only the roles a Firebase deploy needs, per project (`ci-security-controls` skill).

## The explicit yes for production

Nothing reaches production without a person saying yes for that release (ADR [0010](../architecture/adr/0010-three-projects-production-only-with-explicit-yes.md)):

1. **The merge into `main`** is a pull request from `staging` that passes the checks.
2. **The `production` GitHub environment** has required reviewers. Every production job waits until one of them approves that run. This needs a public repository or a plan that has required reviewers for private ones (below).
3. **Store releases** stay manual: the Play upload is a draft and the App Store submission happens in App Store Connect.
4. **Agents and manual commands:** the `protect-prod` hook in each app's Claude setup (`.claude/hooks/protect-prod.sh`) blocks a `firebase deploy` whose `--project` contains `prod` (so `--project production` too) and a deploy without `--project`, unless the owner allows that one action. Its list of production project ids (`PROD_PROJECT_IDS`) is `none` in this template; add the real production id when it exists.

**Your GitHub plan decides whether part 2 exists.** GitHub's environment docs ([Deployments and environments](https://docs.github.com/en/actions/reference/workflows-and-actions/deployments-and-environments), checked 2026-12-09): "If you are on a GitHub Free, GitHub Pro, or GitHub Team plan, required reviewers are only available for public repositories." The same page limits environment secrets in private repositories to GitHub Pro, Team or Enterprise, and deployment branch rules in private repositories to Pro or Team and up. For a private repository without required reviewers, pick one:

- make the repository public, which brings required reviewers on every plan;
- move to a plan that has required reviewers for private repositories;
- deploy production by hand (ADR 0011 option C): leave the production jobs switched off, let CI build and test, and have the owner run the production deploy and store upload, still with the `protect-prod` hook's explicit allow.

Create the `production` environment with its reviewers and its `main`-only branch rule before switching a workflow on. A workflow that names an environment that does not exist yet makes GitHub create it without any protection.

## Rollback

| What | How |
|---|---|
| Backend code | Revert the PR on `dev` and promote the revert through `staging` to `main`; each merge redeploys. Cloud Functions has no one-click rollback, and the workflows deploy only from the environment's branch, not from a tag. |
| Firestore rules | Same as backend code; the Firebase console also keeps earlier rules versions you can publish again. |
| Indexes | Redeploying an older `firestore.indexes.json` does not by itself remove indexes added since; check them in the console. |
| Android | Halt the staged rollout in Play Console; ship a fixed build with a higher build number. A store build cannot be downgraded. |
| iOS | Remove the build from sale or from TestFlight testing; ship a fixed build. |
| Web | Firebase console, Hosting, release history: roll back to an earlier release. Then revert the cause and promote the revert. |
| Data | Restore from a Firestore backup ([production checklist](production-checklist.md#operations)). |

## Release checklists

### Staging

1. [ ] Everything for the release is merged into `dev` and the checks are green.
2. [ ] The version name in `pubspec.yaml` is bumped if users should see a new version.
3. [ ] Open the PR `dev` -> `staging`; `branch-flow` and the PR checks pass.
4. [ ] Merge with a merge commit.
5. [ ] The backend deploy to `staging` succeeded; the functions list in the console shows the new versions.
6. [ ] The Android build is in closed testing, the iOS build in TestFlight, the web app on the staging Hosting URL.
7. [ ] Testers ran the release on real devices; findings are fixed on `dev` and promoted again.

### Production

1. [ ] Staging is tested and approved.
2. [ ] A data migration or rules change has its rollback steps written in the PR ("How to revert").
3. [ ] Open the PR `staging` -> `main`; `branch-flow` and the PR checks pass.
4. [ ] Merge with a merge commit.
5. [ ] A required reviewer approves the `production` deployment in the run (or, where the plan has no required reviewers, the owner runs the production deploy by hand).
6. [ ] The backend deploy succeeded; check the function logs for errors.
7. [ ] Release the Android draft in Play Console (staged rollout if you like) and submit the iOS build for review in App Store Connect.
8. [ ] The web app is live on the production Hosting URL.
9. [ ] Tag `vX.Y.Z` on `main` and push the tag.

## Local build commands

From `apps/app`. A release or profile build does not use the emulators unless built with `--dart-define=USE_EMULATOR=true`. While a flavor still carries the emulator-only `demo-` options, such a build stops at startup with a "cannot connect" screen and a `StateError`, until the flavor points at a real project ([flavors.md](flavors.md#point-a-flavor-at-a-real-firebase-project)).

```bash
# Android (debug-key signed until you add a release signing config)
flutter build apk --flavor dev -t lib/main_dev.dart
flutter build appbundle --flavor staging -t lib/main_staging.dart
flutter build appbundle --flavor prod -t lib/main_prod.dart

# Web (output in build/web)
flutter build web -t lib/main_dev.dart
flutter build web -t lib/main_staging.dart
flutter build web -t lib/main_prod.dart

# iOS, once the schemes exist (macOS only)
flutter build ipa --flavor staging -t lib/main_staging.dart
flutter build ipa --flavor prod -t lib/main_prod.dart
```

Backend, from `apps/backend`, once the aliases hold real project ids. Name the project on every deploy; never rely on `firebase use`:

```bash
firebase deploy --only firestore,functions --project development
```

Deploys to `staging` and `production` go through CI, not a laptop. If the CLI asks for a confirmation in CI it fails, because it runs non-interactive; `--force` answers yes but also deletes functions that are no longer in the source, so add it only on purpose.
