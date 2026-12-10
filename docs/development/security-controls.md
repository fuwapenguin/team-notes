# Security controls in this template

What is built in, and where to find the proof. Which gate in the development flow catches which risk is in [gates.md](../workflow/gates.md). This is a description of the template, not a certification or an audit result.

| Control | Where | Proof |
|---|---|---|
| Default-deny access control | `apps/backend/firestore.rules` | `apps/backend/functions/src/__tests__/rules` |
| Retry-safe membership changes (idempotency keys) | `apps/backend/functions/src/helpers/idempotency.ts` | online tests |
| Least privilege roles (owner / editor / viewer) | rules + `addMember`/`removeMember` | rules + online tests |
| Server-side input validation | zod schemas in `apps/backend/functions/src/schemas` | unit tests |
| Field whitelists and size limits on every client write | rules (`hasOnly`, length checks) | rules tests |
| Server timestamps, no client clocks | rules require `request.time` | rules tests |
| Verified email for client writes | rules (`email_verified`, except creating the own profile) + `addMember` | rules + online tests |
| Tamper-proof audit trail without content | triggers in `apps/backend/functions/src/firestore` | online tests |
| Data minimisation in logs | app logger, audit writer | code review, tests |
| Secrets never in the repo | `.gitignore`, gitleaks in CI | CI `secret-scan` job, `.githooks/pre-push` |
| Dependency updates | Dependabot (pub, npm, actions) | `.github/dependabot.yml` |
| Pinned toolchain | Flutter 3.50.2, firebase-tools 15.38.1, Node major 24 in CI | `.github/workflows/pr_checks.yml`, `apps/backend/ci/firebase-cli/package.json` |
| Protected branches: PR with required checks, no force push or deletion, promotion only `dev` → `staging` → `main` | GitHub rulesets, `.github/workflows/branch-flow.yml` | [git-workflow.md](git-workflow.md#protection-rulesets) |
| Third-party actions pinned to a commit SHA | `.github/workflows/*.yml` | `actions-pin-warn.sh` hook, review |
| EU processing region | functions in `europe-west4` (ADR 0001) | `apps/backend/functions/src` |

## Add for a real deployment
- Firebase App Check (Play Integrity / App Attest) enforced on Firestore and Functions
- Firestore database in an EU location; backups with a retention policy
- Monitoring and alerting (with personal data scrubbed before it leaves the device)
- A mobile security self-check against OWASP MASVS for the specific app, with its scope written down
