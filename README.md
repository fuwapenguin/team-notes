# Team Notes

[![PR Checks](https://github.com/fuwapenguin/team-notes/actions/workflows/pr_checks.yml/badge.svg?branch=main)](https://github.com/fuwapenguin/team-notes/actions/workflows/pr_checks.yml) [![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

**This is an example project that shows how I (StefanCG) build and ship apps.** It's a small but complete product: a Flutter app and a Firebase backend for shared team notes. But the product isn't the point. The point is the way of working around it: how a change moves from my editor to production, and which automatic checks run at each step to catch security problems and bugs before users do.

Everything runs on the Firebase Emulator Suite with the demo project `demo-team-notes`, so you can clone it and run it without a Google Cloud account. Use it as a template, or just read how the pieces fit together.

<p>
  <img src="docs/images/sign-in.png" width="200" alt="Sign-in screen">
  <img src="docs/images/teams.png" width="200" alt="List of teams with role and member count">
  <img src="docs/images/notes.png" width="200" alt="Notes of a team">
  <img src="docs/images/editor.png" width="200" alt="Editing a note">
</p>

## Where to look first

If you have ten minutes, these show the engineering best:

| What | Where |
|---|---|
| Membership changes that are safe to retry, checked for ownership before any lookup, and race-free against account deletion | [`member_functions.ts`](apps/backend/functions/src/firestore/team/member_functions.ts) |
| Deny-by-default security rules with field whitelists, size limits and server timestamps | [`firestore.rules`](apps/backend/firestore.rules) |
| Tests that check every deny as well as every allow, and side effects as well as return values | [rules tests](apps/backend/functions/src/__tests__/rules), [function tests](apps/backend/functions/src/__tests__/online/firestore/team/member_functions.online.test.ts) |
| GDPR export and erasure, with shared notes kept but anonymised | [`account_export.ts`](apps/backend/functions/src/auth/account_export.ts), [`account_erasure.ts`](apps/backend/functions/src/auth/account_erasure.ts), [ADR 0006](docs/architecture/adr/0006-anonymise-shared-notes-on-erasure.md) |
| CI that fails closed: pinned actions, a checksum-verified secret scanner, stale generated code fails the build | [`pr_checks.yml`](.github/workflows/pr_checks.yml) |
| Every risk mapped to the gates that catch it | [Gates by risk](docs/workflow/gates.md) |

## The flow at a glance

Every change passes through layers of checks, from the moment code is written until after it is live. Each layer catches something the one before can miss.

```mermaid
flowchart LR
    A["Write code<br/>(Claude Code hooks)"] --> B["git push<br/>(pre-push hook)"]
    B --> C["Pull request into dev<br/>(CI checks + review)"]
    C --> D["dev"]
    D -- "PR, merge commit" --> E["staging<br/>(testers)"]
    E -- "PR, merge commit" --> F["main<br/>(production)"]
    F --> G["After deploy<br/>(smoke test)"]
    H["Every night<br/>(full suite on dev)"] -.-> D
```

| Stage | What triggers it | What runs | Catches |
|---|---|---|---|
| 1. While coding | Every edit and every turn of the AI assistant | Formatting, analyzer or lint, secret and production guards, missing tests, missing translations | Mistakes at the moment they are made |
| 2. Before a push | `git push` of a branch | Secret scan, analyzer, app tests and backend unit tests | Secrets and broken builds, before they reach GitHub |
| 3. Pull request | A PR into `dev`, `staging` or `main` | CI: secret scan, app checks, backend checks with emulator tests; review routine. Into `staging` or `main` also: branch order, golden tests by label | Regressions, a wrong promotion order, issues a reviewer spots |
| 4. Promotion | Merging `dev` → `staging` → `main` | The same CI on the promoted code; a deploy per environment and a person's approval for production (examples here) | Anything that only shows once changes are combined |
| 5. After deploy | A deploy, or a schedule | Smoke test of the live web app; a check that every backend function landed | A deploy that "succeeded" but does not work |
| 6. Continuously | Nightly schedule, Dependabot | The full suite on `dev`; dependency update PRs | Drift in tools and dependencies between changes |

Stages 1 to 4 run for real in this repository. The deploys and stage 5 are example workflows: they need real Firebase projects, so they are switched off ([what is real and what is an example](docs/development/deployment.md#what-is-real-in-this-repo-and-what-is-an-example)).

The full explanation, stage by stage, is in [docs/workflow/overview.md](docs/workflow/overview.md).

## Docs map

**How I work** (start here):

| Doc | What it explains |
|---|---|
| [Overview](docs/workflow/overview.md) | The whole lifecycle of a change, and why each layer exists |
| [While coding](docs/workflow/while-coding.md) | The Claude Code setup: hooks on every edit, review agents, command routines, the definition of done |
| [Push and pull requests](docs/workflow/push-and-pull-requests.md) | The pre-push hook, the CI checks on every PR, the branch-order check, golden tests, the review routine |
| [After the merge](docs/workflow/after-merge.md) | What each merge deploys, the smoke test, the post-deploy check, the nightly run, Dependabot |
| [Gates by risk](docs/workflow/gates.md) | One table: each kind of risk and every gate that catches it |

**Reference:**

| Doc | What it explains |
|---|---|
| [Git workflow](docs/development/git-workflow.md) | Branches, rulesets, branch names, commit messages, merge conflicts, tags, hotfixes |
| [Deployment](docs/development/deployment.md) | Environments, release workflows, signing, secrets, the production gate, rollback, release checklists |
| [Testing](docs/development/testing.md) | Every test suite, what it proves, and the known gaps |
| [Security controls](docs/development/security-controls.md) | The security controls in the app and backend, and where to find the proof |
| [Flavors](docs/development/flavors.md) | The `dev`, `staging` and `prod` builds and how to run each |
| [A real Firebase project](docs/development/real-firebase-project.md) | Moving from the emulators to Firebase projects you own |
| [Troubleshooting](docs/development/troubleshooting.md) | Android emulators and devices, and known local problems |
| [Architecture](docs/architecture/adr/README.md) | Decision records (ADRs), the [data model](docs/architecture/data/data-model.md), the [threat model](docs/architecture/threat-models/team-notes.md) |
| [Compliance](docs/compliance/compliance_register.md) | GDPR register and DPIA template |

## What's in the repo

| Path | What |
|---|---|
| `apps/app/` | The Flutter app (Riverpod, GoRouter, Freezed, flutter_hooks), English and Dutch, with its tests |
| `apps/backend/` | Firestore rules and Cloud Functions; see [apps/backend/README.md](apps/backend/README.md) |
| `apps/*/.claude/` | The Claude Code setup each app is built with |
| `docs/` | How I work, architecture, compliance and development notes |
| `.github/workflows/` | CI on every pull request, the branch-order check, and example release, smoke, golden and nightly workflows |
| `.githooks/` | The pre-push hook and the secret scan |

The product itself: sign up, create a team, add members as editor or viewer, write notes together, rename a team you own or delete it once you are its only member, and export or delete your own data (GDPR).

## Quick start

You need Flutter 3.50.2, and for the backend Node 24, Java 21 and the Firebase CLI 15.38.1 (`npm i -g firebase-tools@15.38.1`).

1. Start the emulators (Auth 9099, Firestore 8080, Functions 5001, UI 4000):

   ```bash
   cd apps/backend/functions
   npm ci
   npm run serve
   ```

2. In a second terminal, run the app:

   ```bash
   cd apps/app
   flutter pub get
   flutter run -d chrome
   ```

3. Create an account. New accounts must verify their email before they can use the app or be added to a team. The Auth emulator sends no real email: it prints the verification link in the emulator terminal, and lists pending links at http://127.0.0.1:9099/emulator/v1/projects/demo-team-notes/oobCodes. Open the link, then tap "I've verified my email". To try roles, create and verify a second account and add it to a team by email.

4. Enable the git hooks once per clone (install [gitleaks](https://github.com/gitleaks/gitleaks) first):

   ```bash
   git config core.hooksPath .githooks
   ```

Android emulators, physical devices and known local problems are in [Troubleshooting](docs/development/troubleshooting.md).

## Checks

The same checks run in CI. App, from `apps/app`:

```bash
flutter pub get
flutter gen-l10n
dart run build_runner build --delete-conflicting-outputs
dart analyze --fatal-infos
dart format --output=none --set-exit-if-changed lib test
flutter test --coverage --exclude-tags golden
```

Run `dart analyze` without a path: a scoped run skips the riverpod_lint plugin. Generated files (`*.g.dart`, `*.freezed.dart`, `apps/app/lib/localization/app_localizations*.dart`) are committed; regenerate them with the full `build_runner build`, never with `--build-filter`. The golden tests run separately: `flutter test --tags golden test/golden` ([why](docs/workflow/push-and-pull-requests.md#golden-tests)).

Backend, from `apps/backend/functions`:

```bash
npm ci
npm run lint && npm run format:check && npm run build && npm run typecheck
npm test
npm run test:rules:emul
npm run test:online:emul
```

Test counts on 2026-12-10:

| Suite | Tests |
|---|---|
| App (unit and widget) | 353 |
| App golden | 2 |
| Backend unit | 73 |
| Firestore rules (emulator) | 76 |
| Functions online (emulators) | 31 |

What the suites do not cover is listed in [Testing](docs/development/testing.md).

## Working with Claude Code

`apps/app/.claude/` and `apps/backend/.claude/` hold the [Claude Code](https://docs.claude.com/en/docs/claude-code/overview) setup this project is built with. Start a session inside `apps/app` or `apps/backend` so the matching setup loads; each app's `CLAUDE.md` holds its architecture and standards, the root `CLAUDE.md` what applies to both. What the setup does is in [While coding](docs/workflow/while-coding.md). It comes from a private shared library; `apps/*/.claude/library.lock.json` records the project values it was installed with.

## License

MIT, see [LICENSE](LICENSE).
