---
name: dependency-upgrade
description: How to upgrade dependencies without surprises - find what is outdated, read changelogs and breaking changes, upgrade in small groups, run analyze and tests, review the lockfile diff, and check runtime support (Flutter SDK, Node.js runtime of Cloud Functions). Use for routine upgrades, one named package, a major-version jump or a runtime deprecation notice. The /upgrade-deps workflow follows it; supply-chain checks live in supply-chain.
metadata:
  verified: "2026-10-10"
  review-every: "30d"
  sources: "https://dart.dev/tools/pub/cmd/pub-outdated https://dart.dev/tools/pub/cmd/pub-upgrade https://docs.flutter.dev/release/upgrade https://docs.npmjs.com/cli/v11/commands/npm-outdated https://docs.npmjs.com/cli/v11/commands/npm-audit https://docs.cloud.google.com/functions/docs/runtime-support https://firebase.google.com/docs/functions/manage-functions https://docs.github.com/en/code-security/dependabot/dependabot-version-updates/configuration-options-for-the-dependabot.yml-file"
---

# Dependency upgrade

An upgrade is a code change with someone else's diff in it. Treat it like one: know what changes,
change little at a time, prove it still works, and be able to revert one step.

Flags below were checked against the official docs on the `verified` date. Before relying on a
flag, run the command with `--help` in the project's SDK; the SDK in use wins over this file.

## 1. Find what is outdated

Run in every package root (app, backend, each workspace package).

**Node / npm** (in `functions/`): `npm outdated`
- **Wanted** = newest that satisfies the range in `package.json`; **Latest** = the version tagged
  `latest` in the registry (not always the highest).
- `--long` adds the dependency type; `--all` includes outdated meta-dependencies; `--json` for a
  machine-readable table.
- `npm audit` lists known advisories. `--audit-level=<info|low|moderate|high|critical>` only sets
  the severity that makes the exit code non-zero; it does not filter the report.

Make one table: package, current, newest allowed, latest, major jump yes/no, dev-only yes/no,
advisory yes/no. Advisories go first.

## 2. Read the changelogs before upgrading

For each package, read the changelog or release notes for **every** version between current and
target, not only the latest:
- breaking changes, removed or renamed APIs, deprecations you already use;
- new minimum SDK, platform or runtime version (Dart/Flutter SDK, iOS deployment target, Android
  `minSdk`/`compileSdk`, Node.js engine);
- new permissions, new network calls, new data collection or a new third party (that is a
  privacy follow-up, see supply-chain);
- licence change; maintainer or repository change.

Label each finding FACT [URL]. No readable changelog for a major jump: say so and ask before
upgrading that package.

## 3. Upgrade in small groups

One package, or one group that must move together (e.g. a framework and its plugins, an SDK and
its admin library), per commit. A bad upgrade then reverts in one step.

Order: security fixes → patch/minor within constraints → majors one at a time → tooling and dev
dependencies.

- Per package: `npm install <package>@<version>` (`-D` for dev dependencies). Check afterwards that
  nothing moved between `dependencies` and `devDependencies`.
- `npm audit fix` stays within your ranges. `npm audit fix --force` may install versions outside
  your ranges, **including semver-major changes**; never run it unattended. Upgrade the named
  package instead and read its changelog.
- `firebase-functions` and `firebase-admin` move together; read both changelogs. Run the emulator
  suite after either moved.

## 4. Verify

- `cd functions && npm run typecheck` and `cd functions && npm test` clean, before and after each group.
- `(cd functions/ && npm run lint)` and the emulator tests. Build (`npm run build` or the project's build script)
  so type errors from new typings surface.
- A test that turns red after an upgrade: read the changelog entry first. Fix the code, not the
  test, unless the test asserted the old behaviour on purpose.

## 5. Review the lockfile

The lockfile is the real change. Commit it with the manifest, always (application packages commit
their lockfile).
- Diff it: which packages are new (transitive included), which were removed, which jumped a major.
- Every **new** package gets the vetting in the `supply-chain` skill.
- A lockfile that changed without a manifest change: find out why before committing.
- Resolved URLs point at the expected registry (no unexpected tarball or git URLs).

## 6. Runtime support

- Cloud Functions runtimes have deprecation and decommission dates, per Node.js version, on the
  Cloud Run functions runtime support page. During deprecation you can generally still deploy;
  after **decommission** you can no longer create or update functions on that runtime and existing
  ones may be disabled. Read the current dates there; never copy them into project docs.
- The Firebase docs list the Node.js versions the Firebase CLI accepts. The runtime is set by
  `engines.node` in `package.json`, or by `runtime` in `firebase.json`, which wins over
  `package.json`. Check both files agree after a change.
- Changing the Node.js version is its own change: bump it, deploy to a dev project
  (demo-team-notes) first, run the smoke checks, then promote.

## 7. Automated update PRs (optional)

Dependabot version updates can open the PRs. `package-ecosystem` values in
`.github/dependabot.yml`:
- `npm` for the backend (set `directory` to `functions/`).
- `github-actions` for workflow actions (`directory: "/"`).

Useful options: `groups` (one PR for related packages, by `patterns`, `dependency-type`, `update-types`) and
`cooldown` (`default-days`, `semver-major-days`, ...: wait before proposing a fresh release, which
gives the community time to catch a compromised version). Each Dependabot PR still goes through
steps 2 to 5.

## Report

- Upgraded (from → to), held back and why, breaking changes handled (with the changelog URL).
- Analyze, test and build results; platforms built.
- New packages in the lockfile; runtime or SDK minimums that changed.
- What was not checked.
