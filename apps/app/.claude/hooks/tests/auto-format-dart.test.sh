#!/usr/bin/env bash
# Exercises auto-format-dart.sh with real PostToolUse JSON and stubbed dart/fvm.
# Run: bash .claude/hooks/tests/auto-format-dart.test.sh   (exit 1 if any case fails)
set -u

HOOK_SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/auto-format-dart.sh"
WORK=$(mktemp -d "${HOOK_TEST_TMP:-${TMPDIR:-/tmp}}/auto-format-dart.XXXXXX")
trap 'rm -rf "$WORK"' EXIT
NODE_DIR=$(dirname "$(command -v node 2>/dev/null || echo /nonexistent/node)")
SHIMS="$WORK/shims"
P="$WORK/p"
FAILED=0

reset() {
  rm -rf "$P" "$SHIMS"; mkdir -p "$P/.claude/hooks" "$P/lib/src" "$P/third_party/pkg" "$SHIMS"
  cp "$HOOK_SRC" "$P/.claude/hooks/"
  printf 'name: demo\n' > "$P/pubspec.yaml"
  for f in lib/main.dart lib/src/model.g.dart lib/src/model.freezed.dart third_party/pkg/x.dart lib/notes.txt; do
    printf 'void main(){}\n' > "$P/$f"
  done
  : > "$WORK/calls"
  shim dart 0
}

shim() { # name exit-code
  cat > "$SHIMS/$1" <<EOF
#!/bin/sh
echo "$1 \$*" >> "$WORK/calls"
[ $2 -ne 0 ] && echo "boom" >&2
exit $2
EOF
  chmod +x "$SHIMS/$1"
}

fvm_shim() {
  printf '#!/bin/sh\necho "fvm $*" >> "%s"\nexec "$@"\n' "$WORK/calls" > "$SHIMS/fvm"
  chmod +x "$SHIMS/fvm"
}

payload() { # file path as the tool reported it
  node -e 'console.log(JSON.stringify({session_id:"abc",hook_event_name:"PostToolUse",tool_name:"Edit",tool_input:{file_path:process.argv[1],old_string:"a",new_string:"b"},tool_response:{success:true}}))' "$1" 2>/dev/null \
    || printf '{"hook_event_name":"PostToolUse","tool_name":"Edit","tool_input":{"file_path":"%s"}}' "$1"
}

check() { # expected-exit label json formatted(yes|no) [quiet|loud|-] [path]
  local path="${6:-$SHIMS:/usr/bin:/bin:$NODE_DIR}" rc ok=1
  : > "$WORK/calls"
  (cd "$P" && printf '%s' "$3" | PATH="$path" "$BASH" .claude/hooks/auto-format-dart.sh >"$WORK/out" 2>"$WORK/err")
  rc=$?
  [ "$rc" = "$1" ] || ok=0
  if [ "$4" = yes ]; then grep -q ' format ' "$WORK/calls" || ok=0; else [ -s "$WORK/calls" ] && ok=0; fi
  [ "${5:--}" = quiet ] && [ -s "$WORK/err" ] && ok=0
  [ "${5:--}" = loud ] && [ ! -s "$WORK/err" ] && ok=0
  if [ $ok = 1 ]; then echo "  ok   ($rc) $2"; else echo "  FAIL (got $rc; calls: $(tr '\n' ';' < "$WORK/calls")) $2"; FAILED=1; fi
}

