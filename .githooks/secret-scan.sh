#!/bin/bash
# Scans the commits a push adds for secrets with gitleaks, on every branch.
# Arguments: one "<local ref> <local sha> <remote ref> <remote sha>" per pushed ref.
# Config: .gitleaks.toml and .gitleaksignore at the repo root.

set -e

ZERO_SHA="0000000000000000000000000000000000000000"
REPO_ROOT="$(git rev-parse --show-toplevel)"

refuse() {
  echo "pre-push: $1 Push refused." >&2
  echo "  Emergency only: git push --no-verify (justify in the PR)." >&2
  exit 1
}

if command -v gitleaks >/dev/null 2>&1; then
  GITLEAKS="gitleaks"
elif command -v gitleaks.exe >/dev/null 2>&1; then
  GITLEAKS="gitleaks.exe"
else
  echo "  Install gitleaks: Windows 'winget install Gitleaks.Gitleaks', macOS 'brew install gitleaks'," >&2
  echo "  Linux: a release binary from https://github.com/gitleaks/gitleaks/releases" >&2
  refuse "gitleaks is not installed, so the secret scan cannot run."
fi

# --diff-merges=remerge (git 2.36+) is what makes a merge commit's own additions visible;
# without it `git log -p` shows merges with no diff and gitleaks passes them unread.
GIT_VERSION="$(git --version | sed -E 's/^git version ([0-9]+)\.([0-9]+).*/\1 \2/')"
read -r GIT_MAJOR GIT_MINOR <<< "$GIT_VERSION"
if [ "$GIT_MAJOR" -lt 2 ] || { [ "$GIT_MAJOR" -eq 2 ] && [ "$GIT_MINOR" -lt 36 ]; }; then
  refuse "git $GIT_MAJOR.$GIT_MINOR is older than 2.36, which the merge-commit scan needs."
fi

CONFIG_ARGS=()
if [ -f "$REPO_ROOT/.gitleaks.toml" ]; then
  CONFIG_ARGS=(--config "$REPO_ROOT/.gitleaks.toml")
fi

for line in "$@"; do
  read -r LOCAL_REF LOCAL_SHA REMOTE_REF REMOTE_SHA <<< "$line"

  if [ "$LOCAL_SHA" = "$ZERO_SHA" ]; then
    continue
  fi

  # Peel annotated tags; a ref that is not a commit cannot be scanned, so it is not pushed.
  if ! LOCAL_COMMIT="$(git rev-parse --verify --quiet "$LOCAL_SHA^{commit}")"; then
    refuse "$LOCAL_REF does not point at a commit, so it cannot be scanned for secrets."
  fi

  REMOTE_COMMIT=""
  if [ "$REMOTE_SHA" != "$ZERO_SHA" ]; then
    REMOTE_COMMIT="$(git rev-parse --verify --quiet "$REMOTE_SHA^{commit}" || true)"
  fi

  if [ -n "$REMOTE_COMMIT" ]; then
    RANGE="$REMOTE_COMMIT..$LOCAL_COMMIT"
  elif git rev-parse --verify --quiet origin/main >/dev/null; then
    RANGE="origin/main..$LOCAL_COMMIT"
  else
    RANGE="$LOCAL_COMMIT --not --remotes"
  fi

  # gitleaks exits 0 when its own `git log` fails, so the range is proven readable first.
  # shellcheck disable=SC2086
  if ! git rev-list $RANGE >/dev/null 2>&1; then
    refuse "the range $RANGE for $LOCAL_REF cannot be read, so it cannot be scanned."
  fi

  echo "pre-push: secret scan of $LOCAL_REF ($RANGE)"
  # Exit 2 = a finding (printed with file, line and fingerprint; the secret stays redacted).
  # gitleaks stops reading and still exits 0 when its `git log` writes anything unexpected
  # to stderr (GIT_TRACE, a failed range), so an ERR/FTL log line also means a failed scan.
  SCAN_STATUS=0
  SCAN_LOG="$(env -u GITLEAKS_CONFIG -u GITLEAKS_CONFIG_TOML -u GIT_TRACE -u GIT_TRACE2 -u GIT_TRACE2_EVENT \
    -u GIT_TRACE2_PERF -u GIT_TRACE_PACKET -u GIT_TRACE_PERFORMANCE -u GIT_TRACE_SETUP -u GIT_CURL_VERBOSE \
    "$GITLEAKS" git "$REPO_ROOT" ${CONFIG_ARGS[@]+"${CONFIG_ARGS[@]}"} --gitleaks-ignore-path "$REPO_ROOT" \
    --log-opts="--full-history --diff-merges=remerge --diff-filter=uxdb $RANGE" \
    --exit-code 2 --verbose --redact --no-banner --no-color --log-level warn 2>&1)" || SCAN_STATUS=$?
  if [ -n "$SCAN_LOG" ]; then
    printf '%s\n' "$SCAN_LOG" >&2
  fi

  if [ "$SCAN_STATUS" -eq 2 ]; then
    echo "" >&2
    echo "  Remove it from the commits (and rotate it if it is real)." >&2
    echo "  A reviewed false positive: add '#gitleaks:allow' on that line, or its Fingerprint above to .gitleaksignore." >&2
    refuse "gitleaks found a possible secret in $LOCAL_REF."
  fi
  if [ "$SCAN_STATUS" -ne 0 ] || printf '%s\n' "$SCAN_LOG" | grep -qE '^[^ ]+ (ERR|FTL) |stderr is not empty'; then
    refuse "the secret scan of $LOCAL_REF did not complete (gitleaks exit $SCAN_STATUS; see its log above)."
  fi
done

echo "secret-scan: no secrets found in the pushed commits"
