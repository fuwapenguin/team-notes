#!/usr/bin/env bash
# Exercises setup-health.sh (SessionStart) in a throwaway project dir.
# Run: bash .claude/hooks/tests/setup-health.test.sh   (exits non-zero on any failure)

HOOK="${HOOK:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/setup-health.sh}"
FAILED=0
WORK=$(mktemp -d); trap 'rm -rf "$WORK"' EXIT
export CLAUDE_PROJECT_DIR="$WORK"
START='{"session_id":"s","hook_event_name":"SessionStart","source":"startup"}'

check() { # $1 label, $2 want substring or "-" for silence
  local out rc
  out=$(printf '%s' "$START" | bash "$HOOK" 2>/dev/null); rc=$?
  if [ "$rc" != 0 ]; then echo "  FAIL $1 (rc $rc)"; FAILED=1; return; fi
  if [ "$2" = "-" ]; then
    [ -z "$out" ] && echo "  ok   $1" || { echo "  FAIL $1 (unexpected: $out)"; FAILED=1; }
  elif printf '%s' "$out" | grep -qF -- "$2"; then echo "  ok   $1"
  else echo "  FAIL $1 (want '$2', got: $out)"; FAILED=1; fi
}
skill() { # $1 name, $2 frontmatter metadata lines
  mkdir -p "$WORK/.claude/skills/$1"
  printf -- '---\nname: %s\ndescription: test\nmetadata:\n%b---\nbody\n' "$1" "$2" > "$WORK/.claude/skills/$1/SKILL.md"
}

mkdir -p "$WORK/.claude"
check "empty project is silent" "-"

skill fresh "  verified: \"$(date +%F)\"\n  review-every: \"90d\"\n"
skill nometa "  owner: \"x\"\n"
check "fresh skill and no metadata are silent" "-"

skill stale '  verified: "2020-01-01"\n  review-every: "30d"\n'
check "expired skill listed" "stale(2020-01-01)"

skill pack '  status: "shell"\n  verified: ""\n  review-every: "30d"\n'
check "shell skill counted" "1 shell skill(s)"

rm -rf "$WORK/.claude/skills"
skill crlf '  verified: "2020-01-01"\n  review-every: "30d"\n'
sed -i.bak 's/$/\r/' "$WORK/.claude/skills/crlf/SKILL.md" && rm -f "$WORK/.claude/skills/crlf/SKILL.md.bak"
check "CRLF skill still read" "crlf(2020-01-01)"

rm -rf "$WORK/.claude/skills"
touch "$WORK/.claude/.allow-prod-action"
check "old override file reported as ignored" "Old override file .claude/.allow-prod-action exists"
check "old override file: Claude must not delete it" "Current protect-* hooks ignore it"
rm -f "$WORK/.claude/.allow-prod-action"
touch "$WORK/.claude/.allow-untested-code"
check "quality-hook skip file reported as armed" "Skip file .claude/.allow-untested-code is still armed"
rm -f "$WORK/.claude/.allow-untested-code"

mkdir -p "$WORK/.agents" "$WORK/.claude/agents"
echo a > "$WORK/.claude/agents/a.md"
touch -t 202001010000 "$WORK/.claude/agents/a.md"
touch "$WORK/.agents/.mirror-stamp"
check "mirror in sync is silent" "-"
touch "$WORK/.claude/agents/a.md"
touch -t 202001010000 "$WORK/.agents/.mirror-stamp"
check "stale mirror reported" "agent mirror may be stale"

[ "$FAILED" = 0 ] && echo "setup-health: all passed" || echo "setup-health: FAILURES"
exit "$FAILED"
