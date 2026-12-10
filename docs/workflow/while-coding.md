# Stage 1: while coding

I design every change and review every diff. An AI assistant, [Claude Code](https://docs.claude.com/en/docs/claude-code/overview), does much of the typing, so my standards are enforced automatically instead of depending on anyone, me or the assistant, remembering them. Each app has its own setup, which loads when a session starts inside that folder:

| Folder | Loads for |
|---|---|
| `apps/app/.claude/` | Work on the Flutter app |
| `apps/backend/.claude/` | Work on the rules and Cloud Functions |

The setup has five parts: **hooks** that run automatically, **rules** that apply to matching paths, **skills** with the project's conventions, **review agents**, and **command routines** that combine the agents. The project's architecture and standards are in each app's `CLAUDE.md`, and what applies to both in the root `CLAUDE.md`.

The same checks apply whoever wrote a line: guards the assistant cannot switch off by itself (only I can allow a single exception), and checks that run on every edit and every turn.

## Hooks: what runs when

Hooks are wired in `apps/<app>/.claude/settings.json`; the scripts are in `apps/<app>/.claude/hooks/`, each with a header that explains it. "Blocks" means the action is refused, or the assistant must fix the finding before it can finish its turn. "Warns" means it is told, and the decision stays with me.

### Before an action (PreToolUse)

| Hook | Before | Does | Effect |
|---|---|---|---|
| `protect-secrets.sh` | A file edit | Refuses edits to secrets, keys, signing material, Firebase and cloud config, lockfiles, git internals and local Claude files. The assistant cannot grant itself an exception: depending on the permission mode it asks me, or refuses | Blocks |
| `protect-prod.sh` | A shell command | Refuses production deploys, force pushes to or deletes of `main` and `staging`, `reset --hard`, recursive deletes outside safe folders, and publishing packages, unless I allow that one action | Blocks |
| `agent-write-guard.sh` | A file edit by a review agent | Keeps a scoped agent inside the paths it may write (the testing agent only in tests, the documentation agent only in docs) | Blocks |
| `guard-build-filter.sh` (app) | A shell command | Refuses `build_runner --build-filter`, which can delete hundreds of generated files on a cold cache | Blocks |

### After an edit (PostToolUse)

| Hook | Does | Effect |
|---|---|---|
| `auto-format-dart.sh` (app) / `auto-format-ts.sh` (backend) | Formats the edited file (`dart format`; Prettier and `eslint --fix`) and reports what ESLint cannot fix | Formats; backend reports lint findings |
| `block-credential-leak.sh` | Checks whether the written file now contains a value from one of the local credential files | Blocks |
| `block-work-context-comments.sh` | Refuses comments such as "Phase 2" or "fixed in step 3": that context belongs in the commit message, not the code | Blocks |
| `actions-pin-warn.sh` | Warns when a workflow uses a GitHub Action by tag instead of a full commit SHA (a tag can be moved to other code) | Warns |

### When the assistant finishes a turn (Stop)

| Hook | Does | Effect |
|---|---|---|
| `run-analyze.sh` (app) | Runs the Dart analyzer; errors and warnings must be fixed | Blocks |
| `check-arb-parity.sh` (app) | Every translation file must have the same keys as the English one; `flutter gen-l10n` silently falls back otherwise | Blocks |
| `require-test-for-new-code.sh` (app) | A new controller, service, repository or screen that no test references yet | Blocks |
| `run-lint.sh` (backend) | Runs the backend linter | Blocks |

### Session and audit

| Hook | When | Does |
|---|---|---|
| `session-digest.sh` | Session start | Prints a short status: branch, uncommitted files, recent audit entries |
| `setup-health.sh` | Session start | Warns about leftover one-time exceptions and skills that are due for review |
| `agent-lifecycle.sh` | A review agent starts or stops | Appends a line to `.claude/audit.log`: event, timing, agent type and id, session id; never prompts or output |
| `audit-config.sh` | The Claude settings change | Appends a line to the audit log, so changes to the safety net itself leave a trace |

One more script in `hooks/` is not a Claude Code hook: `compliance-register-warn.sh` runs from the git pre-push hook and lists compliance register rows still waiting for review. It never blocks.

A few guards have a deliberate one-time exception: an empty file such as `.claude/.allow-build-filter` lets exactly one action through, and `setup-health.sh` reports any that are left behind.

## Rules and skills

- **Rules** (`apps/<app>/.claude/rules/`) load for matching paths: secrets, git, tests, security rules, Firebase, localization, repositories and UI for the app; backend, git, secrets, security rules and tests for the backend.
- **Skills** (`apps/<app>/.claude/skills/`) hold the project's conventions and checklists, for example Riverpod, error handling, Firestore security patterns, supply chain and the definition of done. The assistant loads one when the task needs it.

## Review agents

Each agent is a fresh reviewer with one job. Most only read; a few also write, but only inside their own folders (tests, docs, plans, compliance, operations and data docs), enforced by `agent-write-guard.sh`.

| Agent | When I use it |
|---|---|
| `code-reviewer` | After a non-trivial change and before a pull request: conventions, layering, naming, translations |
| `bug-hunter` | After a refactor or a new async flow, and before a promotion: races, missing awaits, null traps, leaks |
| `security` | After any change to sign-in, security rules, backend callables, secrets or CI |
| `finding-verifier` | On each serious finding from the reviewers: tries to disprove it before it is reported |
| `data-architect` | When data is added, moved or shared: fields, indexes, retention, migrations |
| `compliance` and `compliance-drafter` | When personal data, consent or a new third party is involved |
| `test-coverage-auditor` and `testing` | Find untested code, then write the tests |
| `regression-hunter` | Before a release: what changed since the last tag, and what it may have broken |
| `launch-gate` | Before a promotion or a production deploy: a GO or NO-GO against the checklist |
| `feature-planner`, `solution-architect` | A written, phased plan, or a decision record (ADR) with options |
| `documentation`, `reliability-engineer`, `app-performance-auditor` (app) | Docs, operations, performance |

## Command routines

The commands in `apps/<app>/.claude/commands/` run several agents in a fixed order, so a review never depends on remembering who to ask.

| Command | When | What it runs |
|---|---|---|
| `/review-diff` | Before a pull request, or when a phase is done | `code-reviewer` and `bug-hunter` in parallel (plus `data-architect` when data paths change), then `finding-verifier` on serious findings |
| `/audit-change` | After a change to sign-in, rules, callables, secrets or infrastructure | The same, plus `security` |
| `/pre-release` | Before a promotion to staging or production | Analyzer and tests as a hard gate, then `security`, `compliance`, `bug-hunter` and `test-coverage-auditor` in parallel, then `launch-gate` |
| `/new-feature` | Building a feature end to end | Plan, build phase by phase, tests, review |
| `/test-feature` | Making a feature properly tested | Find gaps, write tests, prove they fail without the code, run the suite |
| `/spec` | Starting a feature | A structured spec with the project's constraints |
| `/upgrade-deps` | Updating dependencies | Changelogs, upgrade on a branch, checks, a supply-chain check |

## Definition of done

The `definition-of-done` skill is one checklist used in three places: the feature planner copies it into a plan, `/new-feature` checks it before reporting done, and `launch-gate` checks it before a release. Each item is **met**, **not applicable (with a reason)** or **open**; "probably fine" is open, and evidence is a command result or a file path, not a statement.

1. Tests, including the access-control cases (another user, another team, signed out)
2. Static checks
3. Localisation (English and Dutch)
4. Accessibility
5. Privacy and security
6. Documentation
7. Release notes
8. Telemetry
9. Rollback

## My own routine

Besides the automation, a few habits:

- Own the design: I decide the architecture, the data model and the security rules, and write them down as decision records before the code.

- Plan multi-step work in writing first, with a checklist I tick off as I go.
- Run a review routine after every phase and before saying "done", and check every reviewer finding against the code before acting on it.
- Verify against the source: read the file, run the command. A plan, an old note or a green check is a claim until it is checked.
- Stage files by name, never everything at once.
- Review as a solo developer: the rulesets need no human approval, because there is no second person. Instead every PR gets the review routine and my own read of the diff before I merge. In a team, set required approvals to 1.

Next stage: [push-and-pull-requests.md](push-and-pull-requests.md).
