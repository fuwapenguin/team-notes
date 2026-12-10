#!/usr/bin/env bash
# Tests for guard-build-filter.sh: feeds real PreToolUse JSON, asserts exit codes.
#   bash guard-build-filter.test.sh          (or HOOK=/path/to/copy bash ...)
# Runs every case through each JSON parser present (jq, node, python, awk).
set -u
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
HOOK="${HOOK:-$HERE/../guard-build-filter.sh}"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
export CLAUDE_PROJECT_DIR="$TMP"; mkdir -p "$TMP/.claude"
PASS=0; FAIL=0

PARSERS="awk"
command -v jq >/dev/null 2>&1 && PARSERS="$PARSERS jq"
command -v node >/dev/null 2>&1 && PARSERS="$PARSERS node"
{ python3 -c '' 2>/dev/null || python -c '' 2>/dev/null; } && PARSERS="$PARSERS python"

jstr() { local s="$1"; s=${s//\\/\\\\}; s=${s//\"/\\\"}; s=${s//$'\n'/\\n}; s=${s//$'\t'/\\t}; printf '"%s"' "$s"; }
payload() { printf '{"session_id":"t","hook_event_name":"PreToolUse","tool_name":"Bash","tool_input":{"command":%s,"description":"regen"}}' "$(jstr "$1")"; }

run() { # $1 expected exit, $2 command
  local p rc
  for p in ${ONLY:-$PARSERS}; do
    payload "$2" | HOOK_JSON_PARSER=$p bash "$HOOK" >/dev/null 2>&1; rc=$?
    if [ "$rc" = "$1" ]; then PASS=$((PASS + 1)); else FAIL=$((FAIL + 1)); echo "  FAIL [$p] got $rc want $1: $2"; fi
  done
}

echo "parsers: $PARSERS"
echo "should BLOCK (2):"
run 2 'dart run build_runner build --build-filter="lib/models/user.dart"'
run 2 'fvm dart run build_runner build --delete-conflicting-outputs --build-filter lib/a.g.dart'
run 2 'cd app && dart run build_runner build --build_filter lib/x.dart'
run 2 'flutter pub run build_runner watch --build-filter "lib/**"'
run 2 'bash -c "dart run build_runner build --build-filter x"'
run 2 'git add a && dart run build_runner build --build-filter=lib/a.dart'

echo "should ALLOW (0):"
run 0 'dart run build_runner build --delete-conflicting-outputs'
run 0 'git commit -m "docs: never use build_runner --build-filter"'
run 0 'git add a.dart && git commit -m "avoid build_runner --build-filter"'
run 0 'echo build_runner --build-filter'
run 0 'cat <<EOF > notes.md
build_runner --build-filter wipes files
EOF'
run 0 'git commit -F - <<EOF
never build_runner --build-filter
EOF'
run 0 'grep -rn "build-filter" docs'
run 0 'ls'
run 0 ''

echo "sentinel:"
touch "$TMP/.claude/.allow-build-filter"
ONLY=awk run 0 'dart run build_runner build --build-filter x'
[ -f "$TMP/.claude/.allow-build-filter" ] && { FAIL=$((FAIL + 1)); echo "  FAIL sentinel not consumed"; } || PASS=$((PASS + 1))
ONLY=awk run 2 'dart run build_runner build --build-filter x'

echo "guard-build-filter: $PASS passed, $FAIL failed"
[ "$FAIL" = 0 ]
