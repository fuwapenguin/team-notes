#!/usr/bin/env bash
# Exercises run-lint.sh with real Stop-hook JSON and a stubbed npm.
# Run: bash .claude/hooks/tests/run-lint.test.sh   (exit 1 if any case fails)
set -u

HOOK_SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/run-lint.sh"
WORK=$(mktemp -d "${HOOK_TEST_TMP:-${TMPDIR:-/tmp}}/run-lint.XXXXXX")
trap 'rm -rf "$WORK"' EXIT
NODE_BIN=$(command -v node 2>/dev/null || echo /nonexistent/node)
SHIMS="$WORK/shims"
P="$WORK/p"
FAILED=0

# Built in two parts so an installer filling placeholders leaves them unfilled.
UNFILLED_DIR='{''{BACKEND_DIR}''}'
UNFILLED_CMD='{''{LINT_COMMAND}''}'

reset() { # $1 = BACKEND_DIR value, $2 = LINT_COMMAND value ("" = the unfilled placeholder)
  local dir="${1:-$UNFILLED_DIR}" cmd="${2:-$UNFILLED_CMD}"
  rm -rf "$P" "$SHIMS"; mkdir -p "$P/.claude/hooks" "$P/functions/node_modules" "$SHIMS"
  sed -e "s|^BACKEND_DIR=.*|BACKEND_DIR=\"$dir\"|" -e "s|^LINT_COMMAND=.*|LINT_COMMAND=\"$cmd\"|" \
    "$HOOK_SRC" > "$P/.claude/hooks/run-lint.sh"
  grep -q "^BACKEND_DIR=\"$dir\"\$" "$P/.claude/hooks/run-lint.sh" &&
    grep -q "^LINT_COMMAND=\"$cmd\"\$" "$P/.claude/hooks/run-lint.sh" ||
    { echo "  FAIL could not set config lines in $HOOK_SRC"; exit 1; }
  printf '{"name":"fn","scripts":{"lint":"eslint --ext .ts ."}}\n' > "$P/functions/package.json"
  # node stays reachable through a one-file shim so the real npm next to it is not.
  printf '#!/bin/sh\nexec "%s" "$@"\n' "$NODE_BIN" > "$SHIMS/node"; chmod +x "$SHIMS/node"
  npm_shim 0 ""
}

npm_shim() { # exit-code output [sleep]
  printf '%s\n' "$2" > "$SHIMS/npm.out"
  cat > "$SHIMS/npm" <<EOF
#!/bin/sh
echo "npm \$* (cwd=\$(basename "\$PWD"))" >> "$WORK/calls"
${3:+sleep $3}
cat "$SHIMS/npm.out"
exit $1
EOF
  chmod +x "$SHIMS/npm"
}

check() { # expected-exit label json [quiet|loud|-] [path]
  local path="${5:-$SHIMS:/usr/bin:/bin}" rc ok=1
  : > "$WORK/calls"
  (cd "$P" && printf '%s' "$3" | PATH="$path" "$BASH" .claude/hooks/run-lint.sh >"$WORK/out" 2>"$WORK/err")
  rc=$?
  [ "$rc" = "$1" ] || ok=0
  [ "${4:--}" = quiet ] && [ -s "$WORK/err" ] && ok=0
  [ "${4:--}" = loud ] && [ ! -s "$WORK/err" ] && ok=0
  if [ $ok = 1 ]; then echo "  ok   ($rc) $2"; else echo "  FAIL (got $rc, want $1 ${4:-}) $2"; sed 's/^/       | /' "$WORK/err" | head -5; FAILED=1; fi
}

STOP='{"session_id":"abc","transcript_path":"/tmp/t.jsonl","hook_event_name":"Stop","stop_hook_active":false}'
REENTRY='{"session_id":"abc","hook_event_name":"Stop","stop_hook_active":true}'
LINT_FAIL='/repo/functions/src/index.ts
  12:5  error  Missing return type  @typescript-eslint/explicit-function-return-type

1 problem (1 error, 0 warnings)'

echo "run-lint:"
reset
check 0 "clean lint is silent" "$STOP" quiet
grep -q '^npm run lint --silent (cwd=functions)$' "$WORK/calls" && echo "  ok   default runs npm run lint --silent in functions/" || { echo "  FAIL default command: $(cat "$WORK/calls")"; FAILED=1; }

npm_shim 1 "$LINT_FAIL"
check 2 "lint failure blocks with output" "$STOP" loud
grep -q 'explicit-function-return-type' "$WORK/err" && echo "  ok   lint output is fed back" || { echo "  FAIL output missing"; FAILED=1; }
check 0 "stop_hook_active=true never re-runs" "$REENTRY" quiet
mkdir -p "$WORK/nonode"; cp "$SHIMS/npm" "$WORK/nonode/npm"
check 2 "no-node fallback: still blocks" "$STOP" loud "$WORK/nonode:/usr/bin:/bin"
check 0 "no-node fallback honours stop_hook_active" "$REENTRY" quiet "$WORK/nonode:/usr/bin:/bin"

rm -rf "$P/functions/node_modules"
check 0 "missing node_modules: warn and skip" "$STOP" loud
[ -s "$WORK/calls" ] && { echo "  FAIL npm ran without node_modules"; FAILED=1; } || echo "  ok   npm not run without node_modules"

reset; printf '{"name":"fn","scripts":{"build":"tsc"}}\n' > "$P/functions/package.json"; npm_shim 1 "missing script: lint"
check 0 "no lint script: skipped" "$STOP" quiet

reset; rm "$P/functions/package.json"
check 0 "no functions/package.json: skipped" "$STOP" quiet

reset; npm_shim 0 "" 5
if command -v timeout >/dev/null 2>&1; then
  RUN_LINT_TIMEOUT=1 check 0 "timeout warns, does not block" "$STOP" loud
else
  echo "  skip timeout case (no timeout binary)"
fi

reset "backend/" "npm run lint:ci"
mkdir -p "$P/backend/node_modules"; printf '{"scripts":{"lint:ci":"eslint ."}}\n' > "$P/backend/package.json"
npm_shim 1 "$LINT_FAIL"
check 2 "filled placeholders: other dir and script" "$STOP" loud
grep -q '^npm run lint:ci (cwd=backend)$' "$WORK/calls" && echo "  ok   placeholder values used" || { echo "  FAIL placeholders: $(cat "$WORK/calls")"; FAILED=1; }

exit $FAILED
