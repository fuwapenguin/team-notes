#!/usr/bin/env bash
# SessionStart hook: prints a short status digest; stdout becomes session context.
# On "compact" only the minimal block is printed so the re-inject stays small.
# Never blocks: always exits 0.

# ---- config ---------------------------------------------------------------
DIGEST_TITLE="Team Notes"
MAIN_BRANCH="main"
PROD_PROJECT_IDS="none"
SUBREPOS=""                      # multi-repo workspace: "app backend web"; empty = this repo only
GITHOOKS_DIR=".githooks"         # warn when it exists but core.hooksPath does not point to it
LAUNCH_CHECKLISTS="../../docs/development/production-checklist.md"   # space separated; unfilled = the defaults set below
PLAN_DIRS="../../docs/features"                # space separated; unfilled = the defaults set below
PROGRESS_FILE=""                 # e.g. docs/overviewPlan.md -> "done/total" checkboxes
PHASE_FILE="CLAUDE.md"
PHASE_PATTERN=""                 # e.g. '^> ### CURRENT PHASE:'
AUDIT_LOG=".claude/audit.log"
MONDAY_SYNC_CHECK=auto           # auto = on when .claude/hooks/monday-sync-warn.sh exists; 1 = on; 0 = off
MONDAY_STATE_FILE=".claude/.monday-sync-state"
MONDAY_STALE_DAYS=7
MONDAY_FIX_HINT="reconcile the boards per the monday-tracking skill"
DOCS_SYNC_CHECK=auto             # auto = on when .claude/commands/generate-docs.md exists (docs-flow kit); 1 = on; 0 = off
DOCS_STATE_FILE=".claude/.docs-sync-state"
DOCS_DRIFT_FILE=".claude/.docs-drift"   # cached checker result, first line "<tool>: <verdict> (...)"; never recomputed here
RESET_ON_START=""                # per-session scratch files to delete, e.g. ".claude/.this-turn-edits"
DIGEST_NOTES=""                  # extra lines shown every time (non-negotiables, key commands)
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

unfilled() { case "$1" in *'{{'*) return 0 ;; esac; [ -z "$1" ]; }
count_open() { grep -c '^[[:space:]]*- \[ \]' "$1" 2>/dev/null || true; }
mtime() { stat -c %Y "$1" 2>/dev/null || stat -f %m "$1" 2>/dev/null; }
day_of() { date -d "@$1" +%F 2>/dev/null || date -r "$1" +%F 2>/dev/null; }

unfilled "$DIGEST_TITLE" && DIGEST_TITLE=$(basename "${CLAUDE_PROJECT_DIR:-$PWD}")
unfilled "$MAIN_BRANCH" && MAIN_BRANCH="main"
unfilled "$PROD_PROJECT_IDS" && PROD_PROJECT_IDS=""
unfilled "$LAUNCH_CHECKLISTS" && LAUNCH_CHECKLISTS="docs/technical/MUSTDOBEFORELAUNCH.md doc/tech/MUSTDOBEFORELAUNCH.md"
unfilled "$PLAN_DIRS" && PLAN_DIRS="docs/features doc/features"

cd "${CLAUDE_PROJECT_DIR:-.}" 2>/dev/null || exit 0

if [ "$MONDAY_SYNC_CHECK" = auto ]; then
  [ -f .claude/hooks/monday-sync-warn.sh ] && MONDAY_SYNC_CHECK=1 || MONDAY_SYNC_CHECK=0
fi
if [ "$DOCS_SYNC_CHECK" = auto ]; then
  [ -f .claude/commands/generate-docs.md ] && DOCS_SYNC_CHECK=1 || DOCS_SYNC_CHECK=0
fi

SOURCE=$(json_get source)
SOURCE="${SOURCE:-startup}"

for f in $RESET_ON_START; do rm -f "$f" 2>/dev/null; done

