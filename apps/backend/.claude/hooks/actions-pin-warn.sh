#!/usr/bin/env bash
# PostToolUse (Edit|Write|MultiEdit), WARN ONLY: a GitHub Actions workflow or action file uses a
# third-party action by tag or branch instead of a full commit SHA. A tag can be moved to other code;
# a SHA cannot. Local (./) and docker:// references are skipped. The CI check is the gate.

# ---- config ---------------------------------------------------------------
WORKFLOW_GLOBS=".github/workflows/*.yml .github/workflows/*.yaml */action.yml */action.yaml action.yml action.yaml"
ALLOW_OWNERS=""      # owners trusted by tag, space separated (empty = none; pinning everything is the safe default)
# ---------------------------------------------------------------------------

HOOK_INPUT=$(cat 2>/dev/null || true)

json_get() {
  local key="$1" p out
  for p in ${HOOK_JSON_PARSERS:-jq node python3 python sed}; do
    case "$p" in
      jq) command -v jq >/dev/null 2>&1 || continue
        out=$(printf '%s' "$HOOK_INPUT" | jq -r --arg k "$key" 'getpath($k | split(".")) // empty | tostring' 2>/dev/null) || continue ;;
      node) command -v node >/dev/null 2>&1 || continue
        out=$(printf '%s' "$HOOK_INPUT" | node -e 'let v=JSON.parse(require("fs").readFileSync(0,"utf8"));for(const k of process.argv[1].split("."))v=(v==null||typeof v!=="object")?undefined:v[k];if(v!=null)process.stdout.write(typeof v==="object"?JSON.stringify(v):String(v))' "$key" 2>/dev/null) || continue ;;
      python3|python) command -v "$p" >/dev/null 2>&1 || continue
        out=$(printf '%s' "$HOOK_INPUT" | "$p" -c 'import sys,json
v=json.loads(sys.stdin.buffer.read().decode("utf-8"))
for k in sys.argv[1].split("."):
    v=v.get(k) if isinstance(v,dict) else None
if v is not None:
    s=json.dumps(v) if isinstance(v,(dict,list)) else (str(v).lower() if isinstance(v,bool) else str(v))
    sys.stdout.buffer.write(s.encode("utf-8"))' "$key" 2>/dev/null) || continue ;;
      sed)
        out=$(printf '%s' "$HOOK_INPUT" | tr -d '\r\n' | sed -nE 's/.*"'"${key##*.}"'"[[:space:]]*:[[:space:]]*("(([^"\\]|\\.)*)"|(true|false|-?[0-9.]+)).*/\2\4/p' | sed 's/\\\(.\)/\1/g') ;;
      *) continue ;;
    esac
    printf '%s' "$out"
    return 0
  done
}

FILE=$(json_get tool_input.file_path)
[ -z "$FILE" ] && exit 0
ROOT="${CLAUDE_PROJECT_DIR:-$PWD}"
ROOT="${ROOT//\\//}"; FILE="${FILE//\\//}"
case "$ROOT" in /[a-zA-Z]/*) ROOT="${ROOT:1:1}:${ROOT:2}" ;; esac
case "$FILE" in /[a-zA-Z]/*) FILE="${FILE:1:1}:${FILE:2}" ;; esac
shopt -s nocasematch
REL="$FILE"
case "$FILE" in "$ROOT"/*) REL="${FILE:${#ROOT}+1}" ;; esac
ok=0
set -f
for g in $WORKFLOW_GLOBS; do
  # shellcheck disable=SC2053
  [[ "$REL" == $g ]] && ok=1
done
set +f
shopt -u nocasematch
[ "$ok" = 1 ] || exit 0
cd "$ROOT" 2>/dev/null || exit 0
[ -f "$REL" ] || exit 0

BAD=""
while IFS= read -r line; do
  ref=$(printf '%s' "$line" | sed -E 's/^[[:space:]-]*uses:[[:space:]]*//; s/[[:space:]]+#.*$//; s/^["'"'"']//; s/["'"'"'][[:space:]]*$//; s/[[:space:]]+$//')
  case "$ref" in ./*|docker://*|'') continue ;; esac
  owner="${ref%%/*}"
  skip=0
  for o in $ALLOW_OWNERS; do [ "$o" = "$owner" ] && skip=1; done
  [ "$skip" = 1 ] && continue
  pin="${ref##*@}"
  if [ "$pin" = "$ref" ] || ! printf '%s' "$pin" | grep -Eq '^[0-9a-f]{40}$'; then
    BAD="$BAD $ref"
  fi
done <<EOF
$(grep -E '^[[:space:]-]*uses:' "$REL" 2>/dev/null | tr -d '\r')
EOF

[ -z "$BAD" ] && exit 0
MSG="actions-pin-warn: $REL uses actions not pinned to a full commit SHA:$BAD. Pin each to the 40-character commit SHA of the release you checked, with the tag as a comment (uses: owner/repo@<sha> # vX.Y.Z); resolve the SHA from the action's repository, never from memory."
ESCAPED=$(printf '%s' "$MSG" | tr -d '\000-\011\013-\037' | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g')
printf '{"hookSpecificOutput":{"hookEventName":"PostToolUse","additionalContext":"%s"}}\n' "$ESCAPED"
exit 0
