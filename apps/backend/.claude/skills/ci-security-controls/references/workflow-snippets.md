---
metadata:
  verified: "2026-10-10"
  review-every: "30d"
  sources: "https://github.com/gitleaks/gitleaks https://github.com/gitleaks/gitleaks-action https://google.github.io/osv-scanner/github-action/ https://github.com/anchore/sbom-action https://github.com/google-github-actions/auth https://docs.github.com/en/code-security/code-scanning/creating-an-advanced-setup-for-code-scanning/customizing-your-advanced-setup-for-code-scanning https://docs.github.com/en/code-security/dependabot/ecosystems-supported-by-dependabot/supported-ecosystems-and-repositories https://docs.github.com/en/code-security/dependabot/dependabot-version-updates/optimizing-pr-creation-version-updates"
---

# Workflow snippets

Every `<full-sha> # vX.Y.Z` is a placeholder. Resolve it from the action's own repository for the
release you reviewed, for example:

```bash
git ls-remote https://github.com/<owner>/<action> "refs/tags/vX.Y.Z*"
```

If the output has a line ending in `^{}` (an annotated tag), use that line's SHA. Write the tag in
the comment. The major versions noted below were current on the `verified` date; check the
action's releases page for the latest before pinning.

## Top of every workflow

```yaml
permissions:
  contents: read
```

## Secret scan (gitleaks CLI in a container, no licence key needed)

```yaml
name: secret-scan
on:
  pull_request:
  push:
    branches: [ main ]
permissions:
  contents: read
jobs:
  gitleaks:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@<full-sha> # vX.Y.Z
        with:
          fetch-depth: 0
      - name: gitleaks
        run: |
          docker run --rm -v "$GITHUB_WORKSPACE:/repo" \
            ghcr.io/gitleaks/gitleaks:<version-tag> \
            git --redact --no-banner --verbose /repo
```

- Pin the image to a version tag (or a digest) from the gitleaks releases, not `latest`.
- Test it once on a branch with a planted fake secret; if git inside the container refuses the
  mounted repository, run the step with the downloaded release binary instead.
- Alternative: `gitleaks/gitleaks-action@<full-sha> # v3.x.y` with `GITHUB_TOKEN` and, for
  organization-owned repositories, a `GITLEAKS_LICENSE` secret (free key from gitleaks). v3 runs on
  Node 24 and needs runner v2.327.1 or later (matters on self-hosted runners).

## Vulnerable dependencies (OSV-Scanner reusable workflow)

```yaml
name: osv-scanner-pr
on:
  pull_request:
    branches: [ main ]
permissions:
  actions: read
  contents: read
  security-events: write
jobs:
  scan-pr:
    uses: google/osv-scanner-action/.github/workflows/osv-scanner-reusable-pr.yml@<full-sha> # v2.x.y
    with:
      upload-sarif: false   # private repo without GitHub Code Security
      fail-on-vuln: true
      scan-args: |-
        --recursive
        ./
```

- With `upload-sarif: false` the `security-events: write` permission can likely be dropped; keep
  it only when uploading (inference: the docs tie it to the SARIF upload).
- For a scheduled scan of `main`, use `osv-scanner-reusable.yml` with a `schedule:`
  trigger.

## Dependabot (`.github/dependabot.yml`)

```yaml
version: 2
updates:
  - package-ecosystem: "github-actions"
    directory: "/"
    schedule:
      interval: "weekly"
  - package-ecosystem: "npm"
    directory: "/functions/"
    schedule:
      interval: "weekly"
    groups:
      minor-and-patch:
        applies-to: version-updates
        patterns:
          - "*"
        update-types:
          - "minor"
          - "patch"
```

Check `directory` values against the repository layout (no double slash if `functions/` starts
with `/` or ends with `/`).

## SBOM on release

