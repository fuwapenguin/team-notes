#!/usr/bin/env bash
# ConfigChange hook: appends one JSON line per settings/skill change to the audit log
# (tamper-evidence trail for the automation layer). Log only: exit 2 here would block
# the config change, so this hook always exits 0.

# ---- config ---------------------------------------------------------------
AUDIT_LOG="${CLAUDE_PROJECT_DIR:-.}/.claude/audit.log"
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

json_str() {
  printf '"%s"' "$(printf '%s' "$1" | tr -d '\000-\037' | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g')"
}

[ -z "$HOOK_INPUT" ] && exit 0

SOURCE=$(json_get source)
FILE=$(json_get file_path)
SESSION=$(json_get session_id)
AGENT=$(json_get agent_type)
TS=$(date -u +%Y-%m-%dT%H:%M:%SZ)

LINE="{\"ts\":$(json_str "$TS"),\"event\":\"ConfigChange\",\"source\":$(json_str "${SOURCE:-unknown}"),\"file\":$(json_str "${FILE//\\//}"),\"session\":$(json_str "${SESSION:-unknown}"),\"agent\":$(json_str "${AGENT:-main}")}"

mkdir -p "$(dirname "$AUDIT_LOG")" 2>/dev/null
printf '%s\n' "$LINE" >> "$AUDIT_LOG" 2>/dev/null
exit 0
