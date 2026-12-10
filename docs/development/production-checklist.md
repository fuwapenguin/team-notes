# Production checklist

This template runs on the Firebase emulators only. A real deployment adds the steps below. Technical items are engineering work; legal items follow the compliance flow in `CLAUDE.md` (prepare and flag). How the pieces fit: [flavors.md](flavors.md), [git-workflow.md](git-workflow.md), [deployment.md](deployment.md); the decisions behind them are ADR 0010 and 0011.

## Platform
- [ ] Create three Firebase projects (development, staging, production) and put their ids in `apps/backend/.firebaserc` under the aliases `development`, `staging` and `production`, replacing the `demo-` placeholders. Keep `default` on `demo-team-notes` for the emulators.
- [ ] Point each flavor at its project: `flutterfire configure` once per flavor (`dev`, `staging`, `prod`), then in `apps/app/lib/flavor_config.dart` import each generated file with a prefix (`as dev_options`, `as staging_options`, `as prod_options`), use its `DefaultFirebaseOptions.currentPlatform` instead of the emulator-only options and set `useEmulators: false` ([flavors.md](flavors.md#point-a-flavor-at-a-real-firebase-project)).
- [ ] Add the iOS schemes and per-flavor bundle ids ([flavors.md](flavors.md#add-the-ios-schemes)).
- [ ] Set the Firestore location (`eur3`) and keep functions in `europe-west4` (ADR 0001).
- [ ] Create the `dev` and `staging` branches, the rulesets and the required checks, including `branch-flow` ([git-workflow.md](git-workflow.md#setting-up-the-flow-in-your-own-copy)).
- [ ] Create the GitHub environments `development`, `staging` and `production`, each limited to its own branch, with required reviewers on `production`, before switching on any release workflow ([deployment.md](deployment.md#the-explicit-yes-for-production)). On GitHub Free, Pro or Team, required reviewers work only in public repositories, and environment secrets in private repositories need Pro, Team or Enterprise: for a private repository pick a plan that has both, make the repository public, or deploy production by hand (ADR 0011 option C).
- [ ] Deploy rules, indexes and functions from CI on merge, with Workload Identity Federation instead of service-account keys (`ci-security-controls` skill): adapt `.github/workflows/example-deploy-backend.yml`.
- [ ] Signing and store setup: Android upload keystore and a release signing config, Play apps per flavor; Apple certificates, profiles and App Store Connect records; all secrets as environment secrets, never in the repo ([deployment.md](deployment.md#signing)).
- [ ] Add a `hosting` block to `apps/backend/firebase.json` for the web app ([deployment.md](deployment.md#hosting)).
- [ ] Production deploys only with an explicit yes from the owner: the `staging` -> `main` PR, a reviewer on the `production` environment (or a manual production deploy where the plan has no required reviewers, see above), and the `protect-prod` hook with the real production id in `PROD_PROJECT_IDS`.

## Security
- [ ] Enable App Check (Play Integrity, App Attest, reCAPTCHA Enterprise for web) and enforce it on callables (`app-check` skill).
- [ ] Password policy in Firebase Auth, and real email delivery (SMTP/templates, action-link domain) for the verification email (`password-and-auth` skill).
- [ ] Rate limiting on callables that look users up by email (`addMember`): any user can create a team, so it is the main email-enumeration control.
- [ ] Replace direct add-by-email with an invite/accept flow, so adding someone no longer confirms that an address has an account.
- [ ] Confirm the TTL policy on `idempotencyKeys.expiresAt` is active after deploy.
- [ ] Budget alerts and `maxInstances` per function (`gcp-cost-guard` skill).

## Operations
- [ ] Error tracking with personal data scrubbed (`sentry` or `firebase-observability` skill), wired into `ErrorReportingService`.
- [ ] Scheduled Firestore backups with a documented retention, added to `docs/architecture/data/retention.md` (`firestore-backup-restore` skill).
- [ ] Incident and breach playbook (`incident-response` skill).

## Legal (prepare and flag)
- [ ] Privacy notice (COMP-006) and terms.
- [ ] DPIA screening confirmed (COMP-005).
- [ ] Processor agreement with Google Cloud and any added sub-processor.
- [ ] Ownership transfer before account deletion (ADR 0006 follow-up).
