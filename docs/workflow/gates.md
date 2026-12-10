# Gates by risk

Most risks are covered by more than one gate, on purpose: a gate can be skipped, misconfigured or simply miss something, and the next one still stands. Where a row has a single gate, that is a known weak spot. Read across a row to see every layer between a mistake and the users.

Columns: **Coding** = Claude Code hooks and review agents ([while-coding.md](while-coding.md)); **Push** = the pre-push hook; **PR** = CI and review on the pull request ([push-and-pull-requests.md](push-and-pull-requests.md)); **Release** = promotion, deploy and the checks after it ([after-merge.md](after-merge.md)).

| Risk | Coding | Push | PR | Release |
|---|---|---|---|---|
| A secret in the code or history | `protect-secrets.sh` refuses edits to secret files; `block-credential-leak.sh` | gitleaks on the pushed commits | `secret-scan`: gitleaks over the full history | Secrets live only in GitHub environments, per environment ([deployment.md](../development/deployment.md#secrets-and-where-they-live)) |
| Code that does not compile or analyze | `run-analyze.sh` / `run-lint.sh` at the end of each turn | Analyzer and tests on every branch push | `app` and `backend` jobs | The same CI on every promotion |
| A regression in behaviour | `require-test-for-new-code.sh`; `testing` agent; `/test-feature` | App tests and backend unit tests | All test suites, emulator tests included | Nightly full run; smoke test after deploy |
| Security rules that allow too much | `security` agent; `/audit-change` | | Rules tests: every allow and every deny | `/pre-release` security sweep |
| A broken sign-in or permission check | `security` agent; `bug-hunter` | | Function tests on the emulators | `launch-gate` before a promotion |
| Personal data leaking or kept too long | `data-architect`, `compliance` agents | Compliance reminder | Rules tests; review | `/pre-release` compliance sweep; [compliance register](../compliance/compliance_register.md) |
| A destructive command or an accidental production deploy | `protect-prod.sh` | | Rulesets: no force push, no deletion of `dev`, `staging`, `main` | `branch-flow`; production waits for a reviewer |
| Untested code from the wrong branch reaching production | | | `branch-flow`: only `dev` → `staging` → `main` | Merge commits keep one history |
| A supply-chain attack through an action or package | `actions-pin-warn.sh`; `/upgrade-deps` | | SHA-pinned actions; lockfiles with `npm ci` | Dependabot PRs reviewed one by one |
| An unintended visual change | | | Golden tests (label `run-golden`) | Testers on staging |
| Missing translations | `check-arb-parity.sh` | | `gen-l10n` must leave no changes | |
| Deleted or stale generated code | `guard-build-filter.sh` stops a build that deletes generated files | | `build_runner` must leave no changes | |
| A deploy that succeeded but does not work | | | | Smoke test; post-deploy function check |
| Tool or dependency drift between changes | | | | Nightly run; Dependabot |
| Changes to the safety net itself | `audit-config.sh` logs every settings change | | Workflow changes are reviewed like code | |

## What no gate here covers

- **Real devices and real users.** Testers on staging do that, and the store's own review.
- **Load and cost.** Nothing here tests behaviour under heavy traffic; the [production checklist](../development/production-checklist.md) lists monitoring and alerting for a real deployment.
- **A reviewer who approves without looking.** The gates make a careless approval less likely to matter, not impossible.

The known gaps in the tests themselves are in [testing.md](../development/testing.md#known-gap).
