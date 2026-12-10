#!/usr/bin/env bash
# Stop hook: runs the backend lint when Claude finishes a turn. Blocks (exit 2,
# output on stderr) when lint fails. Silent when clean. Skips with a warning when
# dependencies are not installed or the lint times out.
set -u

BACKEND_DIR="functions/"
case "$BACKEND_DIR" in *"{{"*) BACKEND_DIR="functions" ;; esac
LINT_COMMAND="npm run lint"
case "$LINT_COMMAND" in *"{{"*) LINT_COMMAND="npm run lint --silent" ;; esac
LINT_TIMEOUT="${RUN_LINT_TIMEOUT:-240}"
MAX_LINES=150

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
cd "$ROOT/${BACKEND_DIR%/}" 2>/dev/null || exit 0
[ -f package.json ] || exit 0

set -- $LINT_COMMAND
command -v "$1" >/dev/null 2>&1 || exit 0

# `npm run lint` with no lint script would fail every turn; skip instead.
if [ "$1" = "npm" ] && [ "${2:-}" = "run" ] && command -v node >/dev/null 2>&1; then
  node -e 'const s=(require("./package.json").scripts||{}); process.exit(s[process.argv[1]]?0:1)' "${3:-lint}" || exit 0
fi

if [ ! -d node_modules ]; then
  echo "run-lint: ${BACKEND_DIR%/}/node_modules is missing; skipping lint. Run npm install there to enable it." >&2
  exit 0
fi

if command -v timeout >/dev/null 2>&1; then
  OUTPUT=$(timeout "$LINT_TIMEOUT" "$@" 2>&1)
else
  OUTPUT=$("$@" 2>&1)
fi
CODE=$?

[ "$CODE" -eq 0 ] && exit 0

if [ "$CODE" -eq 124 ]; then
  echo "run-lint: '$*' timed out after ${LINT_TIMEOUT}s; not blocking." >&2
  exit 0
fi

cat >&2 <<EOF
run-lint: '$*' in ${BACKEND_DIR%/}/ reported issues. Fix them before finishing.
(exit code: $CODE; last $MAX_LINES lines)

$(printf '%s\n' "$OUTPUT" | tail -n "$MAX_LINES")
EOF
exit 2
