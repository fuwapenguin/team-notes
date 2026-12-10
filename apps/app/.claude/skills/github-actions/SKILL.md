---
name: github-actions
description: CI/CD with GitHub Actions — PR checks, per-branch dev/staging/prod builds, backend deploys, GitHub Secrets and signing material. Use when adding or modifying a workflow, a release pipeline, a deploy job or a CI secret.
user-invocable: false
---

# GitHub Actions

The workflow files in `../../.github/workflows/` are the fact; this skill is a summary. Read them before
changing anything, and update this file in the same change. The full plan (environments, secrets, the
production gate, rollback) is in `../../docs/development/deployment.md` and `git-workflow.md`.

## Branches and flavors

```
feature/* → dev → staging → main
```

Three flavors, `dev`, `staging` and `prod` (`lib/main_<flavor>.dart`, Android `productFlavors`; iOS schemes
not built yet). Branch `dev` → flavor `dev` → environment `development`; `staging` → `staging` → `staging`;
`main` → `prod` → `production`. All three flavors use the emulator-only `demo-team-notes` options until they
point at real projects (`../../docs/development/flavors.md`). The repository uses `main` only today.

## Workflows

| Workflow | Trigger | Does |
|---|---|---|
| `pr_checks.yml` | PR into and push to `dev`, `staging`, `main`; manual; called by other workflows | `secret-scan` (gitleaks), `app`, `backend` jobs |
| `branch-flow.yml` | PR into `staging` or `main` | `branch-flow`: PR into `staging` only from `dev`, into `main` only from `staging`, no forks (required check) |
| `example-golden.yml` | PR into `staging` or `main` with label `run-golden`; manual | golden tests on Windows |
| `example-nightly.yml` | daily 03:00 UTC (if `TN_ENABLE_SCHEDULED_CHECKS` is `true`); manual | calls `pr_checks.yml` on `dev` |
| `example-smoke.yml` | called after a web deploy; manual; every 6 h (if `TN_SMOKE_URL` is set) | Playwright boot check of the web app |
| `example-deploy-backend.yml` | manual only | rules, indexes, functions to one environment, then a check that every function deployed |
| `example-release-android.yml` | manual only | signed AAB to a Play track (`internal`, `alpha`, `production` as draft) |
| `example-release-ios.yml` | manual only | signed IPA to TestFlight (needs the iOS schemes) |
| `example-release-web.yml` | manual only | web build to Firebase Hosting, then `example-smoke.yml` |

The release and deploy ones stop in their first job unless
the repository variable `TN_ENABLE_RELEASE_WORKFLOWS` is `true`, and refuse a flavor or environment started
from another branch. None has a `paths:` filter.

## The `app` job

`flutter pub get` → `flutter gen-l10n` and the full `dart run build_runner build --delete-conflicting-outputs`
with a clean `git status` → `dart analyze --fatal-infos` → `dart format --output=none --set-exit-if-changed lib test`
→ `flutter test --coverage`. Never `flutter analyze`: it drops riverpod_lint findings. A coverage step must
enforce a threshold or be left out.

## Secrets and access

- Google Cloud access goes through Workload Identity Federation (`google-github-actions/auth` with the
  environment variables `TN_GCP_WIF_PROVIDER`, `TN_GCP_DEPLOY_SA`). Never a service-account JSON key.
- Signing material and store credentials are **environment secrets** (`TN_ANDROID_*`, `TN_PLAY_*`, `TN_IOS_*`,
  `TN_ASC_*`), per environment, so a staging job never reads a production credential. The full table is in
  `deployment.md`.
- The build number is `github.run_number` plus the required repository variable `TN_BUILD_NUMBER_OFFSET`.
- Required reviewers and private-repository environment secrets depend on the GitHub plan; see the caveat in
  `deployment.md` before relying on them.

## Rules

- Pin every action to a full commit SHA with the version in a comment.
- Pass inputs, secrets and event values to `run:` through `env:`; never interpolate `${{ }}` into a script.
- Write decoded signing material with `umask 077` and remove it in an `if: always()` step.
- Least privilege: `permissions: contents: read` by default, `id-token: write` only on the job that uses
  Workload Identity Federation, `{}` when no token is needed.
- Never commit keystores, `key.properties`, `.p12`, `.p8`, provisioning profiles, `google-services.json`,
  `GoogleService-Info.plist`, service-account JSON or any secret.
- Never skip the analyzer, the format check or the tests in `pr_checks.yml`.
- A workflow that names a GitHub environment that does not exist creates it unprotected: create the
  environment, with its branch rule, first.
