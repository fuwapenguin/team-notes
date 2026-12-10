# 0010: Three Firebase projects; production only with an explicit yes
> Status: accepted · Date: 2026-12-10 · Decider: Stefan
> Area: platform, security

**In short:** A real deployment gets separate development, staging and production environments, and nothing changes production unless a person says yes to that release.

**Links:** docs `docs/development/deployment.md`, `docs/development/flavors.md`, `docs/development/git-workflow.md` · code `apps/backend/.firebaserc`, `apps/app/lib/main_{dev,staging,prod}.dart`, `.github/workflows/example-*.yml`

## Context
- The template runs only on the emulators with `demo-team-notes` (ADR 0005). This record is about the step to a real deployment; until then ADR 0005 holds.
- The app has three flavors, `dev`, `staging` and `prod`, which can be installed side by side (`docs/development/flavors.md`).
- `apps/backend/.firebaserc` maps the aliases `development`, `staging` and `production` to placeholder `demo-` ids, so nothing can reach a real project yet.
- The `protect-prod` hook in each app's Claude setup blocks a deploy whose `--project` names production, and a deploy without `--project`.

## Options
### A: Three projects, production behind an explicit yes (recommended)
One Firebase project per environment, one flavor and one branch per project. Developers can break dev without blocking testers; testers use staging with its own data and can rehearse migrations; production holds only real users. Costs: three sets of console settings, quotas, secrets and store listings to keep in line.
### B: Two projects (dev and production)
Less setup. Testers then share dev with developers, or test on production.
### C: One project, separated by data
Cheapest. Test data and real data live side by side, and one wrong rule or script reaches real users.

## Recommendation
A. The explicit yes for production has four parts: the pull request `staging` -> `main` (only `staging` may target `main`, `example-branch-flow.yml`), a required reviewer on the `production` GitHub environment, manual store releases (Play draft, App Store submission by hand), and the `protect-prod` hook for agents. Choose B instead if there are no outside testers.

Caveat: on GitHub Free, Pro and Team, required reviewers work only in public repositories, and environment secrets in private repositories need Pro, Team or Enterprise (GitHub's deployments-and-environments docs, quoted in `docs/development/deployment.md`). For a private repository, either use a plan that has them, make the repository public, or replace the reviewer with a production deploy by hand (ADR 0011 option C).

## Consequences
- Easier: test data never mixes with real data; staging is a real rehearsal of each production release.
- Harder: every project needs its own setup (auth settings, indexes, App Check, budgets, backups) and each flavor its own store listing and signing.
- Follow-up when adopted: create the projects, put their ids in `.firebaserc`, run `flutterfire configure` per flavor, create the GitHub environments with reviewers, and add the production id to the `protect-prod` hook.

## Sources
`apps/backend/.firebaserc` · `docs/development/flavors.md` · `docs/development/deployment.md` · ADR 0005 · https://docs.github.com/en/actions/reference/workflows-and-actions/deployments-and-environments