repo_line() { # $1 = dir, $2 = label prefix
  local dir="$1" label="$2" branch dirty ab="" flag="" counts
  if ! git -C "$dir" rev-parse --git-dir >/dev/null 2>&1; then
    echo "${label}not a git repo"
    return
  fi
  branch=$(git -C "$dir" symbolic-ref --short HEAD 2>/dev/null || git -C "$dir" rev-parse --short HEAD 2>/dev/null || echo "unknown")
  dirty=$(git -C "$dir" status --porcelain 2>/dev/null | wc -l | tr -d ' ')
  if [ "$branch" != "$MAIN_BRANCH" ] && git -C "$dir" show-ref --verify --quiet "refs/heads/$MAIN_BRANCH" 2>/dev/null; then
    counts=$(git -C "$dir" rev-list --left-right --count "$MAIN_BRANCH...HEAD" 2>/dev/null)
    [ -n "$counts" ] && ab=" ahead=$(echo "$counts" | awk '{print $2}') behind=$(echo "$counts" | awk '{print $1}')"
  fi
  case "$branch" in prod*|production) flag=" [PROD BRANCH]" ;; esac
  echo "${label}branch $branch ($dirty uncommitted)$ab$flag"
  if [ -n "$GITHOOKS_DIR" ] && [ -d "$dir/$GITHOOKS_DIR" ] \
     && [ "$(git -C "$dir" config core.hooksPath 2>/dev/null)" != "$GITHOOKS_DIR" ]; then
    echo "${label}WARNING: git hooks in $GITHOOKS_DIR are NOT active. Run: git -C $dir config core.hooksPath $GITHOOKS_DIR"
  fi
}

echo "=== $DIGEST_TITLE session digest ==="
if [ -n "$SUBREPOS" ]; then
  for r in $SUBREPOS; do repo_line "$r" "$r: "; done
else
  repo_line "." "Git: "
fi

SENTINELS=$(ls -a .claude 2>/dev/null | grep '^\.allow-' | tr '\n' ' ')
[ -n "$SENTINELS" ] && echo "Skip/override files present (single-use; protect-* hooks no longer read theirs; the user removes them): $SENTINELS"
[ -n "$DIGEST_NOTES" ] && printf '%s\n' "$DIGEST_NOTES"

if [ "$SOURCE" = "compact" ]; then
  echo "=== (compact: minimal digest) ==="
  exit 0
fi

if [ -z "$SUBREPOS" ] && git rev-parse --git-dir >/dev/null 2>&1; then
  echo ""
  echo "Recent commits:"
  COMMITS=$(git log --oneline -5 2>/dev/null)
  printf '%s\n' "${COMMITS:-(no commits)}" | sed 's/^/  /'
fi

if [ -n "$PHASE_PATTERN" ] && [ -f "$PHASE_FILE" ]; then
  PHASE=$(grep -m1 -e "$PHASE_PATTERN" "$PHASE_FILE" 2>/dev/null | sed "s/$PHASE_PATTERN//; s/\`//g; s/^[[:space:]]*//")
  [ -n "$PHASE" ] && echo "Phase: $PHASE"
fi

if [ -n "$PROGRESS_FILE" ] && [ -f "$PROGRESS_FILE" ]; then
  TOTAL=$(grep -c '^[[:space:]]*- \[[ xX~]\]' "$PROGRESS_FILE" 2>/dev/null || true)
  DONE=$(grep -c '^[[:space:]]*- \[[xX]\]' "$PROGRESS_FILE" 2>/dev/null || true)
  echo "Progress ($PROGRESS_FILE): ${DONE:-0}/${TOTAL:-0} tasks done"
fi

for f in $LAUNCH_CHECKLISTS; do
  [ -f "$f" ] && echo "$f: $(count_open "$f") open items (hard launch gates)"
done

for d in $PLAN_DIRS; do
  [ -d "$d" ] || continue
  OPEN_PLANS=$(grep -rlE '^[[:space:]]*- \[( |~)\]' "$d" --include='*.md' 2>/dev/null | head -5)
  if [ -n "$OPEN_PLANS" ]; then
    echo "Plan trackers with unfinished phases ($d):"
    printf '%s\n' "$OPEN_PLANS" | sed 's/^/  /'
  fi
