---
name: ci-security-controls
description: Free security controls for GitHub Actions in a small team - gitleaks secret scan, OSV-Scanner and Dependabot alerts for vulnerable dependencies, an SBOM step, an actions SHA-pin check, least-privilege GITHUB_TOKEN, CodeQL where it is available, and OIDC / Workload Identity Federation for Google Cloud deploys instead of JSON keys. Use when adding or reviewing CI security, a deploy job's credentials, or a workflow's permissions.
metadata:
  verified: "2026-10-10"
  review-every: "30d"
  sources: "https://docs.github.com/en/actions/reference/security/secure-use https://docs.github.com/en/get-started/learning-about-github/about-github-advanced-security https://docs.github.com/en/code-security/code-scanning/introduction-to-code-scanning/about-code-scanning https://docs.github.com/en/code-security/code-scanning/creating-an-advanced-setup-for-code-scanning/customizing-your-advanced-setup-for-code-scanning https://codeql.github.com/docs/codeql-overview/supported-languages-and-frameworks/ https://docs.github.com/en/code-security/supply-chain-security/understanding-your-software-supply-chain/dependency-graph-supported-package-ecosystems https://docs.github.com/en/code-security/dependabot/ecosystems-supported-by-dependabot/supported-ecosystems-and-repositories https://github.com/gitleaks/gitleaks https://github.com/gitleaks/gitleaks-action https://google.github.io/osv-scanner/github-action/ https://google.github.io/osv-scanner/usage/ https://github.com/anchore/sbom-action https://github.com/google-github-actions/auth https://docs.github.com/en/code-security/dependabot/dependabot-security-updates/about-dependabot-security-updates https://docs.github.com/en/code-security/dependabot/dependabot-version-updates/about-dependabot-version-updates https://docs.github.com/en/code-security/supply-chain-security/understanding-your-software-supply-chain/exporting-a-software-bill-of-materials-for-your-repository https://docs.github.com/en/rest/dependency-graph/sboms https://firebase.google.com/docs/cli"
---

# CI security controls

What a small team can switch on for free in GitHub Actions, and how. Workflow YAML is in
`references/workflow-snippets.md`.

## SHA pins in the snippets

Every `uses:` in the snippets is written as `owner/action@<full-sha> # vX.Y.Z`. These are
placeholders. **Resolve each one yourself** from the action's own repository for the release you
reviewed (see `supply-chain` section 4); never copy a SHA from this file, a blog or an AI answer,
and never invent one. A workflow with an unresolved `<full-sha>` must not be committed.

## What is free, by repository type

| Control | Public repo | Private repo (GitHub Team plan) |
|---|---|---|
| Dependency graph, Dependabot alerts | Free | Included in all plans |
| Dependabot version / security update PRs | Available | Available: GitHub Docs list both for "All repositories on GitHub". Security updates need the dependency graph and Dependabot alerts enabled on the repo (the graph is opt-in on private repos) |
| SBOM export from the dependency graph (SPDX) | Available | Available ("Anyone on GitHub"): UI (Insights > Dependency graph > Export SBOM) or REST with `Contents: read`; reflects the dependency graph, so enable it first |
| Secret scanning + push protection (GitHub) | Free | Needs **GitHub Secret Protection** (paid, Team or Enterprise) |
| Code scanning / CodeQL | Free | Needs a **GitHub Code Security** licence |
| Uploading SARIF from other tools to code scanning | Free | Code scanning on private repos needs Code Security; assume the same for third-party SARIF (**OPEN**, not stated) |
| gitleaks CLI, OSV-Scanner CLI, Syft | Free (open source) | Free (open source) |
| OIDC to Google Cloud | Free | Free |

So for a private repository without paid add-ons: **gitleaks** replaces secret scanning,
**OSV-Scanner** (failing the job, no SARIF upload) plus **Dependabot alerts** cover vulnerable
dependencies, and CodeQL is skipped unless the licence is bought.

## The controls

### 1. Least-privilege `GITHUB_TOKEN`
- Set the repository or organization default to read-only for contents.
- Every workflow starts with `permissions: contents: read` at the top and grants more per job only
  where needed (`id-token: write` for OIDC, `security-events: write` for SARIF upload,
  `contents: write` only for release jobs).
- Untrusted input (PR titles, branch names, issue bodies) never goes straight into a `run:`
  script: pass it through an environment variable.

### 2. Secret scan: gitleaks
- The gitleaks CLI is MIT-licensed. `gitleaks git` scans history, `gitleaks dir` scans files.
  Exit code 1 when leaks are found. `--redact` keeps secrets out of logs. Allow-listing:
  `.gitleaks.toml` config, a `.gitleaksignore` file, a `gitleaks:allow` comment on a line, or a
  baseline report (`--baseline-path`).
- The `gitleaks/gitleaks-action` needs a `GITLEAKS_LICENSE` secret for repositories owned by an
  **organization** (a free key from gitleaks); personal-account repositories do not. Running the
  CLI (container image `ghcr.io/gitleaks/gitleaks`) avoids the key.
