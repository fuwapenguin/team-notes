#!/usr/bin/env bash
# Exercises agent-write-guard.sh with real PreToolUse payloads, once per available JSON parser.
# Run: bash .claude/hooks/tests/agent-write-guard.test.sh   (exits non-zero on any failure)

HOOK="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/agent-write-guard.sh"
FAILED=0
ROOT_WIN='C:\\work\\proj'
export CLAUDE_PROJECT_DIR='C:\work\proj'

payload() { # $1 = file_path as it appears inside JSON, $2 = optional agent_type
  local extra=""
  [ -n "${2:-}" ] && extra=",\"agent_type\":\"$2\",\"agent_id\":\"a1\""
  printf '{"session_id":"s1","hook_event_name":"PreToolUse","tool_name":"Write","tool_input":{"file_path":"%s","content":"x"}%s}' "$1" "$extra"
}

run() { # $1 expected rc, $2 label, $3 payload, $4.. hook args
  local want="$1" label="$2" in="$3" rc
  shift 3
  printf '%s' "$in" | bash "$HOOK" "$@" >/dev/null 2>"$TMP_ERR"
  rc=$?
  if [ "$rc" = "$want" ]; then
    echo "  ok   ($rc) [$PARSER] $label"
  else
    echo "  FAIL (got $rc, want $want) [$PARSER] $label"; sed 's/^/        /' "$TMP_ERR"; FAILED=1
  fi
}

TMP_ERR=$(mktemp)
PARSERS=""
for p in jq node python3 python; do
  command -v "$p" >/dev/null 2>&1 && "$p" --version >/dev/null 2>&1 && PARSERS="$PARSERS $p"
done
PARSERS="$PARSERS sed"

