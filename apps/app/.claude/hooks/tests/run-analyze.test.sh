#!/usr/bin/env bash
# Exercises run-analyze.sh with real Stop-hook JSON and stubbed flutter/dart/fvm.
# Run: bash .claude/hooks/tests/run-analyze.test.sh   (exit 1 if any case fails)
set -u

HOOK_SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/run-analyze.sh"
WORK=$(mktemp -d "${HOOK_TEST_TMP:-${TMPDIR:-/tmp}}/run-analyze.XXXXXX")
trap 'rm -rf "$WORK"' EXIT
NODE_DIR=$(dirname "$(command -v node 2>/dev/null || echo /nonexistent/node)")
SHIMS="$WORK/shims"
FAILED=0

# Built in two parts so an installer filling placeholders leaves it unfilled.
UNFILLED='{''{ANALYZE_COMMAND}''}'

reset_project() { # $1 = value for ANALYZE_COMMAND ("" sets it to the unfilled placeholder)
  rm -rf "$WORK/p" "$SHIMS" "$WORK/calls"
  mkdir -p "$WORK/p/.claude/hooks" "$SHIMS"
  sed "s|^ANALYZE_COMMAND=.*|ANALYZE_COMMAND=\"${1:-$UNFILLED}\"|" "$HOOK_SRC" > "$WORK/p/.claude/hooks/run-analyze.sh"
  grep -q "^ANALYZE_COMMAND=\"${1:-$UNFILLED}\"\$" "$WORK/p/.claude/hooks/run-analyze.sh" ||
    { echo "  FAIL could not set ANALYZE_COMMAND in $HOOK_SRC"; exit 1; }
  printf 'name: demo\n' > "$WORK/p/pubspec.yaml"
  : > "$WORK/calls"
}

shim() { # name exit-code output [sleep-seconds]
  printf '%s\n' "$3" > "$SHIMS/$1.out"
  cat > "$SHIMS/$1" <<EOF
#!/bin/sh
echo "$1 \$*" >> "$WORK/calls"
${4:+sleep $4}
cat "$SHIMS/$1.out"
exit $2
EOF
  chmod +x "$SHIMS/$1"
}

fvm_shim() {
  cat > "$SHIMS/fvm" <<EOF
#!/bin/sh
echo "fvm \$*" >> "$WORK/calls"
exec "\$@"
EOF
  chmod +x "$SHIMS/fvm"
}

check() { # expected-exit label json [quiet|loud|-] [path]
  local path="${5:-$SHIMS:/usr/bin:/bin:$NODE_DIR}" rc
  (cd "$WORK/p" && printf '%s' "$3" | PATH="$path" "$BASH" .claude/hooks/run-analyze.sh >"$WORK/out" 2>"$WORK/err")
  rc=$?
  local ok=1
  [ "$rc" = "$1" ] || ok=0
  [ "${4:--}" = quiet ] && [ -s "$WORK/err" ] && ok=0
  [ "${4:--}" = loud ] && [ ! -s "$WORK/err" ] && ok=0
  if [ $ok = 1 ]; then echo "  ok   ($rc) $2"; else echo "  FAIL (got $rc, want $1 ${4:-}) $2"; sed 's/^/       | /' "$WORK/err" | head -5; FAILED=1; fi
}

STOP='{"session_id":"abc","transcript_path":"/tmp/t.jsonl","cwd":"/repo","hook_event_name":"Stop","stop_hook_active":false}'
REENTRY='{"session_id":"abc","hook_event_name":"Stop","stop_hook_active":true}'
ERR_OUT='Analyzing demo...

  error • Undefined name '"'"'foo'"'"' • lib/main.dart:3:3 • undefined_identifier

1 issue found. (ran in 2.1s)'
WARN_OUT='warning - Unused import - lib/a.dart:1:8 - unused_import'
INFO_OUT='   info • Prefer const constructors • lib/a.dart:4:5 • prefer_const_constructors

1 issue found.'

echo "run-analyze:"
reset_project; shim flutter 0 'No issues found! (ran in 1.2s)'
check 0 "clean analyze is silent" "$STOP" quiet
grep -q '^flutter analyze$' "$WORK/calls" && echo "  ok   default command is flutter analyze" || { echo "  FAIL default command"; FAILED=1; }

