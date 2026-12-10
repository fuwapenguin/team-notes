# Stages 2 and 3: push and pull request

Code leaves my machine in two steps: a `git push` to a feature branch, then a pull request into `dev`. Both have their own checks. Branch names, commit messages and merge rules are in [git-workflow.md](../development/git-workflow.md).

## The pre-push hook

`.githooks/pre-push` runs on every `git push`. Enable it once per clone:

```bash
git config core.hooksPath .githooks
```

| Push to | Runs |
|---|---|
| Any branch | `.githooks/secret-scan.sh`: gitleaks scans only the commits being pushed. Without gitleaks installed, the push is refused |
| Any branch with commits | Also: a reminder of open compliance items (never blocks), `dart analyze --fatal-infos`, the app tests (golden tests excluded) and the backend unit tests. Pushing only tags or a branch deletion skips these |

`dev`, `staging` and `main` only take pull requests, so these checks run where they matter: on the feature branch, before the PR is opened.

The emulator suites are left to CI; they take too long for every push. In a real emergency `git push --no-verify` skips the hook, and the pull request says why.

**Catches:** a secret before it reaches GitHub, where it would have to be rotated. A broken build before it reaches a shared branch.

## Pull request checks

Every PR into `dev`, `staging` or `main` runs `.github/workflows/pr_checks.yml`. The same workflow runs on every push to those branches, so a merge is checked again as the combined code.

| Job | Runs | Catches |
|---|---|---|
| `secret-scan` | gitleaks over the full history of the PR's merge commit | Secrets anywhere in the branch, not only in the latest commit |
| `app` | `flutter pub get`, generated code is current (`gen-l10n`, `build_runner`), `dart analyze --fatal-infos`, the format check, all app tests except golden ones, with coverage | Broken code, stale generated files, style drift, regressions |
| `backend` | `npm ci`, ESLint, the Prettier check, `tsc` build and test type check, unit tests, then the Firestore rules tests and the function tests on the emulators | Rules that allow too much, broken callables, type errors |

The rulesets make these three jobs **required**: a PR cannot be merged while one is red or still running. The toolchain is pinned (Flutter, Node, firebase-tools), and every third-party action is pinned to a commit SHA, so a check cannot change under me.

## Branch order

`.github/workflows/branch-flow.yml` runs on PRs into `staging` and `main`. Its job `branch-flow` fails when:

- a PR into `staging` does not come from `dev`;
- a PR into `main` does not come from `staging`;
- the PR comes from a fork.

It reads only the branch names: no checkout, no secrets, no token. The rulesets on `staging` and `main` require it, so production only ever receives what has been through staging.

## Golden tests

Golden tests compare a rendered screen with a stored image, pixel by pixel, in `apps/app/test/golden/`. They catch unintended visual changes that a normal widget test misses: a padding, a colour, a font size.

Rendering differs slightly between operating systems, so they do not run in the normal suite (`--exclude-tags golden`). They run in `.github/workflows/example-golden.yml`, on Windows (the same OS the reference images are made on), when:

- a PR into `staging` or `main` has the label `run-golden`;
- or someone starts the workflow by hand.

When a golden test fails, the workflow uploads the difference images as an artifact. After an intended visual change, update the images on Windows and commit them:

```bash
cd apps/app
flutter test --update-goldens --tags golden test/golden
```

## The pull request itself

`.github/pull_request_template.md` asks for four things:

1. **What changed**, and why.
2. **Testing:** the commands that were run, and their result.
3. **Risk:** what could break, and for whom.
4. **How to revert:** the steps, including for data or rules changes.

Before I open the PR, `/review-diff` runs `code-reviewer` and `bug-hunter` on the change, and `/audit-change` adds `security` when sign-in, rules, callables or secrets are touched ([while-coding.md](while-coding.md#command-routines)). Every finding is checked against the code before it is fixed or rejected.

## Merging

| Into | From | Merge method | Why |
|---|---|---|---|
| `dev` | A feature or fix branch | Squash or merge commit | One clean commit per change |
| `staging` | `dev` only | Merge commit | The branches keep one shared history; a squash would make the next promotion conflict |
| `main` | `staging` only | Merge commit | Same |

What happens after the merge: [after-merge.md](after-merge.md).