echo "auto-format-dart:"
reset
check 0 "formats an edited .dart file quietly" "$(payload "$P/lib/main.dart")" yes quiet
grep -qE "^dart format .*/p/lib/main.dart$" "$WORK/calls" && echo "  ok   runs plain dart format on the file" || { echo "  FAIL wrong command: $(cat "$WORK/calls")"; FAILED=1; }
WIN_PATH=$(cygpath -w "$P/lib/main.dart" 2>/dev/null || printf '%s' "$P/lib/main.dart")
check 0 "backslash (Windows) path is normalised" "$(payload "$WIN_PATH")" yes quiet
check 0 "Write tool payload with content" "$(node -e 'console.log(JSON.stringify({tool_name:"Write",tool_input:{file_path:process.argv[1],content:"void main(){}\n"}}))' "$P/lib/main.dart")" yes quiet
check 0 "skips non-Dart files" "$(payload "$P/lib/notes.txt")" no quiet
check 0 "skips *.g.dart" "$(payload "$P/lib/src/model.g.dart")" no quiet
check 0 "skips *.freezed.dart" "$(payload "$P/lib/src/model.freezed.dart")" no quiet
check 0 "skips vendored third_party/" "$(payload "$P/third_party/pkg/x.dart")" no quiet
check 0 "skips a file that does not exist" "$(payload "$P/lib/missing.dart")" no quiet
check 0 "no file_path in payload" '{"tool_name":"Bash","tool_input":{"command":"ls"}}' no quiet
check 0 "malformed JSON" 'garbage{' no quiet
check 0 "no-node sed fallback still formats" "$(payload "$P/lib/main.dart")" yes quiet "$SHIMS:/usr/bin:/bin"
check 0 "no-node fallback with Windows path" "{\"tool_input\":{\"file_path\":\"$(printf '%s' "$WIN_PATH" | sed 's/\\/\\\\/g')\"}}" yes quiet "$SHIMS:/usr/bin:/bin"

shim dart 1
check 0 "formatter failure warns, never blocks" "$(payload "$P/lib/main.dart")" yes loud

reset; rm "$SHIMS/dart"
check 0 "no dart on PATH: skipped" "$(payload "$P/lib/main.dart")" no quiet

reset; fvm_shim; printf '{"flutter":"3.24.0"}\n' > "$P/.fvmrc"
check 0 "pinned project formats through fvm" "$(payload "$P/lib/main.dart")" yes quiet
grep -q '^fvm dart format' "$WORK/calls" && echo "  ok   fvm used when .fvmrc exists" || { echo "  FAIL fvm not used"; FAILED=1; }
rm "$P/.fvmrc"
check 0 "unpinned project" "$(payload "$P/lib/main.dart")" yes quiet
grep -q '^fvm' "$WORK/calls" && { echo "  FAIL fvm used without .fvmrc"; FAILED=1; } || echo "  ok   fvm not used without .fvmrc"

pinned_dart() { # exit-code
  mkdir -p "$P/.fvm/flutter_sdk/bin/cache/dart-sdk/bin"
  printf '#!/bin/sh\necho "pinned-dart $*" >> "%s"\n[ %s -ne 0 ] && echo boom >&2\nexit %s\n' "$WORK/calls" "$1" "$1" > "$P/.fvm/flutter_sdk/bin/cache/dart-sdk/bin/dart"
  chmod +x "$P/.fvm/flutter_sdk/bin/cache/dart-sdk/bin/dart"
}
reset; fvm_shim; printf '{"flutter":"3.24.0"}\n' > "$P/.fvmrc"; pinned_dart 0
check 0 "pinned SDK dart formats directly" "$(payload "$P/lib/main.dart")" yes quiet
grep -qE '^pinned-dart format .*/p/lib/main.dart$' "$WORK/calls" && ! grep -qE '^(fvm|dart) ' "$WORK/calls" \
  && echo "  ok   pinned dart used, not fvm or PATH dart" || { echo "  FAIL wrong binary: $(cat "$WORK/calls")"; FAILED=1; }
reset; pinned_dart 0; printf '{"flutter":"3.24.0"}\n' > "$P/.fvmrc"; mkdir -p "$P/lib/deep/er"; printf 'void main(){}\n' > "$P/lib/deep/er/x.dart"
check 0 "pinned dart found from a nested file" "$(payload "$P/lib/deep/er/x.dart")" yes quiet
grep -q '^pinned-dart format' "$WORK/calls" && echo "  ok   pinned dart resolved from the package root" || { echo "  FAIL nested: $(cat "$WORK/calls")"; FAILED=1; }
reset; pinned_dart 1; printf '{"flutter":"3.24.0"}\n' > "$P/.fvmrc"
check 0 "pinned dart failure warns (real exit code), never blocks" "$(payload "$P/lib/main.dart")" yes loud
reset; pinned_dart 0
check 0 "stale .fvm without a pin file" "$(payload "$P/lib/main.dart")" yes quiet
grep -q '^dart format' "$WORK/calls" && ! grep -q '^pinned-dart' "$WORK/calls" \
  && echo "  ok   a stale .fvm SDK is not used without .fvmrc" || { echo "  FAIL stale .fvm used: $(cat "$WORK/calls")"; FAILED=1; }

exit $FAILED