reset_project; shim flutter 1 "$ERR_OUT"
check 2 "error finding blocks" "$STOP" loud
check 0 "stop_hook_active=true never re-runs" "$REENTRY" quiet
check 2 "malformed JSON is treated as a normal stop" 'not json' loud
check 0 "no-node fallback still honours stop_hook_active" "$REENTRY" quiet "$SHIMS:/usr/bin:/bin"
check 2 "no-node fallback still blocks on errors" "$STOP" loud "$SHIMS:/usr/bin:/bin"

reset_project; shim flutter 1 "$WARN_OUT"
check 2 "legacy 'warning -' format blocks" "$STOP" loud

reset_project; shim flutter 1 "$INFO_OUT"
check 0 "info-only findings pass quietly" "$STOP" quiet

reset_project; shim flutter 1 'Error: Could not find a file named "pubspec.yaml"'
check 0 "tooling failure warns, does not block" "$STOP" loud

reset_project; shim flutter 0 'No issues found!' 5
if command -v timeout >/dev/null 2>&1; then
  RUN_ANALYZE_TIMEOUT=1 check 0 "timeout warns, does not block" "$STOP" loud
else
  echo "  skip timeout case (no timeout binary)"
fi

reset_project; shim flutter 1 "$ERR_OUT"; rm "$WORK/p/pubspec.yaml"
check 0 "no pubspec.yaml: skipped" "$STOP" quiet

reset_project
check 0 "no flutter on PATH: skipped" "$STOP" quiet "$SHIMS:/usr/bin:/bin:$NODE_DIR"

reset_project; shim flutter 0 'No issues found!'; fvm_shim; printf '{"flutter":"3.24.0"}\n' > "$WORK/p/.fvmrc"
check 0 "pinned project runs through fvm" "$STOP" quiet
grep -q '^fvm flutter analyze$' "$WORK/calls" && echo "  ok   fvm used when .fvmrc exists" || { echo "  FAIL fvm not used"; FAILED=1; }

reset_project; shim flutter 0 'No issues found!'; fvm_shim
check 0 "unpinned project" "$STOP" quiet
grep -q '^fvm' "$WORK/calls" && { echo "  FAIL fvm used without .fvmrc"; FAILED=1; } || echo "  ok   fvm not used without .fvmrc"

reset_project "dart analyze --fatal-infos"; shim dart 3 '  error - lib/a.dart:1:1 - Expected a semicolon - expected_token'
check 2 "filled placeholder runs that command" "$STOP" loud
grep -q '^dart analyze --fatal-infos$' "$WORK/calls" && echo "  ok   placeholder command used" || { echo "  FAIL placeholder command"; FAILED=1; }

reset_project; shim flutter 0 'No issues found!'; shim dart 1 'lib/a.dart: new convention violation'
mkdir -p "$WORK/p/tool"; : > "$WORK/p/tool/check_conventions.dart"
check 2 "convention checker exit 1 blocks after clean analyze" "$STOP" loud
shim dart 0 'ok'
check 0 "convention checker clean passes" "$STOP" quiet

reset_project "dart analyze"; shim dart 0 'No issues found!'; fvm_shim; printf '{"flutter":"3.24.0"}\n' > "$WORK/p/.fvmrc"
PINNED="$WORK/p/.fvm/flutter_sdk/bin/cache/dart-sdk/bin"
mkdir -p "$PINNED"
cat > "$PINNED/dart" <<EOF
#!/bin/sh
echo "pinned-dart \$*" >> "$WORK/calls"
[ "\$1" = analyze ] && echo '  error - lib/a.dart:1:1 - Expected a semicolon - expected_token' && exit 3
exit 1
EOF
chmod +x "$PINNED/dart"
check 2 "pinned SDK dart runs analyze directly, not through the fvm shim" "$STOP" loud
grep -q '^pinned-dart analyze$' "$WORK/calls" && ! grep -q '^fvm' "$WORK/calls" && echo "  ok   pinned dart binary used" || { echo "  FAIL pinned dart binary not used"; FAILED=1; }
cat > "$PINNED/dart" <<EOF
#!/bin/sh
echo "pinned-dart \$*" >> "$WORK/calls"
[ "\$1" = analyze ] && exit 0
exit 1
EOF
mkdir -p "$WORK/p/tool"; : > "$WORK/p/tool/check_conventions.dart"
check 2 "pinned SDK dart exit 1 from the convention checker blocks" "$STOP" loud

echo "run-analyze clean-result cache:"
P="$WORK/p"