done

if [ -f ".firebaserc" ]; then
  HOOK_INPUT=$(cat .firebaserc 2>/dev/null)
  FB=$(json_get projects.default)
  FB_FLAG=""
  for id in $(printf '%s' "$PROD_PROJECT_IDS" | tr ',' ' '); do
    [ "$FB" = "$id" ] && FB_FLAG=" [PROD]"
  done
  echo "Firebase default project: ${FB:-unknown}$FB_FLAG"
fi

if [ -f ".fvmrc" ] || [ -f ".fvm/fvm_config.json" ]; then
  HOOK_INPUT=$(cat .fvmrc 2>/dev/null || cat .fvm/fvm_config.json 2>/dev/null)
  FVM=$(json_get flutter)
  [ -z "$FVM" ] && FVM=$(json_get flutterSdkVersion)
  echo "Flutter (FVM pin): ${FVM:-unknown}"
fi

if [ "$MONDAY_SYNC_CHECK" = 1 ]; then
  if [ -f "$MONDAY_STATE_FILE" ]; then
    EPOCH=$(mtime "$MONDAY_STATE_FILE")
    SYNC_LINE=$(head -1 "$MONDAY_STATE_FILE" 2>/dev/null)
    if [ -n "$EPOCH" ]; then
      AGE=$(( ( $(date +%s) - EPOCH ) / 86400 ))
      if [ "$AGE" -ge "$MONDAY_STALE_DAYS" ]; then
        echo "Monday: last synced $(day_of "$EPOCH") ($AGE days) - STALE, $MONDAY_FIX_HINT"
      else
        echo "Monday: last synced $(day_of "$EPOCH") ($AGE days) - $SYNC_LINE"
      fi
    fi
  else
    echo "Monday: never synced - $MONDAY_FIX_HINT"
  fi
fi

# Reads the checker's cached result only: running the checker here would slow every session start.
if [ "$DOCS_SYNC_CHECK" = 1 ]; then
  EPOCH=$( [ -f "$DOCS_STATE_FILE" ] && mtime "$DOCS_STATE_FILE")
  if [ -n "$EPOCH" ]; then
    DOCS_SYNCED="last synced $(day_of "$EPOCH") ($(( ( $(date +%s) - EPOCH ) / 86400 )) days)"
  elif [ -f "$DOCS_STATE_FILE" ]; then
    DOCS_SYNCED="synced (date unreadable)"
  else
    DOCS_SYNCED="never synced"
  fi
  if [ -f "$DOCS_DRIFT_FILE" ]; then
    # Only the known verdict shape reaches the session context; anything else in the file is not echoed.
    VERDICT=$(head -1 "$DOCS_DRIFT_FILE" 2>/dev/null | grep -oE '^[a-z_]+: [0-9]+ of [0-9]+ docs drifted, [0-9]+ folders unmapped, [0-9]+ map errors' | sed -E 's/^[a-z_]+: //')
    echo "Docs: $DOCS_SYNCED - ${VERDICT:-check result unreadable} (checked $(day_of "$(mtime "$DOCS_DRIFT_FILE")")); fix with /generate-docs"
  else
    echo "Docs: $DOCS_SYNCED - not checked yet; run /generate-docs"
  fi
fi

if [ -f "$AUDIT_LOG" ]; then
  HOOK_INPUT=$(tail -1 "$AUDIT_LOG" 2>/dev/null)
  LAST=$(json_get ts)
  [ -z "$LAST" ] && LAST=$(json_get timestamp)
  [ -z "$LAST" ] && LAST=$(printf '%s' "$HOOK_INPUT" | cut -f1 | cut -c1-40)
  echo "Audit log: $(wc -l < "$AUDIT_LOG" | tr -d ' ') entries, last ${LAST:-unknown}"
fi

echo "=== end digest ==="
exit 0
