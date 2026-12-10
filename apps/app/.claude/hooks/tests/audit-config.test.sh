#!/usr/bin/env bash
# Exercises audit-config.sh with ConfigChange payloads, once per available JSON parser.
# Run: bash .claude/hooks/tests/audit-config.test.sh   (exits non-zero on any failure)

HOOK="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/audit-config.sh"
FAILED=0
WORK=$(mktemp -d)
export CLAUDE_PROJECT_DIR="$WORK"
LOG="$WORK/.claude/audit.log"

check() {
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

  printf '%s' '{"session_id":"sess-1","hook_event_name":"ConfigChange","source":"project_settings","file_path":"C:\\work\\proj\\.claude\\settings.json"}' | bash "$HOOK"
  check "project_settings change exits 0 (never blocks)" $?
  grep -q '"source":"project_settings","file":"C:/work/proj/.claude/settings.json","session":"sess-1","agent":"main"' "$LOG"
  check "line has source, forward-slash file, session, agent=main" $?

  printf '%s' '{"session_id":"sess-1","hook_event_name":"ConfigChange","source":"skills","file_path":"/home/u/proj/.claude/skills/x/SKILL.md","agent_type":"meta-builder"}' | bash "$HOOK"
  check "skills change exits 0" $?
  tail -1 "$LOG" | grep -q '"source":"skills","file":"/home/u/proj/.claude/skills/x/SKILL.md","session":"sess-1","agent":"meta-builder"'
  check "skills line records the subagent" $?

  printf '%s' '{"hook_event_name":"ConfigChange","source":"policy_settings"}' | bash "$HOOK"
  check "no file_path exits 0" $?
  tail -1 "$LOG" | grep -q '"source":"policy_settings","file":""'; check "missing file_path logged empty" $?

  printf '%s' 'not json' | bash "$HOOK"; check "garbage input exits 0" $?

  if command -v node >/dev/null 2>&1; then
    node -e 'require("fs").readFileSync(process.argv[1],"utf8").trim().split("\n").forEach(l=>JSON.parse(l))' "$LOG" 2>/dev/null
    check "every line is valid JSON" $?
  fi
done

rm -rf "$WORK"
exit $FAILED