ran() { # label: the last check must have run the analyzer
  if grep -q '^flutter analyze' "$WORK/calls"; then echo "  ok   ran: $1"; else echo "  FAIL skipped but should run: $1"; FAILED=1; fi
}
skipped() { # label: the last check must have skipped the analyzer
  if grep -q '^flutter analyze' "$WORK/calls"; then echo "  FAIL ran but should skip: $1"; FAILED=1; else echo "  ok   skipped: $1"; fi
}
stop() { : > "$WORK/calls"; check "${1:-0}" "${2:-stop}" "$STOP" "${3:--}"; }

cache_project() {
  reset_project; shim flutter 0 'No issues found!'
  mkdir -p "$P/lib" "$P/.dart_tool" "$P/tool" "$P/assets" "$SHIMS/cache"
  printf '{"frameworkVersion":"3.0.0"}\n' > "$SHIMS/cache/flutter.version.json"
  printf 'void main() {}\n' > "$P/lib/main.dart"
  printf 'packages: []\n' > "$P/pubspec.lock"
  printf '{"packages":[]}\n' > "$P/.dart_tool/package_config.json"
  printf '{}\n' > "$P/tool/conventions_baseline.json"
  printf 'linter:\n  rules: []\n' > "$P/analysis_options.yaml"
  printf 'readme\n' > "$P/README.md"
  stop 0 "first clean run" quiet; ran "first run fills the cache"
}

cache_project
stop 0 "unchanged tree" quiet; skipped "unchanged tree"
grep -q ' skip ' "$P/.dart_tool/run-analyze/log" && echo "  ok   skip is logged" || { echo "  FAIL skip not logged"; FAILED=1; }
printf 'readme two\n' > "$P/README.md"
stop; skipped "content edit to a non-input file (README.md)"

export RUN_ANALYZE_AUDIT_EVERY=1000
for change in \
  'printf "void main() { }\n" > "$P/lib/main.dart"|edit to a .dart file' \
  'printf "void main() {  }\n" > "$P/lib/main.dart"|second edit to the same .dart file' \
  'printf "void x() {}\n" > "$P/lib/new.dart"|new .dart file' \
  'rm "$P/lib/new.dart"|deleted .dart file' \
  'printf "linter:\n  rules: [a]\n" > "$P/analysis_options.yaml"|analysis_options.yaml' \
  'printf "packages: [x]\n" > "$P/pubspec.lock"|pubspec.lock' \
  'printf "name: demo2\n" > "$P/pubspec.yaml"|pubspec.yaml' \
  'printf "{\"packages\":[1]}\n" > "$P/.dart_tool/package_config.json"|package_config.json' \
  'printf "{\"a\":1}\n" > "$P/tool/conventions_baseline.json"|convention baseline' \
  ': > "$P/assets/logo.png"|new asset file (pubspec asset checks)' \
  'mkdir -p "$P/.fvm/flutter_sdk/bin/cache/dart-sdk"; echo 3.9.0 > "$P/.fvm/flutter_sdk/bin/cache/dart-sdk/version"|SDK version' \
  'echo "# edited" >> "$P/.claude/hooks/run-analyze.sh"|the hook itself'
do
  eval "${change%%|*}"
  stop; ran "${change##*|}"
  stop; skipped "unchanged after ${change##*|}"
done
unset RUN_ANALYZE_AUDIT_EVERY

cache_project; shim flutter 1 "$ERR_OUT"
printf 'void main() { }\n' > "$P/lib/main.dart"
stop 2 "error run" loud
shim flutter 0 'No issues found!'
stop; ran "a failed run is never cached"
stop; skipped "the next clean run is cached"

cache_project
RUN_ANALYZE_NO_CACHE=1 stop; ran "RUN_ANALYZE_NO_CACHE=1 forces a full run"

cache_project
cat > "$SHIMS/flutter" <<EOF
#!/bin/sh
echo "flutter \$*" >> "$WORK/calls"
printf 'void late() {}\n' > "$P/lib/late_\$\$.dart"
echo 'No issues found!'
EOF
chmod +x "$SHIMS/flutter"
printf 'void main() { }\n' > "$P/lib/main.dart"
stop; ran "run during which the tree changes"
grep -q 'tree changed while the analyzer ran' "$P/.dart_tool/run-analyze/log" && echo "  ok   not cached when the tree changed mid-run" || { echo "  FAIL mid-run change was cached"; FAILED=1; }
shim flutter 0 'No issues found!'
stop; ran "next stop after a mid-run change runs again"

