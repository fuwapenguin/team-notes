#!/usr/bin/env bash
# PostToolUse (Edit|Write|MultiEdit): prettier --write + eslint --fix on the edited
# TS/JS file with the package's own local binaries, then reports what eslint
# cannot fix (exit 2, so Claude sees it). Silent when clean. Skips build output.
set -u

BACKEND_DIR="functions/"
case "$BACKEND_DIR" in *"{{"*) BACKEND_DIR="" ;; esac
FORMAT_TIMEOUT=60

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

with_timeout() {
  local secs="$1"; shift
  if command -v timeout >/dev/null 2>&1; then timeout "$secs" "$@"; else "$@"; fi
}

FILE_PATH=$(json_get tool_input.file_path)
[ -z "$FILE_PATH" ] && FILE_PATH=$(json_get tool_input.path)
[ -z "$FILE_PATH" ] && exit 0
FILE_PATH="${FILE_PATH//\\//}"

case "$FILE_PATH" in
  *.d.ts) exit 0 ;;
  *.ts|*.tsx|*.mts|*.cts|*.js|*.jsx|*.mjs|*.cjs) ;;
  *) exit 0 ;;
esac
case "$FILE_PATH" in
  */node_modules/*|*/dist/*|*/build/*|*/.firebase/*|*/lib/*.js|*/lib/*.js.map|*/coverage/*) exit 0 ;;
esac
[ -f "$FILE_PATH" ] || exit 0

if [ -n "$BACKEND_DIR" ]; then
  case "$FILE_PATH" in
    */"${BACKEND_DIR%/}"/*|"${BACKEND_DIR%/}"/*) ;;
    *) exit 0 ;;
  esac
fi

PKG_DIR=$(dirname "$FILE_PATH")
while [ ! -f "$PKG_DIR/package.json" ]; do
  PARENT=$(dirname "$PKG_DIR")
  { [ "$PARENT" = "$PKG_DIR" ] || [ "$PARENT" = "." ]; } && exit 0
  PKG_DIR="$PARENT"
done

BIN="$PKG_DIR/node_modules/.bin"
cd "$PKG_DIR" || exit 0

if [ -x "$BIN/prettier" ]; then
  with_timeout "$FORMAT_TIMEOUT" "$BIN/prettier" --write "$FILE_PATH" >/dev/null 2>&1 \
    || echo "auto-format-ts: prettier failed on $FILE_PATH" >&2
fi

[ -x "$BIN/eslint" ] || exit 0

# eslint exits 1 when problems remain after --fix; the second pass reports them.
with_timeout "$FORMAT_TIMEOUT" "$BIN/eslint" --fix "$FILE_PATH" >/dev/null 2>&1

# linebreak-style is off because CRLF is local Windows noise; git normalises it.
LINT_OUTPUT=$(with_timeout "$FORMAT_TIMEOUT" "$BIN/eslint" --rule '{"linebreak-style":"off"}' "$FILE_PATH" 2>&1)
case $? in
  0) exit 0 ;;
  1)
    cat >&2 <<EOF
auto-format-ts: eslint problems remain in $FILE_PATH that --fix cannot repair.
Fix them now; the predeploy/CI lint runs the same rules.

$LINT_OUTPUT
EOF
    exit 2
    ;;
  *)
    echo "auto-format-ts: eslint could not run on $FILE_PATH (config or tooling problem); not blocking." >&2
    printf '%s\n' "$LINT_OUTPUT" | tail -n 20 >&2
    exit 0
    ;;
esac
