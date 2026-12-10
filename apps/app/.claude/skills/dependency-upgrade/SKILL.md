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

**Flutter / Dart**: `flutter pub outdated`
- Columns: **Current** (the lockfile), **Upgradable** (newest the `pubspec.yaml` constraints allow;
  what `pub upgrade` resolves to), **Resolvable** (newest that works with all other dependencies if
  constraints were unbounded), **Latest** (newest published).
- `--transitive` adds indirect packages (excluded by default); `--no-dev-dependencies` hides dev
  dependencies; `--json` for a machine-readable table.
- A package that is Resolvable but not Upgradable needs a constraint change in `pubspec.yaml`.
- To see what holds back an indirect package: `dart pub deps` and search for its name.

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

- Within constraints: `flutter pub upgrade <package> [<package>...]`. Without package names it
  regenerates the whole lockfile with the newest allowed versions; avoid that in a mixed group.
- Indirect packages of a named package stay locked unless you pass `--unlock-transitive`.
- Across majors: preview with `flutter pub upgrade --major-versions --dry-run`. Without
  `--dry-run`, `--major-versions` **rewrites constraints in `pubspec.yaml`** (in a pub workspace,
  every workspace `pubspec.yaml`). Commit `pubspec.yaml` first so the change is easy to undo, and
  read the diff: it may move packages you did not mean to move.
- `--tighten` raises lower bounds in `pubspec.yaml` to the resolved versions; use it only when you
  want that.
- The Flutter SDK itself is upgraded with `flutter upgrade` on the current channel; that is a
  separate change from package upgrades. Do not mix them in one commit.
- After a codegen package moved (freezed, json_serializable, riverpod_generator, build_runner):
  rerun the project's codegen command (usually `dart run build_runner build`) and commit the generated diff in the
  same commit.

## 4. Verify

- `dart analyze` and `flutter test` clean, before and after each group.
- Build the app for at least one platform per changed native plugin (Android and iOS when a plugin
  has native code) and say which you built. Pod or Gradle changes show up only in a build.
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

- A package that needs a newer Dart or Flutter SDK than the project uses: either upgrade the SDK
  as its own change, or hold the package and say why.
- New minimum iOS or Android versions from a plugin change who can install the app. Raise it with
  the owner before shipping.

## 7. Automated update PRs (optional)

Dependabot version updates can open the PRs. `package-ecosystem` values in
`.github/dependabot.yml`:
- `pub` for Dart and Flutter packages.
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