cache_project
mkdir -p "$P/build"; : > "$P/build/out.txt"
stop; ran "build/ counts when the analyzer does not exclude it"
printf 'analyzer:\n  exclude:\n    - build/**\n' > "$P/analysis_options.yaml"
stop; ran "exclude added"
: > "$P/build/out2.txt"
stop; skipped "build/ change ignored when analysis_options excludes build/"

cache_project
export RUN_ANALYZE_AUDIT_EVERY=3
stop; skipped "skip 1 of 3"
stop; skipped "skip 2 of 3"
stop; ran "every 3rd skip is an audit run"
stop; skipped "a clean audit keeps the cache"
stop; skipped "skip 2 after audit"
shim flutter 1 "$ERR_OUT"
stop 2 "audit run that finds issues" loud
[ -f "$P/.claude/.run-analyze-disabled" ] && echo "  ok   audit mismatch disables the cache" || { echo "  FAIL cache not disabled"; FAILED=1; }
grep -q 'AUDIT MISMATCH' "$P/.dart_tool/run-analyze/log" && echo "  ok   mismatch logged" || { echo "  FAIL mismatch not logged"; FAILED=1; }
shim flutter 0 'No issues found!'
stop; ran "disabled cache: full run"
stop; ran "disabled cache: still a full run"
unset RUN_ANALYZE_AUDIT_EVERY

cache_project; shim dart 1 'lib/a.dart: new convention violation'
: > "$P/tool/check_conventions.dart"
stop 2 "convention violation" loud
shim dart 0 'ok'
stop; ran "a convention failure is never cached"

never_cached() { # label: two stops in a row must both run
  stop; ran "$1 (1st stop)"
  stop; ran "$1 (2nd stop: never cached)"
}

echo "run-analyze cache, review round 1 cases:"
aba_shim() { # $1 = cp flags for the restore copy
  cat > "$SHIMS/flutter" <<EOF
#!/bin/sh
echo "flutter \$*" >> "$WORK/calls"
cp $1 "$P/lib/main.dart" "$WORK/saved.dart"
printf 'void main() { BROKEN }\n' > "$P/lib/main.dart"
cp $1 "$WORK/saved.dart" "$P/lib/main.dart"
echo 'No issues found!'
EOF
  chmod +x "$SHIMS/flutter"
}
cache_project; printf 'void main() { }\n' > "$P/lib/main.dart"; aba_shim ""
stop; ran "edit undone during the run (stash + pop)"
shim flutter 0 'No issues found!'
stop; ran "after an undone mid-run edit the result was not cached"
cache_project; printf 'void main() { }\n' > "$P/lib/main.dart"; aba_shim "-p"
stop; ran "edit undone during the run, restore keeps the mtime"
shim flutter 0 'No issues found!'
stop; ran "mtime-preserving restore was not cached either"

cache_project; printf '#!/bin/sh\ncat\nexit 2\n' > "$SHIMS/sort"; chmod +x "$SHIMS/sort"
printf 'void main() { }\n' > "$P/lib/main.dart"
never_cached "sort fails inside the fingerprint"
grep -q 'no cache: file listing failed' "$P/.dart_tool/run-analyze/log" && echo "  ok   listing failure logged" || { echo "  FAIL listing failure not logged"; FAILED=1; }
rm -f "$SHIMS/sort"

REAL_FIND=$(command -v find)
cache_project; printf '#!/bin/sh\n"%s" "$@"\nexit 1\n' "$REAL_FIND" > "$SHIMS/find"; chmod +x "$SHIMS/find"
printf 'void main() { }\n' > "$P/lib/main.dart"
never_cached "find prints its listing but then fails (an unreadable dir)"
rm -f "$SHIMS/find"

cache_project; printf '#!/bin/sh\necho "flutter $*" >> "%s"\nexit 0\n' "$WORK/calls" > "$SHIMS/flutter"; chmod +x "$SHIMS/flutter"
printf 'void main() { }\n' > "$P/lib/main.dart"
never_cached "exit 0 without an analyzer summary (crash)"

cache_project; fvm_shim; printf '{"flutter":"3.24.0"}\n' > "$P/.fvmrc"
never_cached "run through the fvm shim"

cache_project; rm -rf "$P/.dart_tool"
stop; ran "missing .dart_tool"
stop; skipped "cache works without a prior .dart_tool"

cache_project; printf 'void x() {}\n' > "$P/lib/a b.dart"
stop; ran "new file with a space in its name"
stop; skipped "unchanged after a spaced file name"
printf 'void y() {}\n' > "$P/lib/a b.dart"
stop; ran "edit to a file with a space in its name"