- Gitleaks states it is feature complete; future releases are security patches only. Recheck at
  the next review whether that changes the choice.
- A leak found: rotate the secret first (it is compromised from the moment it was pushed), then
  clean up. Removing it from history does not un-leak it.

### 3. Vulnerable dependencies: OSV-Scanner + Dependabot alerts
- OSV-Scanner reads `pubspec.lock` and `package-lock.json` (and other lockfiles).
  CLI: `osv-scanner scan -r ./` (recursive source scan) or `osv-scanner scan -L <lockfile>`.
- Google publishes reusable workflows (`osv-scanner-reusable.yml` for push/schedule,
  `osv-scanner-reusable-pr.yml` for PRs) with inputs `scan-args`, `upload-sarif` (default true),
  `fail-on-vuln` (default true). On a private repo without Code Security set
  `upload-sarif: false` and rely on the failed job.
- Turn on Dependabot alerts (all plans). For pub, the dependency graph reads `pubspec.lock` (no
  static transitive analysis, so commit the lockfile); for npm, `package-lock.json` with
  transitive dependencies.
- Dependabot alerts are not raised for actions pinned to a SHA; keep Dependabot version updates
  for `github-actions` on so pins get update PRs.

### 4. SBOM per release
- In the release workflow, `anchore/sbom-action` (Syft) writes an SBOM (`format`: `spdx-json`
  default, or `cyclonedx-json`), uploads it as a workflow artifact and, on a release, as a release
  asset. Needs `contents: write` (and `actions: read` on private repos).
- Keep it with the release; see `supply-chain` section 3 for the alternatives.

### 5. Actions SHA-pin check
- A small job fails when a `uses:` line is not pinned to a 40-character commit SHA (local
  `./` actions and `docker://` excepted). Script in the snippets.
- Also turn on GitHub's repository or organization policy that requires SHA-pinned actions.

### 6. CodeQL (only where available)
- Free on public repositories. Private repositories need a GitHub Code Security licence.
- CodeQL does **not** support Dart. Useful languages here: `javascript-typescript` (backend) and
  `actions` (workflow files).

### 7. Google Cloud deploys: OIDC / Workload Identity Federation
- `google-github-actions/auth` with `workload_identity_provider` instead of a JSON key. Service
  account keys are long-lived credentials that must be treated like passwords; WIF gives
  short-lived tokens per run.
- Workflow permissions: `id-token: write`, `contents: read`. Put `actions/checkout` **before** the
  auth step (the credentials file is written into the workspace).
- **Always** set an attribute condition on the provider (e.g. restrict
  `assertion.repository_owner` / `assertion.repository`), and bind IAM to
  `principalSet://iam.googleapis.com/<pool>/attribute.repository/<owner>/<repo>`.
- Direct WIF (no service account) is the action's preferred mode, but not all Google Cloud
  resources accept it; OAuth access tokens or ID tokens need the service-account mode. The auth
  README warns that the Firebase **Admin SDK** does not support WIF. Token lifetimes, per mode
  (auth README):
  - the GitHub OIDC token that every WIF mode starts from expires in 5 minutes, and credentials
    derived from it follow it;
  - direct WIF: the resulting token lasts at most 10 minutes;
  - WIF through a service account (impersonation): a generated access token lasts 1 hour by
    default (`access_token_lifetime`); generated ID tokens at most 10 minutes.
- The Firebase CLI docs recommend Application Default Credentials in CI (`FIREBASE_TOKEN` is
  legacy), and the auth action exports `GOOGLE_APPLICATION_CREDENTIALS` when
  `create_credentials_file` is true (default). Neither page says that `firebase deploy` accepts the
  WIF credentials file, so this stays **OPEN** (blog reports only, LEAD). Use service-account mode,
  prove a full deploy on a dev project (demo-team-notes) longer than 5 minutes, then remove the key.
- Separate service accounts per environment, least-privilege roles (see `gcp-iam` where installed),
  and a GitHub environment with required reviewers in front of production (none).

## Rollout order (small team)

1. `permissions:` blocks and the SHA-pin check (no cost, no noise).
2. gitleaks on PRs and pushes; rotate anything it finds.
3. Dependabot alerts + version updates (pub/npm/github-actions); OSV-Scanner on PRs.
4. WIF for deploys; delete the JSON key secret and the key itself when proven.
5. SBOM in the release workflow.
6. CodeQL if the repository is public or the licence is bought.

## Review checklist

- [ ] Every workflow has a top-level `permissions:` block; no job has more than it needs.
- [ ] All `uses:` pinned to full SHAs with a `# vX.Y.Z` comment; pin check job present.
- [ ] Secret scan runs on PRs and pushes; findings were rotated, not just suppressed.
- [ ] Dependency scan fails the build on known vulnerabilities (or a documented exception).
- [ ] No service-account JSON key in secrets where WIF works; attribute condition set.
- [ ] Release workflow produces an SBOM.
- [ ] Self-hosted runners follow `self-hosted-runner-hardening`.

Report each item with file:line evidence and list what needs organization settings access to
verify.
