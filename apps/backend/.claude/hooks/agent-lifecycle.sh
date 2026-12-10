#!/usr/bin/env bash
# SubagentStart + SubagentStop hook: appends one JSON line per event to the audit log.
# Logs only timing, event, agent type/id and session id; never prompts, output or PII.
# Never blocks: always exits 0.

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

EVENT=$(json_get hook_event_name)
AGENT_TYPE=$(json_get agent_type)
AGENT_ID=$(json_get agent_id)
SESSION=$(json_get session_id)
TS=$(date -u +%Y-%m-%dT%H:%M:%SZ)

LINE="{\"ts\":$(json_str "$TS"),\"event\":$(json_str "${EVENT:-unknown}"),\"agentType\":$(json_str "${AGENT_TYPE:-unknown}"),\"agentId\":$(json_str "${AGENT_ID:-}"),\"session\":$(json_str "${SESSION:-unknown}")}"

mkdir -p "$(dirname "$AUDIT_LOG")" 2>/dev/null
printf '%s\n' "$LINE" >> "$AUDIT_LOG" 2>/dev/null
exit 0
