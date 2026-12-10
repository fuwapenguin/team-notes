# Git workflow

Branches, protection, commits, pull requests and tags for Team Notes. What each merge deploys is in [deployment.md](deployment.md).

The three branches, the checks and the rulesets below are live in this repository. Only the deploys are examples, because there are no real Firebase projects ([deployment.md](deployment.md#what-is-real-in-this-repo-and-what-is-an-example)). The flow explained stage by stage, with every check, is in [docs/workflow/](../workflow/overview.md).

## Branches

| Branch | Role | Environment |
|---|---|---|
| `dev` | Integration of finished work | `development` |
| `staging` | Release candidate that testers use | `staging` |
| `main` | Production | `production` |

```
feature/... -> dev -> staging -> main
```

1. Branch off `dev` for every change.
2. Merge it into `dev` with a pull request.
3. When `dev` is ready for testers, open a pull request `dev` -> `staging`.
4. When staging is tested and approved, open a pull request `staging` -> `main`.

Production only receives what has been on staging, and staging only what has been on dev. The branch-flow check enforces that order (below).

## Protection (rulesets)

Each branch has a repository ruleset (Settings, Rules, Rulesets) with no bypass list:

| Rule | `dev` | `staging` | `main` |
|---|---|---|---|
| Block deletion | yes | yes | yes |
| Block force pushes | yes | yes | yes |
| Require a pull request | yes | yes | yes |
| Required approvals | 0 solo, 1 in a team | 0 solo, 1 in a team | 0 solo, 1 in a team |
| Required checks | `secret-scan`, `app`, `backend` | same, plus `branch-flow` | same, plus `branch-flow` |
| Allowed merge methods | merge or squash | merge only | merge only |

- **Required checks** are the job names in `.github/workflows/pr_checks.yml` (`secret-scan`, `app`, `backend`) and in `.github/workflows/branch-flow.yml` (`branch-flow`). A check that is not marked required only warns; mark `branch-flow` required, or a PR from the wrong branch can still be merged.
- **Fork pull requests:** Settings, Actions, "Require approval for all external contributors", so a stranger's PR cannot run workflows (or rewrite the required checks it would run) before the owner has looked at it.
- **Merge commits for promotions.** Squashing `dev` into `staging` creates new commits that `dev` never gets, and the next promotion conflicts. Use "Create a merge commit" for `dev` -> `staging` and `staging` -> `main`.
- **Production deploys** also wait for a required reviewer on the `production` GitHub environment ([deployment.md](deployment.md#the-explicit-yes-for-production)). On GitHub Free, Pro or Team that works only in a public repository; for a private one, use a plan that has it or deploy production by hand (same section).

## Promotion order check

`.github/workflows/branch-flow.yml` runs on pull requests into `staging` and `main`. It fails when:

- the PR into `staging` does not come from `dev`;
- the PR into `main` does not come from `staging`;
- the PR comes from a fork (a fork can also have a branch named `dev`).

It reads only the branch names: no checkout, no secrets, and an empty token (`permissions: {}`), so it is safe to run on every pull request, fork PRs included. The rulesets on `staging` and `main` make it a required check.

## Branch names

| Type | Format | Example |
|---|---|---|
| Feature | `feature/<short-description>` | `feature/note-search` |
| Fix | `fix/<short-description>` | `fix/member-list-empty-state` |
| Refactor | `refactor/<short-description>` | `refactor/notes-repository` |
| Docs | `docs/<short-description>` | `docs/deployment-guide` |
| Chore | `chore/<short-description>` | `chore/bump-firebase-tools` |

Lowercase with hyphens. Delete the branch after the merge.

## Commit messages

```
<type>: <short description>

<optional body: why, not what>
```

Types: `feat`, `fix`, `refactor`, `test`, `docs`, `chore`, `ci`. Present tense, lowercase description, first line under 72 characters. Reference an issue when there is one: `fix: keep notes order after edit (#42)`.

## Pull requests

1. Push the branch and open a PR into `dev` (promotions: into `staging` or `main`, see above).
2. Fill in the template (`.github/pull_request_template.md`): what changed, testing with the commands you ran, risk, how to revert.
3. Wait for the required checks. `pr_checks.yml` runs three jobs:
   - `secret-scan`: gitleaks over the whole history of the checked-out commit. On a `pull_request` run `actions/checkout` checks out GitHub's merge commit for the PR (the PR branch merged into its target), so the scan covers every commit of the PR branch plus the target's history; on a `push` run it is the pushed commit.
   - `app`: `flutter pub get`, generated code is current (`gen-l10n`, `build_runner`), `dart analyze --fatal-infos`, `dart format` check, `flutter test --coverage`.
   - `backend`: `npm ci`, lint, Prettier check, `tsc` build and test type-check, unit tests, Firestore rules tests and online tests on the emulators.
4. Run the same checks locally first; the commands are in the [README](../../README.md#checks).
5. Address every review comment, then merge with the method the target branch allows.

## Pre-push hook

`.githooks/pre-push` runs on `git push`. Enable it once per clone:

```bash
git config core.hooksPath .githooks
```

- **Every push, any branch:** `.githooks/secret-scan.sh` scans the pushed commits with gitleaks. Install gitleaks first; without it the push is refused.
- **Every push of a branch with commits:** also `dart analyze --fatal-infos`, the app tests (golden tests excluded) and the backend unit tests (`npm test`). Pushing only tags or deleting a branch skips them. `dev`, `staging` and `main` only take pull requests, so in practice these checks run on feature branches, before the PR.

Bypass only in a real emergency with `git push --no-verify`, and say why in the PR.

## Merge conflicts

1. Update your branch from its target:

   ```bash
   git fetch origin
   git merge origin/dev   # or rebase a branch only you use: git rebase origin/dev
   ```

2. Resolve each file. For generated files (`*.g.dart`, `*.freezed.dart`, `app_localizations*.dart`), take either side and regenerate: `flutter gen-l10n` and `dart run build_runner build --delete-conflicting-outputs` in `apps/app`.
3. Run the checks again (app and backend), then push.
4. A conflict on a promotion PR (`dev` -> `staging`, `staging` -> `main`) means a branch got a commit outside the flow. Fix it on `dev` and promote again; do not resolve it on the promotion PR.

Never force-push `dev`, `staging` or `main`; the rulesets block it.

## Release tags

- The version lives in `apps/app/pubspec.yaml` (`version: X.Y.Z+build`). Bump `X.Y.Z` on `dev` with the change that needs it; CI sets the build number ([deployment.md](deployment.md#versioning)).
- After a production release, tag the merge commit on `main`: `git tag -a vX.Y.Z -m "Team Notes X.Y.Z"` and `git push origin vX.Y.Z`. Tags follow semantic versioning (`v1.0.0`, `v1.1.0`, `v2.0.0`).
- A tag points at what production runs, which makes a rollback target easy to find.

## Hotfixes

There is no shortcut into `main`. A fix goes `fix/...` -> `dev` -> `staging` -> `main` like any change, just quickly. If a rollback is faster than a fix, see [deployment.md](deployment.md#rollback).

## Setting up the flow in your own copy

This repository already runs the flow. In a copy of it, check that:

1. `dev` and `staging` exist, and `dev` is the default branch, so new PRs and Dependabot updates target it.
2. The three rulesets from [Protection](#protection-rulesets) exist; GitHub does not copy rulesets with a template.
3. The `production` GitHub environment has required reviewers before any deploy workflow is switched on ([deployment.md](deployment.md#the-explicit-yes-for-production)).
