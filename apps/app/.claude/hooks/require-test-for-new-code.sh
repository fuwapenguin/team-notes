#!/usr/bin/env bash
# Stop hook: flags NEW Flutter production files (controller, service, repository,
# screen) under lib/ that no test references yet. Only files added since HEAD
# count, so the legacy backlog never nags. Blocks (exit 2) unless BLOCK_MODE=false.
# Deliberate exception: `touch .claude/.allow-untested-code` (single use).
set -u

BLOCK_MODE="${REQUIRE_TEST_BLOCK_MODE:-true}"
TESTED_SUFFIXES="_controller.dart _service.dart _repository.dart _screen.dart"

INPUT=$(cat)

json_get() {
  if command -v node >/dev/null 2>&1; then
    node -e '
let v;
try { v = JSON.parse(require("fs").readFileSync(0, "utf8")); } catch (e) { process.exit(0); }
for (const k of process.argv[1].split(".")) v = v == null ? undefined : v[k];
if (v != null) process.stdout.write(String(v));
' "$1" <<< "$INPUT"
  elif command -v jq >/dev/null 2>&1; then
    jq -r ".$1 // empty" <<< "$INPUT" 2>/dev/null
  else
    printf '%s' "$INPUT" | tr -d '\r\n' \
      | sed -n -E 's/.*"'"${1##*.}"'"[[:space:]]*:[[:space:]]*("(([^"\\]|\\.)*)"|(true|false)).*/\2\4/p' \
      | sed -e 's/\\\\/\\/g'
  fi
}

[ "$(json_get stop_hook_active)" = "true" ] && exit 0

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT" || exit 0
[ -f pubspec.yaml ] || exit 0
command -v git >/dev/null 2>&1 || exit 0
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0

if [ -f .claude/.allow-untested-code ]; then
  rm -f .claude/.allow-untested-code
  exit 0
fi

ADDED=$( { git diff --name-only --diff-filter=A -- 'lib/**'
           git diff --name-only --cached --diff-filter=A -- 'lib/**'
           git ls-files --others --exclude-standard -- 'lib/**'; } 2>/dev/null | sort -u )
[ -z "$ADDED" ] && exit 0

TEST_DIRS=""
for d in test integration_test; do [ -d "$d" ] && TEST_DIRS="$TEST_DIRS $d"; done

MISSING=""
while IFS= read -r f; do
  [ -z "$f" ] && continue
  case "$f" in *.g.dart|*.freezed.dart|*.mocks.dart|*.gr.dart) continue ;; esac
  wanted=false
  for s in $TESTED_SUFFIXES; do
    case "$f" in *"$s") wanted=true ;; esac
  done
  [ "$wanted" = true ] || continue
  base=$(basename "$f")
  # Any test that references the file counts (mirror test or a wider test).
  if [ -z "$TEST_DIRS" ] || ! grep -rqF --include='*_test.dart' "$base" $TEST_DIRS 2>/dev/null; then
    MISSING="$MISSING  $f"$'\n'
  fi
done <<< "$ADDED"

[ -z "$MISSING" ] && exit 0

cat >&2 <<EOF
require-test-for-new-code: new production file(s) with no test referencing them:

$MISSING
Add a test (unit or widget test; a journey/integration test also counts) before
finishing, or ask the user to run \`touch .claude/.allow-untested-code\` to skip
this once deliberately.
EOF

[ "$BLOCK_MODE" = "true" ] && exit 2
exit 0
