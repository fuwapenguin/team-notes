#!/usr/bin/env bash
# guard-build-filter.sh
# PreToolUse(Bash): blocks `build_runner ... --build-filter`. On a cold builder
# cache a filtered build writes only the filtered outputs and deletes every other
# generated file (.g.dart, .freezed.dart, .mocks.dart), hundreds at a time.
# Single-use override: touch .claude/.allow-build-filter
# Exit 2 = block (stderr is Claude's feedback). Exit 0 = allow.
set -uo pipefail

# ---- config ----------------------------------------------------------------
FULL_BUILD_CMD="dart run build_runner build --delete-conflicting-outputs"
# -----------------------------------------------------------------------------

INPUT=""
[ -t 0 ] || INPUT=$(cat)

# Reads a string at a dotted path from the hook JSON. jq, node, python, awk:
# first one present wins (HOOK_JSON_PARSER forces one, for tests).
json_get() {
  local p="$1" k="${1##*.}" out want="${HOOK_JSON_PARSER:-}"
  if { [ -z "$want" ] || [ "$want" = jq ]; } && command -v jq >/dev/null 2>&1 &&
     out=$(printf '%s' "$INPUT" | jq -r --arg p "$p" 'getpath($p|split(".")) | select(type=="string")' 2>/dev/null); then
    printf '%s' "$out" | tr -d '\r'; return 0
  fi
  if { [ -z "$want" ] || [ "$want" = node ]; } && command -v node >/dev/null 2>&1 &&
     out=$(printf '%s' "$INPUT" | node -e 'let v=JSON.parse(require("fs").readFileSync(0,"utf8"));for(const k of process.argv[1].split("."))v=v==null?undefined:v[k];if(typeof v==="string")process.stdout.write(v)' "$p" 2>/dev/null); then
    printf '%s' "$out"; return 0
  fi
  local py
  for py in python3 python; do
    if { [ -z "$want" ] || [ "$want" = python ]; } && command -v "$py" >/dev/null 2>&1 &&
       out=$(printf '%s' "$INPUT" | PYTHONIOENCODING=utf-8 "$py" -c '
import sys, json
v = json.loads(sys.stdin.buffer.read().decode("utf-8"))
for k in sys.argv[1].split("."):
    v = v.get(k) if isinstance(v, dict) else None
if isinstance(v, str):
    sys.stdout.write(v)
' "$p" 2>/dev/null); then
      printf '%s' "$out" | tr -d '\r'; return 0
    fi
  done
  printf '%s' "$INPUT" | awk -v key="$k" 'BEGIN { RS = "\001" } {
    if (!match($0, "\"" key "\"[ \t\r\n]*:[ \t\r\n]*\"")) exit
    i = RSTART + RLENGTH; out = ""
    while (i <= length($0)) {
      c = substr($0, i, 1)
      if (c == "\\") {
        n = substr($0, i + 1, 1)
        if (n == "n") out = out "\n"; else if (n == "t") out = out "\t"
        else if (n == "r") out = out "\r"; else if (n == "u") out = out "\\u"
        else out = out n
        i += 2; continue
      }
      if (c == "\"") break
      out = out c; i++
    }
    printf "%s", out
  }'
}

CMD=$(json_get tool_input.command)
[ -z "$CMD" ] && exit 0

PROJECT_DIR="${CLAUDE_PROJECT_DIR:-$(pwd)}"
PROJECT_DIR="${PROJECT_DIR//\\//}"
SENTINEL="$PROJECT_DIR/.claude/.allow-build-filter"

N=$(printf '%s' "$CMD" | tr '\r\n\t' '   ' | tr -s ' ')
N="${N# }"

is_filtered_build() {
  case "$1" in
    *build_runner*--build-filter*|*build_runner*--build_filter*) return 0 ;;
  esac
  return 1
}
is_filtered_build "$N" || exit 0

case "$CMD" in
  *';'*|*'&'*|*'|'*|*'$('*|*'`'*|*$'\n'*) ;;
  *)
    set -f; set -- $N; set +f
    case "${1:-}" in echo|printf|cat|tee) exit 0 ;; esac ;;
esac

# Quoted text (commit messages, echo payloads) is data. Drop it, unless the
# command hands a quoted string to a shell.
STRIPPED=$(printf '%s' "$N" | awk '{
  out = ""; q = ""
  for (i = 1; i <= length($0); i++) {
    c = substr($0, i, 1)
    if (q == "") {
      if (c == "\"" || c == "\047") { q = c; out = out " Q "; continue }
      out = out c
    } else if (c == "\\" && q == "\"") { i++ }
    else if (c == q) { q = "" }
  }
  print out
}')
if ! is_filtered_build "$STRIPPED"; then
  case "$N" in
    *"bash -c"*|*"sh -c"*|*eval*) ;;
    *) exit 0 ;;
  esac
fi

# A heredoc feeding a file or a commit message is data too.
if printf '%s' "$N" | grep -qE '(^|[;&|] *)(cat|tee|git +(commit|tag|notes))[^;&|]*<<'; then
  exit 0
fi

if [ -f "$SENTINEL" ]; then
  rm -f "$SENTINEL"
  echo "guard-build-filter: override consumed" >&2
  exit 0
fi

cat >&2 <<EOF
BLOCKED by guard-build-filter: build_runner --build-filter

Reason: on a cold builder cache a filtered build_runner build deletes every
OTHER generated file. It has wiped hundreds of .g.dart / .freezed.dart /
.mocks.dart files in one run.

Regenerate with a full build instead:
    $FULL_BUILD_CMD

If the user is certain the builder cache is warm, they can opt in once:
    touch .claude/.allow-build-filter
EOF
exit 2
