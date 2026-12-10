#!/usr/bin/env bash
# Exercises agent-lifecycle.sh with SubagentStart/SubagentStop payloads, once per available JSON parser.
# Run: bash .claude/hooks/tests/agent-lifecycle.test.sh   (exits non-zero on any failure)

HOOK="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/agent-lifecycle.sh"
FAILED=0
WORK=$(mktemp -d)
export CLAUDE_PROJECT_DIR="$WORK"
LOG="$WORK/.claude/audit.log"

check() { # $1 label, $2 condition result (0 = pass)
  if [ "$2" = 0 ]; then echo "  ok   [$PARSER] $1"; else echo "  FAIL [$PARSER] $1"; FAILED=1; fi
}

PARSERS=""
for p in jq node python3 python; do
  command -v "$p" >/dev/null 2>&1 && "$p" --version >/dev/null 2>&1 && PARSERS="$PARSERS $p"
done
PARSERS="$PARSERS sed"

for PARSER in $PARSERS; do
  export HOOK_JSON_PARSERS="$PARSER"
  rm -rf "$WORK/.claude"

  printf '%s' '{"session_id":"sess-1","transcript_path":"C:\\t.jsonl","cwd":"C:\\work","hook_event_name":"SubagentStart","agent_id":"agent-9","agent_type":"code-reviewer"}' | bash "$HOOK"
  check "SubagentStart exits 0" $?
  printf '%s' '{"session_id":"sess-1","hook_event_name":"SubagentStop","stop_hook_active":false,"agent_id":"agent-9","agent_type":"code-reviewer","agent_transcript_path":"C:\\a.jsonl","last_assistant_message":"secret \"output\" text"}' | bash "$HOOK"
  check "SubagentStop exits 0" $?

  [ "$(wc -l < "$LOG" | tr -d ' ')" = 2 ]; check "two lines appended" $?
  grep -q '"event":"SubagentStart","agentType":"code-reviewer","agentId":"agent-9","session":"sess-1"' "$LOG"; check "start line has event/type/id/session" $?
  grep -q '"event":"SubagentStop","agentType":"code-reviewer"' "$LOG"; check "stop line has event/type" $?
  ! grep -q 'secret' "$LOG"; check "last_assistant_message never logged" $?
  grep -qE '^\{"ts":"[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z"' "$LOG"; check "ISO UTC timestamp" $?
  if command -v node >/dev/null 2>&1; then
    node -e 'require("fs").readFileSync(process.argv[1],"utf8").trim().split("\n").forEach(l=>JSON.parse(l))' "$LOG" 2>/dev/null
    check "every line is valid JSON" $?
  fi

  printf '%s' '{"hook_event_name":"SubagentStop","session_id":"s2"}' | bash "$HOOK"
  check "missing agent_type still exits 0" $?
  tail -1 "$LOG" | grep -q '"agentType":"unknown"'; check "missing agent_type logged as unknown" $?

  printf '' | bash "$HOOK"; check "empty stdin exits 0" $?
  [ "$(wc -l < "$LOG" | tr -d ' ')" = 3 ]; check "empty stdin writes nothing" $?
done

rm -rf "$WORK"
exit $FAILED
