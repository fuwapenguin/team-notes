#!/usr/bin/env bash
# Exercises block-work-context-comments.sh with real PostToolUse JSON and real files.
# Run: bash .claude/hooks/tests/block-work-context-comments.test.sh   (exit 1 if any case fails)
set -u

HOOK_SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/block-work-context-comments.sh"
WORK=$(mktemp -d "${HOOK_TEST_TMP:-${TMPDIR:-/tmp}}/block-wcc.XXXXXX")
trap 'rm -rf "$WORK"' EXIT
NODE_DIR=$(dirname "$(command -v node 2>/dev/null || echo /nonexistent/node)")
P="$WORK/p"
FAILED=0
rm -rf "$P"; mkdir -p "$P/.claude/hooks" "$P/lib" "$P/src" "$P/docs"
cp "$HOOK_SRC" "$P/.claude/hooks/"

payload() {
  node -e 'console.log(JSON.stringify({session_id:"abc",hook_event_name:"PostToolUse",tool_name:"Edit",tool_input:{file_path:process.argv[1],old_string:"a",new_string:"b"},tool_response:{success:true}}))' "$1"
}

case_file() { # expected-exit label filename content [path]
  local f="$P/$3" path="${5:-/usr/bin:/bin:$NODE_DIR}" rc
  printf '%s\n' "$4" > "$f"
  (cd "$P" && payload "$f" | PATH="$path" "$BASH" .claude/hooks/block-work-context-comments.sh >/dev/null 2>"$WORK/err")
  rc=$?
  if [ "$rc" = "$1" ]; then echo "  ok   ($rc) $2"; else echo "  FAIL (got $rc, want $1) $2"; sed 's/^/       | /' "$WORK/err" | head -4; FAILED=1; fi
}

echo "block-work-context-comments:"
echo " should BLOCK (2):"
case_file 2 "Phase letter label"            lib/a.dart  "// Phase B: wire the repository"
case_file 2 "Phase number with sub-id"      lib/a.dart  "/// Added in Phase 4b for the export"
case_file 2 "Phase 1.2 in a string"         lib/a.dart  "const t = 'Phase 1.2 rollout';"
case_file 2 "Plan section reference"        src/a.ts    "// see Plan §5.3"
case_file 2 "fixed in phase 3 (lowercase)"  src/a.ts    "const x = 1; // fixed in phase 3"
case_file 2 "added during sprint"           src/a.ts    "/* added during the sprint review */"
case_file 2 "removed in step 2"             lib/a.dart  "  // removed in step 2 of the migration"
case_file 2 "sprint number"                 src/a.go    "// TODO sprint 14 cleanup"
case_file 2 "ticket key"                    src/a.py    "# ticket ABC-123: handle nulls"
case_file 2 "jira key in block comment"     src/a.ts    " * Jira PROJ-42 follow-up"
case_file 2 "ticket #number"                src/a.js    "// ticket #881"
case_file 2 "per the plan section"          lib/a.dart  "// per the plan section 2, keep this"
case_file 2 "no-node sed fallback"          lib/a.dart  "// Phase C" "/usr/bin:/bin"

echo " should ALLOW (0):"
case_file 0 "plain WHY comment"             lib/a.dart  "// Firestore rejects batches over the documented limit, so chunk."
case_file 0 "upstream issue link"           lib/a.dart  "// Workaround for upstream issue #12345 in the web renderer."
case_file 0 "UTF-8 / SHA-256 tokens"        src/a.ts    "// Encode as UTF-8 and hash with SHA-256."
case_file 0 "ISO control number"            lib/a.dart  "// ISO 27002 A.8.15 logging control"
case_file 0 "lowercase phase in code"       src/a.ts    "const phase = 2; // two-phase commit"
case_file 0 "subscription plan wording"     src/a.ts    "// added for the plan upgrade flow"
case_file 0 "step without number"           src/a.ts    "// whitespace is removed in the step below"
case_file 0 "markdown docs are not scanned" docs/plan.md "Phase 1: Plan §2"
case_file 0 "generated file skipped"        lib/a.g.dart "// Phase A"

echo " plumbing:"
(cd "$P" && printf '%s' '{"tool_name":"Bash","tool_input":{"command":"ls"}}' | "$BASH" .claude/hooks/block-work-context-comments.sh >/dev/null 2>&1) \
  && echo "  ok   (0) payload without file_path" || { echo "  FAIL payload without file_path"; FAILED=1; }
(cd "$P" && payload "$P/lib/missing.dart" | "$BASH" .claude/hooks/block-work-context-comments.sh >/dev/null 2>&1) \
  && echo "  ok   (0) missing file" || { echo "  FAIL missing file"; FAILED=1; }
WIN=$(cygpath -w "$P/lib/a.dart" 2>/dev/null || echo "$P/lib/a.dart")
printf '// Phase A\n' > "$P/lib/a.dart"
(cd "$P" && payload "$WIN" | "$BASH" .claude/hooks/block-work-context-comments.sh >/dev/null 2>&1); rc=$?
[ "$rc" = 2 ] && echo "  ok   (2) Windows backslash path" || { echo "  FAIL Windows path (got $rc)"; FAILED=1; }

: > "$P/.claude/.allow-work-context-comment"
(cd "$WORK" && payload "$P/lib/a.dart" | "$BASH" "$P/.claude/hooks/block-work-context-comments.sh" >/dev/null 2>&1); rc=$?
[ "$rc" = 0 ] && [ ! -f "$P/.claude/.allow-work-context-comment" ] \
  && echo "  ok   (0) sentinel at repo root allows once and is consumed (CWD elsewhere)" \
  || { echo "  FAIL sentinel (got $rc)"; FAILED=1; }
(cd "$P" && payload "$P/lib/a.dart" | "$BASH" .claude/hooks/block-work-context-comments.sh >/dev/null 2>&1); rc=$?
[ "$rc" = 2 ] && echo "  ok   (2) blocks again once the sentinel is used" || { echo "  FAIL after sentinel (got $rc)"; FAILED=1; }

exit $FAILED
