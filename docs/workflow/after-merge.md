# Stages 4 to 6: after the merge

What happens once a change is merged: the deploy per environment, the checks on the live result, and the checks that run on a schedule.

**In this repository** there are no real Firebase projects, so the deploys and the checks after them are examples. The deploy and release workflows stop in a guard job unless they are switched on; the smoke test runs only when called after a web deploy, by hand, or on a schedule once its URL variable is set. Each workflow's header says how. Environments, secrets and signing are in [deployment.md](../development/deployment.md).

## What each merge deploys

The branch is the environment (ADR [0011](../architecture/adr/0011-deploys-run-in-ci-from-environment-branches.md)):

| Merge into | Backend | Android | iOS | Web |
|---|---|---|---|---|
| `dev` | Rules, indexes, functions to `development` | Play internal testing | none | Hosting on `development` |
| `staging` | The same to `staging` | Play closed testing | TestFlight | Hosting on `staging` |
| `main` | The same to `production`, after a reviewer approves | Play production, as a draft | TestFlight | Hosting on `production`, after a reviewer approves |

| Workflow | Does |
|---|---|
| `example-deploy-backend.yml` | Lint, build and unit tests, then `firebase deploy` of the rules, indexes and functions, then the post-deploy function check (below) |
| `example-release-android.yml` | Builds and signs the app bundle, uploads it to the Play track |
| `example-release-ios.yml` | Builds and signs the IPA, uploads it to TestFlight |
| `example-release-web.yml` | Builds the web app, deploys it to Firebase Hosting, then runs the smoke test (below) |

Each workflow refuses an environment that does not match its branch (`production` only from `main`), and switched on, production jobs wait on the `production` GitHub environment until a required reviewer approves the run. Store releases stay manual: the Play upload is a draft, and the App Store submission happens in App Store Connect.

**Catches:** code that only fails once it runs against a real project. The approval step catches a release nobody meant to ship yet.

## After a deploy

A green deploy says the upload worked, not that the app works. Two checks look at the live result.

### Smoke test

`.github/workflows/example-smoke.yml` opens the deployed web app in a headless browser (Playwright, script in `tools/smoke/`) and checks that it boots to the sign-in screen. No sign-in, no credentials.

| Trigger | When |
|---|---|
| Called by `example-release-web.yml` | After every web deploy |
| Schedule, every 6 hours | When the repository variable `TN_SMOKE_URL` is set |
| By hand | With the URL to test |

It alerts: a failed run is a red workflow, which GitHub notifies you about. It does not roll back; that is a deliberate step ([rollback](../development/deployment.md#rollback)).

**Catches:** a deploy that serves a blank page, a broken config, a missing file.

### Post-deploy function check

The last step of the deploy job in `example-deploy-backend.yml` compares the functions exported by the code with the functions Firebase lists for the project (`apps/backend/functions/scripts/verify_deployed_functions.mjs`, with its own unit tests), and fails with the names of any that are missing. It is a step, not a separate job, so a production deploy needs only one approval.

**Catches:** a function that silently did not deploy, so the app calls something that is not there.

## Continuously

### Nightly run

`.github/workflows/example-nightly.yml` runs the full PR suite (`pr_checks.yml`, emulator tests included) on `dev` every night at 03:00 UTC.

- On schedule only when the repository variable `TN_ENABLE_SCHEDULED_CHECKS` is `true`; by hand it always runs.
- Scheduled runs use the default branch, which is `dev`. GitHub turns schedules off in a public repository after 60 days without activity; a push to `dev` turns them on again.

**Catches:** breakage that comes from outside a change, such as a new tool or runner version, or a changed external service. Without it, such a failure lands on the next unrelated PR.

### Dependabot

`.github/dependabot.yml` checks every week for updates to the Dart packages, the backend npm packages and the GitHub Actions, and every month for the pinned Firebase CLI and the smoke test's Playwright version. Each update is a PR into `dev` and goes through the same checks as my own changes. Major updates of `@types/node` are ignored, because the types must match the Node version the functions run on.

I review each update PR: the changelog, and for updates to code generators or core libraries a local run of the generator and the tests.

**Catches:** known vulnerabilities in dependencies, and the risk of falling so far behind that an upgrade becomes a project.

## Promotion and release checklists

The checklists for a promotion to staging and to production, and the rollback steps per part, are in [deployment.md](../development/deployment.md#release-checklists). Before a promotion, `/pre-release` runs the full review sweep and `launch-gate` gives a GO or NO-GO ([while-coding.md](while-coding.md#command-routines)).

Which gate catches which risk, in one table: [gates.md](gates.md).
