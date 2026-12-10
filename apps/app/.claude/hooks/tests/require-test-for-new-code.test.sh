#!/usr/bin/env bash
# Exercises require-test-for-new-code.sh with real Stop-hook JSON in a scratch git repo.
# Run: bash .claude/hooks/tests/require-test-for-new-code.test.sh   (exit 1 if any case fails)
set -u

HOOK_SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/require-test-for-new-code.sh"
WORK=$(mktemp -d "${HOOK_TEST_TMP:-${TMPDIR:-/tmp}}/require-test.XXXXXX")
trap 'rm -rf "$WORK"' EXIT
P="$WORK/p"
FAILED=0
G() { git -C "$P" -c user.name=t -c user.email=t@example.com -c commit.gpgsign=false "$@" >/dev/null 2>&1; }

reset() {
  rm -rf "$P"; mkdir -p "$P/.claude/hooks" "$P/lib/features" "$P/test"
  cp "$HOOK_SRC" "$P/.claude/hooks/"
  printf 'name: demo\n' > "$P/pubspec.yaml"
  printf 'class Old {}\n' > "$P/lib/features/legacy_service.dart"
  printf '.claude/\n' > "$P/.gitignore"
  G init -q; G add .gitignore pubspec.yaml lib; G commit -q -m init
}

check() { # expected-exit label json [quiet|loud|-] [cwd]
  local cwd="${5:-$P}" rc ok=1
  (cd "$cwd" && printf '%s' "$3" | "$BASH" "$P/.claude/hooks/require-test-for-new-code.sh" >"$WORK/out" 2>"$WORK/err")
  rc=$?
  [ "$rc" = "$1" ] || ok=0
  [ "${4:--}" = quiet ] && [ -s "$WORK/err" ] && ok=0
  [ "${4:--}" = loud ] && [ ! -s "$WORK/err" ] && ok=0
  if [ $ok = 1 ]; then echo "  ok   ($rc) $2"; else echo "  FAIL (got $rc, want $1 ${4:-}) $2"; sed 's/^/       | /' "$WORK/err" | head -6; FAILED=1; fi
}

STOP='{"session_id":"abc","hook_event_name":"Stop","stop_hook_active":false}'
REENTRY='{"session_id":"abc","hook_event_name":"Stop","stop_hook_active":true}'

echo "require-test-for-new-code:"
reset
check 0 "nothing new: silent (legacy untested file ignored)" "$STOP" quiet

printf 'class Pay {}\n' > "$P/lib/features/payment_service.dart"
check 2 "new untracked service without test blocks" "$STOP" loud
grep -q 'lib/features/payment_service.dart' "$WORK/err" && echo "  ok   names the file" || { echo "  FAIL file not named"; FAILED=1; }
check 0 "stop_hook_active=true never re-runs" "$REENTRY" quiet
check 2 "CWD in another project still checks this repo" "$STOP" loud "$WORK"
REQUIRE_TEST_BLOCK_MODE=false check 0 "warn mode reports but does not block" "$STOP" loud

G add lib/features/payment_service.dart
check 2 "staged new file still counts" "$STOP" loud

printf "import 'package:demo/features/payment_service.dart';\n" > "$P/test/payment_service_test.dart"
check 0 "a test referencing the file satisfies it" "$STOP" quiet

rm "$P/test/payment_service_test.dart"; mkdir -p "$P/integration_test"
printf "import 'package:demo/features/payment_service.dart';\n" > "$P/integration_test/checkout_flow_test.dart"
check 0 "an integration test reference also counts" "$STOP" quiet
rm -rf "$P/integration_test"

mkdir -p "$P/.claude"; : > "$P/.claude/.allow-untested-code"
check 0 "single-use override passes once" "$STOP" quiet
[ -f "$P/.claude/.allow-untested-code" ] && { echo "  FAIL sentinel not consumed"; FAILED=1; } || echo "  ok   sentinel consumed"
check 2 "after the override is used up, it blocks again" "$STOP" loud

reset
printf 'class W {}\n' > "$P/lib/features/badge_widget.dart"
printf 'part of x;\n' > "$P/lib/features/payment_service.g.dart"
check 0 "non-matching suffix and generated files are ignored" "$STOP" quiet

reset; rm "$P/pubspec.yaml"; printf 'x\n' > "$P/lib/features/a_service.dart"
check 0 "not a Flutter project: skipped" "$STOP" quiet

rm -rf "$P"; mkdir -p "$P/.claude/hooks" "$P/lib"; cp "$HOOK_SRC" "$P/.claude/hooks/"
printf 'name: demo\n' > "$P/pubspec.yaml"; printf 'x\n' > "$P/lib/a_service.dart"
if git -C "$P" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "  skip not-a-git-repo case (scratch dir sits inside a git work tree)"
else
  check 0 "not a git repo: skipped" "$STOP" quiet
fi

exit $FAILED
