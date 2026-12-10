#!/usr/bin/env bash
# Exercises actions-pin-warn.sh (PostToolUse) on throwaway workflow files.
# Run: bash .claude/hooks/tests/actions-pin-warn.test.sh   (exits non-zero on any failure)

HOOK="${HOOK:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/actions-pin-warn.sh}"
FAILED=0
WORK=$(mktemp -d); trap 'rm -rf "$WORK"' EXIT
export CLAUDE_PROJECT_DIR="$WORK"
mkdir -p "$WORK/.github/workflows" "$WORK/docs"
SHA=0123456789abcdef0123456789abcdef01234567

run() { # $1 label, $2 relative file, $3 want substring or "-"
  local out rc
  out=$(printf '{"session_id":"s","tool_input":{"file_path":"%s"}}' "$WORK/$2" | bash "$HOOK" 2>/dev/null); rc=$?
  if [ "$rc" != 0 ]; then echo "  FAIL $1 (rc $rc)"; FAILED=1; return; fi
  if [ "$3" = "-" ]; then
    [ -z "$out" ] && echo "  ok   $1" || { echo "  FAIL $1 (unexpected: $out)"; FAILED=1; }
    return
  fi
  if printf '%s' "$out" | grep -qF -- "$3"; then echo "  ok   $1"; else echo "  FAIL $1 (want '$3', got: $out)"; FAILED=1; fi
  if command -v node >/dev/null 2>&1 && ! printf '%s' "$out" | node -e 'JSON.parse(require("fs").readFileSync(0,"utf8"))' 2>/dev/null; then
    echo "  FAIL $1 (stdout is not valid JSON)"; FAILED=1
  fi
}

cat > "$WORK/.github/workflows/ci.yml" <<EOF
jobs:
  build:
    steps:
      - uses: actions/checkout@$SHA # v4.2.2
      - uses: ./.github/actions/local
      - uses: docker://alpine:3.20
      - name: x
        uses: "subosito/flutter-action@$SHA"
EOF
run "all pinned" .github/workflows/ci.yml "-"

cat > "$WORK/.github/workflows/release.yaml" <<EOF
jobs:
  r:
    steps:
      - uses: actions/checkout@v4
      - uses: google-github-actions/auth@main
      - uses: actions/setup-node@$SHA
EOF
run "tag and branch flagged" .github/workflows/release.yaml "actions/checkout@v4 google-github-actions/auth@main"

printf -- '- uses: actions/checkout@v4\n' > "$WORK/docs/notes.yml"
run "non-workflow file ignored" docs/notes.yml "-"

[ "$FAILED" = 0 ] && echo "actions-pin-warn: all passed" || echo "actions-pin-warn: FAILURES"
exit "$FAILED"