for PARSER in $PARSERS; do
  export HOOK_JSON_PARSERS="$PARSER"

  run 0 "documentation: docs file (Windows abs)"  "$(payload "$ROOT_WIN\\\\docs\\\\guide.md")" documentation
  run 0 "documentation: doc/ singular"            "$(payload "$ROOT_WIN\\\\doc\\\\tech\\\\a.md")" documentation
  run 0 "documentation: Docs/ capitalised"        "$(payload "$ROOT_WIN\\\\Docs\\\\a.md")" documentation
  run 0 "documentation: own memory"               "$(payload "$ROOT_WIN\\\\.claude\\\\agent-memory\\\\documentation\\\\MEMORY.md")" documentation
  run 0 "documentation: add-dir sibling docs"     "$(payload 'D:\\other\\docs\\x.md')" documentation
  run 2 "documentation: lib code"                 "$(payload "$ROOT_WIN\\\\lib\\\\main.dart")" documentation
  run 2 "documentation: other agent memory"       "$(payload "$ROOT_WIN\\\\.claude\\\\agent-memory\\\\testing\\\\M.md")" documentation
  run 2 "documentation: traversal out of docs"    "$(payload "$ROOT_WIN\\\\docs\\\\..\\\\lib\\\\main.dart")" documentation
  run 0 "documentation: msys-style path"          "$(payload '/c/work/proj/docs/a.md')" documentation

  run 0 "testing: test/"                          "$(payload "$ROOT_WIN\\\\test\\\\a_test.dart")" testing
  run 0 "testing: integration_test/"              "$(payload "$ROOT_WIN\\\\integration_test\\\\app_test.dart")" testing
  run 0 "testing: functions __tests__"            "$(payload "$ROOT_WIN\\\\functions\\\\src\\\\__tests__\\\\x.ts")" testing
  run 0 "testing: colocated *_test.go"            "$(payload "$ROOT_WIN\\\\pkg\\\\api\\\\handler_test.go")" testing
  run 0 "testing: *.spec.ts"                      "$(payload "$ROOT_WIN\\\\src\\\\a.spec.ts")" testing
  run 2 "testing: production source"              "$(payload "$ROOT_WIN\\\\lib\\\\features\\\\login.dart")" testing
  run 2 "testing: 'latest/' is not test/"         "$(payload "$ROOT_WIN\\\\lib\\\\latest\\\\x.dart")" testing

  run 0 "feature-planner: docs/features"          "$(payload "$ROOT_WIN\\\\docs\\\\features\\\\login\\\\plan.md")" feature-planner
  run 0 "feature-planner: doc/proposals"          "$(payload "$ROOT_WIN\\\\doc\\\\proposals\\\\p.md")" feature-planner
  run 2 "feature-planner: reference docs"         "$(payload "$ROOT_WIN\\\\docs\\\\technical\\\\arch.md")" feature-planner
  run 2 "feature-planner: code"                   "$(payload "$ROOT_WIN\\\\lib\\\\main.dart")" feature-planner

  run 0 "compliance-drafter: register"            "$(payload "$ROOT_WIN\\\\docs\\\\compliance\\\\compliance_register.md")" compliance-drafter
  run 0 "compliance-drafter: own memory"          "$(payload "$ROOT_WIN\\\\.claude\\\\agent-memory\\\\compliance-drafter\\\\M.md")" compliance-drafter
  run 2 "compliance-drafter: other docs"          "$(payload "$ROOT_WIN\\\\docs\\\\features\\\\x.md")" compliance-drafter

  run 0 "meta-builder: .claude/agents"            "$(payload "$ROOT_WIN\\\\.claude\\\\agents\\\\x.md")" meta-builder
  run 0 "meta-builder: root CLAUDE.md"            "$(payload "$ROOT_WIN\\\\CLAUDE.md")" meta-builder
  run 2 "meta-builder: nested CLAUDE.md"          "$(payload "$ROOT_WIN\\\\backend\\\\CLAUDE.md")" meta-builder
  run 2 "meta-builder: another repo .claude"      "$(payload 'D:\\other\\.claude\\x.md')" meta-builder

  run 0 "product-strategist: prd"                 "$(payload "$ROOT_WIN\\\\docs\\\\product\\\\prd\\\\login.md")" product-strategist
  run 2 "product-strategist: ux folder"           "$(payload "$ROOT_WIN\\\\docs\\\\product\\\\ux\\\\flow.md")" product-strategist
  run 0 "content-designer: arb"                   "$(payload "$ROOT_WIN\\\\lib\\\\l10n\\\\app_nl.arb")" content-designer
  run 2 "content-designer: arb outside lib"       "$(payload "$ROOT_WIN\\\\assets\\\\x.arb")" content-designer
  run 0 "content-designer: arb in lib/localization" "$(payload "$ROOT_WIN\\\\lib\\\\localization\\\\app_en.arb")" content-designer
  run 0 "compliance-drafter: doc/ root"           "$(payload "$ROOT_WIN\\\\doc\\\\compliance\\\\privacy-reviews\\\\r.md")" compliance-drafter
  run 2 "documentation: product folder excluded"  "$(payload "$ROOT_WIN\\\\docs\\\\product\\\\prd\\\\x.md")" documentation
  run 2 "documentation: architecture excluded"    "$(payload "$ROOT_WIN\\\\doc\\\\architecture\\\\adr\\\\1.md")" documentation
  run 0 "documentation: features still allowed"   "$(payload "$ROOT_WIN\\\\docs\\\\features\\\\login.md")" documentation
  run 2 "content-designer: dart code"             "$(payload "$ROOT_WIN\\\\lib\\\\l10n\\\\l10n.dart")" content-designer
  run 0 "solution-architect: adr"                 "$(payload "$ROOT_WIN\\\\doc\\\\architecture\\\\adr\\\\0001-x.md")" solution-architect
  run 2 "solution-architect: data folder"         "$(payload "$ROOT_WIN\\\\docs\\\\architecture\\\\data\\\\data-classification.md")" solution-architect
  run 0 "data-architect: classification"          "$(payload "$ROOT_WIN\\\\docs\\\\architecture\\\\data\\\\data-classification.md")" data-architect
  run 2 "data-architect: code"                    "$(payload "$ROOT_WIN\\\\lib\\\\models\\\\user.dart")" data-architect
  run 0 "reliability-engineer: ops"               "$(payload "$ROOT_WIN\\\\docs\\\\ops\\\\slo.md")" reliability-engineer
  run 2 "certification-auditor: compliance"       "$(payload "$ROOT_WIN\\\\docs\\\\compliance\\\\ropa.md")" certification-auditor

  run 0 "brand-strategist: strategy file"         "$(payload "$ROOT_WIN\\\\docs\\\\brand\\\\strategy\\\\strategy.md")" brand-strategist
  run 0 "brand-strategist: own memory"            "$(payload "$ROOT_WIN\\\\.claude\\\\agent-memory\\\\brand-strategist\\\\MEMORY.md")" brand-strategist
  run 2 "brand-strategist: copy folder"           "$(payload "$ROOT_WIN\\\\docs\\\\brand\\\\copy\\\\web\\\\home.md")" brand-strategist
  run 2 "brand-strategist: brand spec"            "$(payload "$ROOT_WIN\\\\docs\\\\brand\\\\brand.md")" brand-strategist
  run 2 "brand-strategist: voice preset"          "$(payload "$ROOT_WIN\\\\.claude\\\\skills\\\\brand-voice\\\\presets\\\\acme.md")" brand-strategist
  run 0 "brand-copywriter: copy file"             "$(payload "$ROOT_WIN\\\\doc\\\\brand\\\\copy\\\\social\\\\2026-10-11-post.md")" brand-copywriter
  run 0 "brand-copywriter: voice preset"          "$(payload "$ROOT_WIN\\\\.claude\\\\skills\\\\brand-voice\\\\presets\\\\acme.md")" brand-copywriter
  run 2 "brand-copywriter: shared template"       "$(payload "$ROOT_WIN\\\\.claude\\\\skills\\\\brand-voice\\\\presets\\\\template.md")" brand-copywriter
  run 2 "brand-copywriter: claim rules"           "$(payload "$ROOT_WIN\\\\.claude\\\\skills\\\\brand-claims\\\\presets\\\\acme.md")" brand-copywriter
  run 2 "brand-copywriter: strategy folder"       "$(payload "$ROOT_WIN\\\\docs\\\\brand\\\\strategy\\\\strategy.md")" brand-copywriter
  run 2 "brand-copywriter: skill body"            "$(payload "$ROOT_WIN\\\\.claude\\\\skills\\\\brand-voice\\\\SKILL.md")" brand-copywriter
  run 2 "documentation: brand strategy excluded"  "$(payload "$ROOT_WIN\\\\docs\\\\brand\\\\strategy\\\\x.md")" documentation
  run 2 "documentation: brand copy excluded"      "$(payload "$ROOT_WIN\\\\docs\\\\brand\\\\copy\\\\x.md")" documentation
  run 0 "documentation: other brand docs allowed" "$(payload "$ROOT_WIN\\\\docs\\\\brand\\\\brand.md")" documentation

  run 0 "no arg, no agent_type (main session)"   "$(payload "$ROOT_WIN\\\\lib\\\\main.dart")"
  run 2 "no arg, agent_type=testing from payload" "$(payload "$ROOT_WIN\\\\lib\\\\main.dart" testing)"
  run 0 "no arg, unscoped agent from payload"     "$(payload "$ROOT_WIN\\\\lib\\\\main.dart" Explore)"
  run 2 "explicit unknown agent fails closed"     "$(payload "$ROOT_WIN\\\\docs\\\\a.md")" no-such-agent
  run 2 "missing file_path fails closed"          '{"tool_name":"Write","tool_input":{"content":"x"}}' documentation
  run 0 "NotebookEdit notebook_path"              "{\"tool_name\":\"NotebookEdit\",\"tool_input\":{\"notebook_path\":\"$ROOT_WIN\\\\test\\\\n.ipynb\"}}" testing
done

CLAUDE_PROJECT_DIR=/srv/proj HOOK_JSON_PARSERS=sed PARSER=posix
run 0 "posix project dir: docs"  '{"tool_input":{"file_path":"/srv/proj/docs/a.md"}}' documentation
run 2 "posix project dir: src"   '{"tool_input":{"file_path":"/srv/proj/src/a.ts"}}' documentation

rm -f "$TMP_ERR"
exit $FAILED