cache_project; printf '{"flutter":"3.24.0"}\n' > "$P/.fvmrc"
stop; ran ".fvmrc added"
stop; skipped "unchanged after .fvmrc"
printf '{"flutter":"3.27.0"}\n' > "$P/.fvmrc"
stop; ran ".fvmrc pin changed"
cache_project; printf '{"frameworkVersion":"3.1.0"}\n' > "$SHIMS/cache/flutter.version.json"
stop; ran "Flutter framework version changed"

cache_project; rm "$SHIMS/cache/flutter.version.json"
never_cached "SDK version unknown"

cache_project; rm "$P/pubspec.lock"
never_cached "no local pubspec.lock (workspace member)"

cache_project; printf '{"packages":[{"name":"shared","rootUri":"../../shared/"}]}\n' > "$P/.dart_tool/package_config.json"
never_cached "path dependency outside the project"
cache_project; printf '{"packages":[{"name":"x","rootUri":"file:///D:/elsewhere/x/"}]}\n' > "$P/.dart_tool/package_config.json"
never_cached "absolute package outside the pub cache"
cache_project; printf '{"packages":[{"name":"a","rootUri":"file:///C:/Users/u/AppData/Local/Pub/Cache/hosted/pub.dev/a-1.0.0"},{"name":"flutter","rootUri":"file:///C:/Users/u/fvm/versions/3.47.8/packages/flutter"},{"name":"demo","rootUri":"../"}]}\n' > "$P/.dart_tool/package_config.json"
stop; ran "pub cache, fvm SDK and the project itself"
stop; skipped "those package locations are cacheable"

cache_project; printf 'include: ../analysis_options.yaml\n' > "$P/analysis_options.yaml"
never_cached "analysis_options include outside the project"
pinned_plugin() { # $1 = dependency line for the plugin's pubspec
  mkdir -p "$P/third_party/riverpod_lint"
  printf 'name: riverpod_lint\nversion: 3.1.9\nenvironment:\n  sdk: ">=3.0.0 <4.0.0"\ndependencies:\n  analyzer: 14.6.0\n  riverpod_analyzer_utils: 1.0.0-dev.12\n%b\n' "$1" > "$P/third_party/riverpod_lint/pubspec.yaml"
}
cache_project; pinned_plugin '  yaml: "3.1.4"'
printf 'include: package:flutter_lints/flutter.yaml\nplugins:\n  riverpod_lint:\n    path: third_party/riverpod_lint\n' > "$P/analysis_options.yaml"
stop; ran "plugin pinned to a path inside the project"
stop; skipped "in-project plugin path with exact dependency versions is cacheable"
cache_project; pinned_plugin '  yaml: ^3.1.4'
printf 'plugins:\n  riverpod_lint:\n    path: third_party/riverpod_lint\n' > "$P/analysis_options.yaml"
never_cached "in-project plugin with a dependency range"
cache_project; pinned_plugin '  yaml:\n    git: https://example.com/yaml.git'
printf 'plugins:\n  riverpod_lint:\n    path: third_party/riverpod_lint\n' > "$P/analysis_options.yaml"
never_cached "in-project plugin with a git dependency"
cache_project; pinned_plugin '  yaml: 3.1.4'
printf 'plugins:\n  riverpod_lint:\n    path: third_party/riverpod_lint\n    diagnostics:\n      some_rule: false\n' > "$P/analysis_options.yaml"
stop; ran "plugin with a diagnostics block"
stop; skipped "a diagnostics block does not stop the cache"
cache_project; printf 'plugins:\n  my_lints_v2: ^1.0.0\n' > "$P/analysis_options.yaml"
never_cached "plugin name with digits resolved by version"
cache_project; printf 'plugins: {my_lints: ^1.0.0}\n' > "$P/analysis_options.yaml"
never_cached "inline plugins map"
cache_project; printf 'plugins:\n  riverpod_lint:\n    version: ^3.0.0\n' > "$P/analysis_options.yaml"
never_cached "plugin with a version key"
cache_project; pinned_plugin '  yaml: 3.1.4'; printf 'plugins:\n  riverpod_lint:\n    path: third_party/../../x\n' > "$P/analysis_options.yaml"
never_cached "plugin path that climbs out with .."
cache_project; printf 'include:\n  - ../shared_options.yaml\n' > "$P/analysis_options.yaml"
never_cached "include written as a YAML list"
cache_project; printf 'include: [../shared_options.yaml]\n' > "$P/analysis_options.yaml"
never_cached "include written as a flow list"
cache_project; printf 'include: lints/base.yaml\n' > "$P/analysis_options.yaml"
stop; ran "include of an in-project file"
stop; skipped "in-project include is cacheable"
cache_project; mkdir -p "$P/sub"; printf 'include: ../../outside.yaml\n' > "$P/sub/analysis_options.yaml"
never_cached "nested analysis_options reaching outside"
cache_project; printf '{"packages":[{"name":"x","rootUri":"../a/../../x/"}]}\n' > "$P/.dart_tool/package_config.json"
never_cached "package rootUri that climbs out mid-path"
cache_project; printf '{"packages":[{"name":"x","rootUri":"../packages/x/"}]}\n' > "$P/.dart_tool/package_config.json"
stop; ran "path dependency inside the project"
stop; skipped "in-project path dependency is cacheable"

