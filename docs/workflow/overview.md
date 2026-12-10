# How I work: the lifecycle of a change

This is the way I build and ship apps, shown on a real (small) product. The idea behind it is simple: **no single check is trusted on its own.** Every change passes through several layers, and each layer is cheap enough to run often and strict enough to stop the change. A mistake should be caught where it is cheapest to fix: in the editor, not in production.

## The layers

```mermaid
flowchart TB
    subgraph local["On my machine"]
        A["1. While coding<br/>Claude Code hooks on every edit and turn"]
        B["2. Before a push<br/>pre-push hook"]
    end
    subgraph github["On GitHub"]
        C["3. Pull request<br/>CI checks, branch order, review"]
        D["4. Promotion<br/>dev → staging → main"]
        E["5. After deploy<br/>smoke test, function check"]
        F["6. Continuously<br/>nightly suite, Dependabot"]
    end
    A --> B --> C --> D --> E
    F -.-> C
```

### 1. While coding

I build with [Claude Code](https://docs.claude.com/en/docs/claude-code/overview), an AI coding assistant, and each app carries its own setup in `apps/<app>/.claude/`. Hooks run automatically around the assistant's actions:

- **Before** a file edit or shell command: guards that refuse to touch secrets, signing keys or lockfiles, and refuse production deploys, force pushes and other destructive commands.
- **After** every edit: the file is formatted, and checked for leaked credentials, unpinned GitHub Actions and comments that only make sense today ("Phase 2", "fixed in step 3").
- **When the assistant finishes a turn:** the analyzer (app) or linter (backend) runs, translations are checked for missing keys, and new screens, controllers, services or repositories without a test are flagged.

On top of the hooks there are review agents (code review, bug hunting, security, data, compliance) and command routines that combine them, such as `/review-diff` before a pull request and `/pre-release` before a promotion. A change is done when it meets the [definition of done](while-coding.md#definition-of-done), not when the code compiles.

Details: [while-coding.md](while-coding.md).

### 2. Before a push

`.githooks/pre-push` runs on every `git push`:

- **Every branch:** gitleaks scans the commits being pushed for secrets. Without gitleaks installed the push is refused.
- **Every branch push with commits:** also the analyzer, the app tests and the backend unit tests, so a broken feature branch never reaches a pull request.

A secret that never leaves my machine never has to be rotated.

Details: [push-and-pull-requests.md](push-and-pull-requests.md#the-pre-push-hook).

### 3. Pull request

Every change reaches `dev` through a pull request, and the branches are protected by rulesets, so nothing lands without it. On each PR, CI (`pr_checks.yml`) runs three jobs:

- `secret-scan`: gitleaks over the full history;
- `app`: generated code is current, analyzer, formatting, all app tests;
- `backend`: lint, formatting, build, type check, unit tests, and the Firestore rules and function tests on the emulators.

A PR into `staging` or `main` must also pass `branch-flow`, which only accepts `dev` → `staging` and `staging` → `main`. Golden (screenshot) tests run when the PR carries the `run-golden` label. The PR template asks for what changed, how it was tested, the risk and how to revert.

Details: [push-and-pull-requests.md](push-and-pull-requests.md).

### 4. Promotion: dev → staging → main

```mermaid
gitGraph
    commit id: "main"
    branch dev
    branch staging
    checkout dev
    branch note-search
    commit id: "work"
    commit id: "tests"
    checkout dev
    merge note-search id: "PR into dev"
    checkout staging
    merge dev id: "PR dev → staging"
    checkout main
    merge staging id: "PR staging → main"
```

| Branch | Role | Environment |
|---|---|---|
| `dev` | Finished work comes together | `development` |
| `staging` | Release candidate for testers | `staging` |
| `main` | What users run | `production` |

Production only receives what has been on staging, and staging only what has been on dev. Promotions use merge commits, so the three branches share one history. Each merge runs CI again on the combined code and, in a real deployment, deploys that environment. Production also waits for a person to approve the run.

Details: [git-workflow.md](../development/git-workflow.md) and [after-merge.md](after-merge.md).

### 5. After deploy

A deploy that "succeeded" can still be broken. Two checks look at the live result:

- a **smoke test** opens the deployed web app and checks that it boots to the sign-in screen;
- a **post-deploy check** compares the functions in the code with the functions actually deployed.

They alert; they do not roll back by themselves. Rollback is a deliberate, documented step ([deployment.md](../development/deployment.md#rollback)).

Details: [after-merge.md](after-merge.md#after-a-deploy).

### 6. Continuously

Some breakage comes from outside a change: a new tool version, an expired API, a dependency update.

- A **nightly run** executes the full CI suite on `dev`, including the emulator tests.
- **Dependabot** opens update PRs for Dart packages, npm packages and GitHub Actions every week (the pinned Firebase CLI and Playwright every month). They go through the same PR checks as my own changes.

Details: [after-merge.md](after-merge.md#continuously).

## What is real here, and what is an example

This repository is public and has no real Firebase projects, so some stages can only be shown, not run:

| Runs for real | Example, switched off |
|---|---|
| Claude Code hooks, agents and commands | Deploys of the backend, Android, iOS and web |
| The pre-push hook | The smoke test after a deploy |
| CI on every PR, branch-order check, golden tests by label | The post-deploy function check |
| Branches `dev`, `staging`, `main` with rulesets | The nightly schedule (it runs when started by hand) |
| Dependabot | Approval of production deploys |

Each example workflow says in its header how to switch it on. [Deployment](../development/deployment.md#what-is-real-in-this-repo-and-what-is-an-example) has the full list.

## Where to go next

- Which gate catches which risk: [gates.md](gates.md)
- Branches, rulesets and conventions: [git-workflow.md](../development/git-workflow.md)
- Environments, secrets and release checklists: [deployment.md](../development/deployment.md)
