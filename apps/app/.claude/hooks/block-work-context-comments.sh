#!/usr/bin/env bash
# PostToolUse (Edit|Write|MultiEdit): blocks source files that carry work-context
# markers (phase labels, plan sections, ticket or PR references, "fixed in step 3").
# That context rots fast and belongs in the commit message, not the code.
# Deliberate exception: `touch .claude/.allow-work-context-comment` (single use).
set -u

# Project-specific extra patterns (ERE), e.g. a ticket prefix: 'ABC-[0-9]+'
EXTRA_PATTERNS=()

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

FILE_PATH=$(json_get tool_input.file_path)
[ -z "$FILE_PATH" ] && FILE_PATH=$(json_get tool_input.path)
[ -z "$FILE_PATH" ] && exit 0
FILE_PATH="${FILE_PATH//\\//}"
[ -f "$FILE_PATH" ] || exit 0

case "$FILE_PATH" in
  *.g.dart|*.freezed.dart|*.mocks.dart|*.gr.dart|*/app_localizations*.dart) exit 0 ;;
  *.d.ts|*.min.js|*/node_modules/*|*/build/*|*/dist/*|*/.dart_tool/*|*/third_party/*|*/vendor/*) exit 0 ;;
esac
case "$FILE_PATH" in
  *.dart|*.ts|*.tsx|*.mts|*.cts|*.js|*.jsx|*.mjs|*.cjs|*.go|*.py|*.kt|*.kts|*.swift|*.java|*.cs|*.cpp|*.cc|*.h|*.hpp|*.rules|*.sh|*.php) ;;
  *) exit 0 ;;
esac

# Case-sensitive markers anywhere in the file, comments and strings alike.
ANYWHERE=(
  'Phase [A-Z]\b'
  'Phase [0-9]+([a-z]|\.[0-9]+)?\b'
  'Plan §'
)
# Case-insensitive task chatter, only after a comment marker (//, /*, *, #).
COMMENT_LEAD='(//|/\*|^[[:space:]]*\*|^[[:space:]]*#)'
IN_COMMENTS=(
  "$COMMENT_LEAD.*\b(fixed|added|changed|moved|removed|introduced|implemented|refactored|updated)[[:space:]]+(in|during|for|as part of)[[:space:]]+(the[[:space:]]+)?(phase|sprint|milestone|(step|stage)[[:space:]]+[0-9])"
  "$COMMENT_LEAD.*\b(sprint|milestone)[[:space:]]+[0-9]+[a-z]?\b"
  "$COMMENT_LEAD.*\b(ticket|story|jira|linear)[[:space:]]*#?[A-Z][A-Z0-9]*-[0-9]+\b"
  "$COMMENT_LEAD.*\bticket[[:space:]]*#[0-9]+\b"
  "$COMMENT_LEAD.*\bper[[:space:]]+(the[[:space:]]+)?plan[[:space:]]*(§|section|step)"
)

MATCHES=""
for p in "${ANYWHERE[@]}" "${EXTRA_PATTERNS[@]+"${EXTRA_PATTERNS[@]}"}"; do
  HIT=$(grep -nE "$p" "$FILE_PATH" 2>/dev/null || true)
  [ -n "$HIT" ] && MATCHES="$MATCHES$HIT"$'\n'
done
for p in "${IN_COMMENTS[@]}"; do
  HIT=$(grep -inE "$p" "$FILE_PATH" 2>/dev/null || true)
  [ -n "$HIT" ] && MATCHES="$MATCHES$HIT"$'\n'
done
[ -z "$MATCHES" ] && exit 0
MATCHES=$(printf '%s' "$MATCHES" | sort -t: -k1,1n -u | head -n 30)

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SENTINEL="$ROOT/.claude/.allow-work-context-comment"
if [ -f "$SENTINEL" ]; then
  rm -f "$SENTINEL"
  echo "block-work-context-comments: override consumed for $FILE_PATH" >&2
  exit 0
fi

cat >&2 <<EOF
BLOCKED: $FILE_PATH contains work-context markers.

$MATCHES

Phase labels ("Phase A", "Phase 1.2"), plan references ("Plan §5.3"), ticket or
PR ids and "fixed in step 3" notes go stale at once and belong in the commit
message, not the source.

Fix options:
  - Delete the comment if it only restates WHAT or narrates task history.
  - Rewrite it to keep the WHY (constraint, invariant, surprising behaviour).
  - If the reference is load-bearing (quoting a contract, a permanent doc
    heading), ask the user to run: touch .claude/.allow-work-context-comment
    (single use, consumed on the next match).
EOF
exit 2
