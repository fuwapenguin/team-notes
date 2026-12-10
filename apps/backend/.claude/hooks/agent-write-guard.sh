#!/usr/bin/env bash
# PreToolUse (Edit|Write|MultiEdit|NotebookEdit) guard: a scoped subagent may only write inside its allowed paths.
# Wire in the agent's frontmatter with the agent name as argument:
#   bash "$CLAUDE_PROJECT_DIR/.claude/hooks/agent-write-guard.sh" documentation
# Without an argument it reads agent_type from the hook input (settings.json wiring).
# Exit 2 + stderr = blocked; exit 0 = allowed.

# ---- config ---------------------------------------------------------------
# Bash glob patterns, space separated, matched case-insensitively against the
# path relative to the project root (or the absolute path when outside it).
# `*` also matches '/'. Edit these per project.
guard_globs() {
  case "$1" in
    documentation)
      echo 'docs/* doc/* */docs/* */doc/*' ;;
    testing)
      echo 'test/* */test/* tests/* */tests/* integration_test/* */integration_test/*
            __tests__/* */__tests__/* testing/* */testing/* testutil/* */testutil/* testutils/* */testutils/*
            *_test.go *_test.dart *.test.ts *.test.tsx *.test.js *.test.jsx
            *.spec.ts *.spec.tsx *.spec.js *.spec.jsx' ;;
    feature-planner)
      echo 'docs/features/* docs/proposals/* docs/brainstorms/* docs/planning/*
            doc/features/* doc/proposals/* doc/brainstorms/* doc/planning/*
            */docs/features/* */docs/proposals/* */docs/brainstorms/* */docs/planning/*
            */doc/features/* */doc/proposals/* */doc/brainstorms/* */doc/planning/*' ;;
    compliance-drafter)    docs_globs compliance ;;
    meta-builder)
      echo '.claude/* CLAUDE.md' ;;
    product-strategist)    docs_globs product/prd product/strategy ;;
    ux-researcher)         docs_globs product/research ;;
    ux-designer)           docs_globs product/ux ;;
    content-designer)      docs_globs product/content; echo 'lib/*.arb */lib/*.arb' ;;
    growth-analyst)        docs_globs product/growth ;;
    support-analyst)       docs_globs product/support ;;
    store-specialist)      docs_globs release/store ;;
    solution-architect)    docs_globs architecture/adr architecture/api architecture/overview architecture/threat-models ;;
    data-architect)        docs_globs architecture/data ;;
    reliability-engineer)  docs_globs ops ;;
    ai-engineer)           docs_globs ai ;;
    certification-auditor) docs_globs certification ;;
    brand-strategist)      docs_globs brand/strategy ;;
    brand-copywriter)      docs_globs brand/copy; echo '.claude/skills/brand-voice/presets/*' ;;
    *) return 1 ;;
  esac
}

# Paths an agent may not write even inside its allowed globs: folders other agents own.
guard_excludes() {
  case "$1" in
    documentation)
      docs_globs product architecture ops ai certification compliance release/store brand/strategy brand/copy ;;
    brand-copywriter)
      echo '.claude/skills/brand-voice/presets/template.md' ;;
    *) return 0 ;;
  esac
}

# docs/<dir>/* in both doc roots, at the project root or one level down
docs_globs() {
  local d
  for d in "$@"; do
    printf '%s ' "docs/$d/* doc/$d/* */docs/$d/* */doc/$d/* docs/$d.md doc/$d.md"
  done
  echo
}

guard_hint() {
  case "$1" in
    documentation)      echo "If code, skills or config need a change, stop and report it; the main session makes it. Product, architecture, ops, ai, certification, compliance, release/store, brand/strategy and brand/copy folders have their own owners." ;;
    testing)            echo "If production code must change for a test to pass, stop and report why; do not change production code." ;;
    feature-planner)    echo "If the plan implies a change elsewhere, write it as a task in the plan; do not make it." ;;
    compliance-drafter) echo "Record a needed code fix as a register row plus a note; never touch code and never block a release." ;;
    meta-builder)       echo "For product code, leave the meta-builder agent and use the main session." ;;
    content-designer)   echo "Text outside the ARB files and product/content/ is changed by the main session; legally binding text goes to compliance." ;;
    solution-architect) echo "Data model and classification docs belong to data-architect (architecture/data/)." ;;
    brand-strategist)   echo "Copy and the voice preset belong to brand-copywriter; design files to the design skills. Report what needs changing." ;;
    brand-copywriter)   echo "Claim rules, the shared presets/template.md and strategy files are changed by the main session or brand-strategist; report the change." ;;
    *)                  echo "Stop and report the needed change to the main session." ;;
  esac
}

# Every scoped agent may also write its own memory directory.
ALLOW_OWN_MEMORY=1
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

norm_path() {
  local p="${1//\\//}"
  case "$p" in
    /[a-zA-Z]/*) p="${p:1:1}:${p:2}" ;;
  esac
  case "$p" in
    [a-zA-Z]:/*) p="$(printf '%s' "${p:0:1}" | tr '[:upper:]' '[:lower:]')${p:1}" ;;
  esac
  while [[ "$p" == *"/./"* ]]; do p="${p//\/.\//\/}"; done
  [[ "$p" == ./* ]] && p="${p#./}"
  printf '%s' "$p"
}

AGENT="${1:-}"
EXPLICIT=1
if [ -z "$AGENT" ]; then
  EXPLICIT=0
  AGENT=$(json_get agent_type)
fi
[ -z "$AGENT" ] && exit 0

if ! GLOBS=$(guard_globs "$AGENT"); then
  [ "$EXPLICIT" = 0 ] && exit 0
  echo "BLOCKED by agent-write-guard: no write scope is configured for agent '$AGENT' (edit guard_globs)." >&2
  exit 2
fi

FILE_PATH=$(json_get tool_input.file_path)
[ -z "$FILE_PATH" ] && FILE_PATH=$(json_get tool_input.notebook_path)
[ -z "$FILE_PATH" ] && FILE_PATH=$(json_get tool_input.path)
if [ -z "$FILE_PATH" ]; then
  echo "BLOCKED by agent-write-guard: no file path in the tool input for agent '$AGENT'." >&2
  exit 2
fi

P=$(norm_path "$FILE_PATH")
case "/$P/" in
  */../*)
    echo "BLOCKED by agent-write-guard: '$FILE_PATH' contains '..'; use a plain path." >&2
    exit 2 ;;
esac

REL="$P"
if [ -n "${CLAUDE_PROJECT_DIR:-}" ]; then
  ROOT=$(norm_path "$CLAUDE_PROJECT_DIR")
  ROOT="${ROOT%/}"
  shopt -s nocasematch
  if [[ "$P" == "$ROOT"/* ]]; then
    REL="${P:${#ROOT}+1}"
  fi
  shopt -u nocasematch
fi

[ "$ALLOW_OWN_MEMORY" = 1 ] && GLOBS="$GLOBS .claude/agent-memory/$AGENT/* */.claude/agent-memory/$AGENT/*"

EXCLUDES=$(guard_excludes "$AGENT")
shopt -s nocasematch
set -f
for g in $EXCLUDES; do
  # shellcheck disable=SC2053
  if [[ "$REL" == $g ]]; then
    set +f
    shopt -u nocasematch
    {
      echo "BLOCKED by agent-write-guard: $FILE_PATH belongs to another agent's folder ($g), not to '$AGENT'."
      guard_hint "$AGENT"
    } >&2
    exit 2
  fi
done
for g in $GLOBS; do
  # shellcheck disable=SC2053
  if [[ "$REL" == $g ]]; then
    exit 0
  fi
done
set +f
shopt -u nocasematch

{
  echo "BLOCKED by agent-write-guard: $FILE_PATH is outside the write scope of the '$AGENT' agent."
  echo "Allowed (relative to the project root):"
  set -f
  for g in $GLOBS; do echo "  $g"; done
  set +f
  guard_hint "$AGENT"
} >&2
exit 2