```yaml
name: sbom
on:
  release:
    types: [published]
permissions:
  contents: write
  actions: read
jobs:
  sbom:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@<full-sha> # vX.Y.Z
      - uses: anchore/sbom-action@<full-sha> # v0.x.y
        with:
          path: ./
          format: spdx-json
          upload-artifact: true
          upload-release-assets: true
```

## Actions SHA-pin check

```yaml
name: pin-check
on:
  pull_request:
    paths: [ ".github/**" ]
permissions:
  contents: read
jobs:
  pins:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@<full-sha> # vX.Y.Z
      - name: All actions pinned to full commit SHAs
        run: |
          bad=$(grep -RnE '^[[:space:]]*(-[[:space:]]+)?uses:' .github/workflows .github/actions 2>/dev/null \
            | tr -d "\"'" \
            | grep -vE 'uses:[[:space:]]*(\./|docker://)' \
            | grep -vE '@[0-9a-f]{40}([^0-9a-f]|$)' || true)
          if [ -n "$bad" ]; then
            echo "Actions not pinned to a full commit SHA:"
            echo "$bad"
            exit 1
          fi
          echo "All actions pinned."
```

Tested against: tag pins (flagged), branch pins on reusable workflows (flagged), 39-character
SHAs (flagged), quoted and unquoted 40-character SHAs (pass), local `./` actions and `docker://`
(skipped). It does not verify that the SHA belongs to the named repository; review does.

## CodeQL (public repos, or with GitHub Code Security)

```yaml
name: codeql
on:
  pull_request:
  push:
    branches: [ main ]
permissions:
  contents: read
  security-events: write
jobs:
  analyze:
    runs-on: ubuntu-latest
    strategy:
      matrix:
        language: [ "actions" ]   # add "javascript-typescript" for a TS/JS backend
    steps:
      - uses: actions/checkout@<full-sha> # vX.Y.Z
      - uses: github/codeql-action/init@<full-sha> # v4.x.y
        with:
          languages: ${{ matrix.language }}
      - uses: github/codeql-action/analyze@<full-sha> # v4.x.y
```

CodeQL does not analyse Dart.

## Deploy to Google Cloud with Workload Identity Federation

One-time setup (by the owner, per project; values are examples):

```bash
gcloud iam workload-identity-pools create "github" \
  --project="${PROJECT_ID}" --location="global" \
  --display-name="GitHub Actions Pool"

gcloud iam workload-identity-pools providers create-oidc "<repo-name>" \
  --project="${PROJECT_ID}" --location="global" \
  --workload-identity-pool="github" \
  --display-name="<repo> provider" \
  --attribute-mapping="google.subject=assertion.sub,attribute.actor=assertion.actor,attribute.repository=assertion.repository,attribute.repository_owner=assertion.repository_owner" \
  --attribute-condition="assertion.repository_owner == '${GITHUB_ORG}'" \
  --issuer-uri="https://token.actions.githubusercontent.com"
```

Then grant roles to `principalSet://iam.googleapis.com/<pool-id>/attribute.repository/<owner>/<repo>`
(direct WIF) or let that principal impersonate a deploy service account (service-account mode).
Copy the complete commands from the google-github-actions/auth README for the mode you choose;
the provider command above matches its example on the `verified` date.

Workflow:

```yaml
name: deploy-dev
on:
  push:
    branches: [ dev ]
permissions:
  contents: read
  id-token: write
jobs:
  deploy:
    runs-on: ubuntu-latest
    environment: dev
    steps:
      - uses: actions/checkout@<full-sha> # vX.Y.Z
      - uses: google-github-actions/auth@<full-sha> # v3.x.y
        with:
          workload_identity_provider: ${{ vars.GCP_WIF_PROVIDER }}  # projects/<number>/locations/global/workloadIdentityPools/<pool>/providers/<provider>
          service_account: ${{ vars.GCP_DEPLOY_SA }}                # omit for direct WIF
      # deploy steps here
```

- `checkout` comes before `auth`.
- The provider name and service account email are not secrets; repository or environment
  variables are fine.
- Production uses its own environment with required reviewers and its own provider/service
  account bound to none.
