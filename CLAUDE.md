# Team Notes - Monorepo

Team notes with roles, an audit log and GDPR export/delete. It runs fully on the Firebase emulators (project `demo-team-notes`).

| Folder | What | Guide |
|---|---|---|
| `apps/app/` | Flutter app | [`apps/app/CLAUDE.md`](apps/app/CLAUDE.md) |
| `apps/backend/` | Firestore rules, indexes and Cloud Functions | [`apps/backend/CLAUDE.md`](apps/backend/CLAUDE.md) |
| `docs/` | Shared: data contract, ADRs, threat model, compliance, testing | — |
| `docs/development/` | Flavors, git workflow, deployment, production checklist | [`flavors.md`](docs/development/flavors.md), [`git-workflow.md`](docs/development/git-workflow.md), [`deployment.md`](docs/development/deployment.md) |
| `.github/`, `.githooks/` | One CI workflow, switched-off example workflows (releases, branch order), one pre-push hook for both apps | — |

Start a Claude session inside `apps/app` or `apps/backend`: each has its own `.claude/` (agents, skills, hooks, rules). This file applies to both.

## Engineering Discipline (applies to every session and every agent)

### 1. Never assume — verify
- Before claiming something exists, works or handles a case, verify it in the current code: read the file, grep the symbol, run the analyzer or the tests.
- Memory and earlier conversation are claims, not facts. If they disagree with the code, the code wins.
- Library behaviour: check the installed version (`apps/app/pubspec.lock`, `apps/backend/functions/package-lock.json`, the changelog).
- If you cannot verify, say so.

### 2. Fact-check before reporting
- Every finding, bug or claim is backed by a `file:line` you checked, or a quoted command output.
- "X is missing" means you searched the whole codebase for X.
- Findings you could not verify are marked "unverified".

### 3. One contract, changed in one go
The data contract is [`docs/architecture/data/data-model.md`](docs/architecture/data/data-model.md). A contract change updates the doc, the rules, the functions and the app in the same change, plus a row in `data-classification.md` for a new field.

### 4. Decisions get a record
A decision that binds later work gets a record in `docs/architecture/adr/`, written by `solution-architect`. The owner accepts records; an agent never does. [`docs/architecture/adr/README.md`](docs/architecture/adr/README.md) is the index.

### 5. Compliance flow — prepare and flag, never block
A change that touches personal data, retention, deletion, security rules or logging: the `compliance-drafter` agent drafts what is needed under `docs/compliance/` and adds a row to [`docs/compliance/compliance_register.md`](docs/compliance/compliance_register.md). Development continues; nothing gates a build, merge or deploy on a compliance item.

## Git pre-push hook
`.githooks/pre-push` scans pushed commits for secrets with `gitleaks` on every branch, then runs the app and backend checks before a push to `main`. Enable once per clone:

```bash
git config core.hooksPath .githooks
```

## Production readiness
This is a template, not a deployed product. [`docs/development/production-checklist.md`](docs/development/production-checklist.md) lists what a real deployment adds (real Firebase project, App Check, CI deploys, backups, monitoring, privacy notice).
