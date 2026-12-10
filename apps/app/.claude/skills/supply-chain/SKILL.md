---
name: supply-chain
description: Software supply-chain hygiene - vet a package before adding it (maintainers, downloads, last release, advisories via OSV), licence check, an SBOM per release, GitHub Actions pinned to full commit SHAs, and the privacy follow-up when a new dependency sends user data to a third party. Use before adding any dependency or action, in /upgrade-deps, and when cutting a release. Not for the upgrade steps themselves (use dependency-upgrade).
metadata:
  verified: "2026-10-10"
  review-every: "90d"
  sources: "https://docs.github.com/en/actions/reference/security/secure-use https://docs.github.com/en/code-security/supply-chain-security/understanding-your-software-supply-chain/exporting-a-software-bill-of-materials-for-your-repository https://docs.github.com/en/code-security/supply-chain-security/understanding-your-software-supply-chain/dependency-graph-supported-package-ecosystems https://github.com/anchore/syft https://oss.anchore.com/docs/capabilities/all-packages/ https://github.com/CycloneDX/cdxgen https://google.github.io/osv-scanner/usage/ https://google.github.io/osv-scanner/supported-languages-and-lockfiles/ https://google.github.io/osv-scanner/usage/license-scanning/ https://google.github.io/osv.dev/post-v1-query/ https://ossf.github.io/osv-schema/ https://docs.deps.dev/ https://pub.dev/help/scoring https://docs.npmjs.com/cli/v11/commands/npm-view https://docs.npmjs.com/cli/v11/commands/npm-audit"
---

# Supply chain

Every dependency and every action runs with the project's access. Adding one is a trust decision;
make it on purpose and leave a record.

## 1. Vet a package before adding it

Answer these before the first `pub add` / `npm install` of a new package. Record the answers in
the PR description.

1. **Need**: can the platform, an existing dependency or ~50 lines of own code do it? Fewer
   packages is the strongest control.
2. **Publisher and maintainers**: who publishes it, how many maintainers, any recent ownership or
   repository change.
3. **Activity**: date of the last release, open issues and PRs answered, a public source
   repository that matches the published package.
4. **Use**: downloads (an indicator of popularity, not proof of quality).
5. **Advisories**: known vulnerabilities in the version you will install (OSV query below).
6. **Licence**: compatible with the project's licence policy (section 2).
7. **Footprint**: transitive packages it pulls in, native code, install scripts, permissions,
   network calls, data it collects.
8. **Data**: does it send user data to a third party? Then section 5 applies.

**Dart / Flutter**: the package page on pub.dev shows publisher, versions, licence, likes, pub
points (pub.dev's quality measure) and downloads. Read the repository link and the changelog tab.

**Advisories via OSV** (works for any ecosystem; names are case-sensitive: `Pub`, `npm`,
`GitHub Actions`):
```bash
curl -d '{"package": {"name": "<pkg>", "ecosystem": "<Pub|npm>"}, "version": "<x.y.z>"}' \
  "https://api.osv.dev/v1/query"
```
An empty JSON object means no known advisory for that version.

Red flags, each needs a stated reason to proceed: single maintainer with a recent ownership change,
no source repository, last release years ago, name one letter off a popular package,
install scripts doing network calls, a published package that differs from its repository.

## 2. Licence check

Keep a short allowlist of SPDX identifiers in the repo (for example in `../../docs/`), agreed
with the owner. Copyleft or unknown licences need the owner's yes.

- OSV-Scanner can report licences: `osv-scanner --licenses <dir>` (summary) or
  `osv-scanner --licenses="MIT,Apache-2.0,BSD-3-Clause" <dir>` (violations against an allowlist).
  Licence data comes from the deps.dev API, which indexes npm but **not** pub.
- Dart packages: deps.dev does not cover pub, so read the licence on each new package's pub.dev
  page (and the `LICENSE` file in its repository) at vetting time, and record it in the PR.
- Missing or wrong licence data: decide from the package's own `LICENSE` file and record the
  override with a reason.

## 3. SBOM per release

Make one SBOM per release and keep it with the release (release artefact, or the evidence store
when the certification kit is installed). Options, all free:

- **GitHub dependency graph export**: repository → Insights → Dependency graph → Export SBOM
  (SPDX). Also available through the REST API. It is only as complete as the dependency graph:
  pub is read from `pubspec.lock`/`pubspec.yaml`, npm from `package-lock.json`/`package.json`.
- **Syft** (Apache-2.0): `syft <dir> -o spdx-json=./sbom.spdx.json -o cyclonedx-json=./sbom.cdx.json`.
  Its catalogers read `pubspec.lock` and `package-lock.json`. The Anchore SBOM Action wraps Syft
  for GitHub Actions and attaches the SBOM as a workflow artifact.
- **cdxgen** (Apache-2.0): `cdxgen -o bom.json .` writes CycloneDX JSON. JavaScript projects are
  supported; Dart support was not confirmed from its docs (see merge note).

The CI step is in `ci-security-controls`. Commit lockfiles: an SBOM built without them misses
indirect packages.

## 4. GitHub Actions: pin to full commit SHAs

- GitHub's guide: pinning an action to a **full-length commit SHA** is currently the only way to
  use it as an immutable release. Tags can be moved or deleted if the action's repository is
  compromised.
- Take the SHA from the action's own repository (not a fork), from the tag you reviewed. Write the
  tag as a comment: `uses: owner/action@<full-sha> # vX.Y.Z`. Never copy a SHA from a blog or an
  AI answer; resolve it yourself (e.g. `git ls-remote https://github.com/<owner>/<action> refs/tags/vX.Y.Z`,
  and for an annotated tag use the peeled `^{}` line).
- GitHub offers repository and organization policies that **require** actions to be pinned to a
  SHA; turn it on where the plan allows.
- Dependabot version updates (`package-ecosystem: github-actions`) open PRs when an action has a new
  release. Dependabot **alerts** are only raised for actions referenced by a semantic version, not
  by SHA; SHA-pinned actions therefore need the version-update PRs (or a manual check) to learn
  about fixes.
- Prefer few, well-known actions. Third-party actions get the same vetting as packages (section 1).
- Workflow hardening (token permissions, untrusted input, OIDC) is in `ci-security-controls`.

## 5. New dependency → privacy follow-up

When a new package or service sends user data off the device or out of the backend (analytics,
crash reporting, ads, AI or ML APIs, maps, payments, chat, auth providers, remote config):
- tell the user to run `/privacy-review` for the change (this skill does not do it);
- the `compliance-drafter` agent updates the sub-processor register and drafts privacy-statement
  text; the store privacy labels (App Store privacy details, Play data safety) need an update
  before the next release;
- if the SDK sets cookies, device identifiers or tracking before consent, the `consent-management`
  skill applies (consent before collection).

A dependency that only runs at build time or in tests does not trigger this, unless it uploads
project data (for example source or crash symbols) to a service.

## Report

- Packages or actions added, with the vetting answers and the licence.
- Advisories found (id, severity, fixed version) and what was done.
- SBOM: where it is stored for this release, which tool made it.
- Unpinned actions found. Privacy follow-ups raised.
- What was not checked.
