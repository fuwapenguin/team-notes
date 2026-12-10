---
description: Upgrade dependencies with the dependency-upgrade and supply-chain skills — list outdated packages, read changelogs, upgrade on a branch, analyze and test, then a supply-chain check (advisories, signatures, licences, new packages). Use for routine upgrades or one named package.
argument-hint: "[package names | all] [--major]"
disable-model-invocation: true
---

Upgrade `$ARGUMENTS` (default: all direct dependencies, within the current constraints; `--major` allows major versions). Read the `dependency-upgrade` and `supply-chain` skills first. The main session does the upgrade. This workflow never invokes another command.

## 1. What is outdated

Run in each package root (app, backend, every workspace package):
- Backend: `npm outdated` in `functions/` (`--long` shows the dependency type).

Make one table: package, current, newest allowed by the constraint, latest, major jump yes/no, dev-only yes/no. Ask the user which set to upgrade if `$ARGUMENTS` did not decide it.

## 2. Read the changelogs

For each package in the set, open its changelog or release notes (pub.dev changelog tab, the npm package's repository releases) for every version between current and target. Note breaking changes, deprecations, new minimum SDK or runtime versions, new permissions, and new network calls or data collection. Label each FACT [URL]. A package with no readable changelog for a major jump: say so and ask before upgrading it.

## 3. Upgrade on a branch

- Ask the user before creating the branch (`deps/<date>` or `deps/<package>`), unless they already work on one.
- Backend: `npm install <package>@<version>` per package (`-D` for dev dependencies; check `package.json` afterwards that nothing moved section); keep the lockfile committed with the manifest.
- Apply the code changes the changelogs require (main session). One package or one related group per commit makes a bad upgrade easy to revert.

## 4. Verify

- `cd functions && npm run typecheck` and `cd functions && npm test` must be clean.
- Backend: `(cd functions/ && npm run lint)`; run the emulator suite when Firebase or Functions SDKs moved.
- A red test after an upgrade: read the changelog entry first; fix the code, not the test, unless the test asserted the old behaviour on purpose.

## 5. Supply-chain check

Follow the `supply-chain` skill. At least:
- New packages in the lockfile that were not there before (transitive included): list them; for each new one, check publisher, repository, licence and recent ownership changes.
- Backend: `npm audit` (advisories) and `npm audit signatures` (registry signatures and provenance attestations).
- Licences compatible with the project's licence policy.
- If `.github/workflows/` changed: actions pinned to full commit SHAs.
- A package that adds a new third party receiving user data (SDK, analytics, AI provider) → tell the user to run `/privacy-review` and update the sub-processor register; do not do it here.

## 6. Report

- Upgraded (from → to), held back and why, breaking changes handled.
- Analyze and test result; platforms built.
- Supply-chain findings: advisories, new packages, licence issues, unpinned actions.
- Ask before commit (stage files by name), push and opening a pull request.