cache_project; printf '{"flutter":"3.24.0"}\n' > "$P/.fvmrc"
stop; ran "pin file without fvm installed"
printf '{"frameworkVersion":"3.9.9"}\n' > "$SHIMS/cache/flutter.version.json"
stop; ran "PATH SDK upgraded while the pin file stayed the same"

cache_project; printf 'void main() { }\n' > "$P/lib/main.dart"
cat > "$SHIMS/flutter" <<EOF
#!/bin/sh
echo "flutter \$*" >> "$WORK/calls"
printf 'void b() {}\n' > "$P/lib/b.dart"
rm -f "$P/lib/b.dart"
echo 'No issues found!'
EOF
chmod +x "$SHIMS/flutter"
sleep 1
stop; ran "file created and deleted during the run"
shim flutter 0 'No issues found!'
stop; ran "a create-and-delete during the run was not cached"

cache_project; i=0; while [ $i -lt 3000 ]; do echo "2026-01-01T00:00:00Z padding line $i ................................................"; i=$((i+1)); done >> "$P/.dart_tool/run-analyze/log"
stop
[ "$(wc -c < "$P/.dart_tool/run-analyze/log")" -le 200000 ] && echo "  ok   log is capped" || { echo "  FAIL log not capped"; FAILED=1; }
cache_project; printf 'plugins:\n  riverpod_lint: ^3.0.0\n' > "$P/analysis_options.yaml"
never_cached "plugin resolved by version"
cache_project; printf 'plugins:\n  riverpod_lint:\n    path: ../riverpod_lint\n' > "$P/analysis_options.yaml"
never_cached "plugin path outside the project"

cache_project; printf 'analyzer:\n  exclude:\n    - build/generated/**\n' > "$P/analysis_options.yaml"
stop; ran "partial build/ exclude"
mkdir -p "$P/build"; : > "$P/build/other.txt"
stop; ran "build/ still counts when only part of it is excluded"

cache_project; mkdir -p "$P/elsewhere"; printf 'void z() {}\n' > "$P/elsewhere/z.dart"
if ln -s "$P/elsewhere" "$P/lib/linked" 2>/dev/null && [ -L "$P/lib/linked" ]; then
  never_cached "symlink in the project"
  rm -f "$P/lib/linked"; mkdir -p "$P/linux/flutter/ephemeral/.plugin_symlinks"
  ln -s "$P/elsewhere" "$P/linux/flutter/ephemeral/.plugin_symlinks/plugin_a"
  stop; ran "Flutter's generated plugin symlink"
  stop; skipped "generated plugin symlinks do not stop the cache"
else
  rm -rf "$P/lib/linked"
  echo "  skip symlink cases (this shell cannot create a real symlink)"
fi

cache_project
export RUN_ANALYZE_AUDIT_EVERY=2
stop; skipped "skip 1 of 2"
cat > "$SHIMS/flutter" <<EOF
#!/bin/sh
echo "flutter \$*" >> "$WORK/calls"
printf 'void late() {}\n' > "$P/lib/late.dart"
echo '  error - lib/late.dart:1:1 - Expected a semicolon - expected_token'
exit 3
EOF
chmod +x "$SHIMS/flutter"
stop 2 "audit run with findings while the tree changes" loud
[ -f "$P/.claude/.run-analyze-disabled" ] && { echo "  FAIL audit disabled the cache although the tree changed"; FAILED=1; } || echo "  ok   no false alarm when the tree changed during the audit"
unset RUN_ANALYZE_AUDIT_EVERY

cache_project; : > "$P/.claude/.run-analyze-disabled"; rm -rf "$P/.dart_tool"
never_cached "disabled flag survives flutter clean (lives in .claude/)"

exit $FAILED
