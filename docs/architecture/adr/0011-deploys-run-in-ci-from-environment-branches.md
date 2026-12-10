# 0011: Deploys and releases run in CI from the environment branches
> Status: accepted · Date: 2026-12-10 · Decider: Stefan
> Area: platform

**In short:** In a real deployment, the server and the apps are updated by the build system when tested code is merged into the dev, staging or main branch, not by hand from someone's computer.

**Links:** docs `docs/development/deployment.md`, `docs/development/git-workflow.md` · code `.github/workflows/pr_checks.yml`, `.github/workflows/example-deploy-backend.yml`, `.github/workflows/example-release-android.yml`, `.github/workflows/example-release-ios.yml`, `.github/workflows/example-release-web.yml`, `.github/workflows/example-branch-flow.yml`

## Context
- Today nothing is deployed (ADR 0005). `pr_checks.yml` runs the secret scan, the app checks and the backend checks, including the emulator suites, on every PR into `main`.
- The example workflows show the deploy side. They run by hand only and stop unless the repository variable `TN_ENABLE_RELEASE_WORKFLOWS` is `true`.
- The three environments and their branches are in ADR 0010.

## Options
### A: CI deploys on merge into the environment branch (recommended)
`dev` deploys to development, `staging` to staging, `main` to production, after the checks pass. Credentials stay in GitHub environments, Google Cloud access goes through Workload Identity Federation, and every deploy has a log and a commit.
### B: Manual deploys from a developer machine
No CI setup. A deploy can skip the tests, the credentials live on laptops, and nobody can see afterwards what was deployed from which commit.
### C: CI builds, a person deploys by hand
Keeps a human step for every environment. Slower for dev and staging, where speed matters more than a gate.

## Recommendation
A, with the production gate from ADR 0010 (merge from `staging` plus a required reviewer on the `production` environment). Store releases stay manual (Play draft, App Store submission), so A covers the upload, not the release to users. Choose C for production only if the reviewer gate is not enough, or if it is not available: on GitHub Free, Pro and Team, required reviewers work only in public repositories, and environment secrets in private repositories need Pro, Team or Enterprise (`docs/development/deployment.md`, the explicit yes for production).

## Consequences
- Easier: a deploy cannot overtake its tests; the branch shows what each environment runs.
- Harder: deploys depend on GitHub Actions being available, and secrets need care per environment.
- CI runs the Firebase CLI non-interactively, so a deploy that needs a confirmation (for example deleting a function that left the source) fails instead of asking. `--force` answers yes to all of them, deletions included; decide per project whether CI may do that.
- Follow-up when adopted: switch the example workflows from `workflow_dispatch` to `push` on their branch. Done on 2026-12-10: `dev` and `staging` exist, `pr_checks.yml` runs for all three branches, and `branch-flow` is a required check.

## Sources
`.github/workflows/pr_checks.yml` · `.github/workflows/example-*.yml` · `docs/development/deployment.md` · ADR 0005, ADR 0010 · https://docs.github.com/en/actions/reference/workflows-and-actions/deployments-and-environments
