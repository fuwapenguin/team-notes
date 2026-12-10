#!/usr/bin/env bash
# SessionStart, WARN ONLY: tells Claude (plain stdout = context) about setup problems:
#   - leftover single-use skip files (.claude/.allow-*), and old protect-* override files,
#   - skills whose metadata.verified + review-every has passed, and unfilled shell skills,
#   - a generated agent mirror (.agents/) older than its .claude/ sources.
# Prints nothing when all is well.

# ---- config ---------------------------------------------------------------
SENTINEL_GLOB=".claude/.allow-*"
SKILLS_DIR=".claude/skills"
MIRROR_STAMP=".agents/.mirror-stamp"
MIRROR_SOURCES=".claude/agents .claude/skills .claude/commands .claude/rules AGENTS.md GEMINI.md CLAUDE.md"
MIRROR_SYNC="powershell -NoProfile -ExecutionPolicy Bypass -File .claude/skills/agent-mirror/scripts/sync_mirror.ps1"
MAX_LIST=8
# ---------------------------------------------------------------------------

[ -t 0 ] || cat >/dev/null 2>&1
cd "${CLAUDE_PROJECT_DIR:-.}" 2>/dev/null || exit 0

OUT=""
say() { OUT="${OUT}$1
"; }

now=$(date +%s)
mtime() { stat -c %Y "$1" 2>/dev/null || stat -f %m "$1" 2>/dev/null; }
epoch_of() { date -d "$1" +%s 2>/dev/null || date -j -f %Y-%m-%d "$1" +%s 2>/dev/null; }

# 1. Skip files are single-use; one that survives to a new session was armed and never consumed.
#    protect-* hooks ask the user since 2026-11-21; their old override files only matter to an older install.
for s in $SENTINEL_GLOB; do
  [ -e "$s" ] || continue
  m=$(mtime "$s"); age=""
  [ -n "$m" ] && age=" (created $(( (now - m) / 3600 ))h ago)"
  case "${s##*/}" in
    .allow-prod-action|.allow-protected-edit|.allow-engine-action|.allow-prod-op)
      say "- Old override file $s exists$age. Current protect-* hooks ignore it; an older install lets the next matching command through. Tell the user to delete it by hand (and re-install the kit if a hook still reads it). Do not delete or edit it yourself." ;;
    *)
      say "- Skip file $s is still armed$age: the next matching check passes. Tell the user; they remove it unless they armed it for this session. Do not delete or edit it yourself." ;;
  esac
done

# 2. Skill freshness: metadata.verified + metadata.review-every (e.g. 90d) in SKILL.md frontmatter.
meta() { # $1 file, $2 key: value of an indented `key: "..."` line inside the frontmatter
  awk -v k="$2" '{ sub(/\r$/, "") } NR==1 && $0!="---" {exit} NR>1 && $0=="---" {exit}
    $0 ~ "^[ \t]+" k ":" { sub("^[ \t]+" k ":[ \t]*", ""); gsub(/^"|"$/, ""); print; exit }' "$1" 2>/dev/null | tr -d '\r'
}
expired=""; shells=0; n_exp=0
if [ -d "$SKILLS_DIR" ]; then
  for f in "$SKILLS_DIR"/*/SKILL.md; do
    [ -f "$f" ] || continue
    name=$(basename "$(dirname "$f")")
    [ "$(meta "$f" status)" = "shell" ] && { shells=$((shells + 1)); continue; }
    v=$(meta "$f" verified); e=$(meta "$f" review-every)
    [ -n "$v" ] && [ -n "$e" ] || continue
    days="${e%d}"
    case "$days" in ''|*[!0-9]*) continue ;; esac
    t=$(epoch_of "$v") || continue
    [ -n "$t" ] || continue
    if [ $(( t + days * 86400 )) -lt "$now" ]; then
      n_exp=$((n_exp + 1))
      [ "$n_exp" -le "$MAX_LIST" ] && expired="$expired $name($v)"
    fi
  done
fi
if [ "$n_exp" -gt 0 ]; then
  more=""; [ "$n_exp" -gt "$MAX_LIST" ] && more=" and $((n_exp - MAX_LIST)) more"
  say "- $n_exp skill(s) past their review date:$expired$more. Re-check their sources before relying on version, limit or policy facts in them."
fi
[ "$shells" -gt 0 ] && say "- $shells shell skill(s) hold structure only (metadata status: shell). Do not use them for legal answers; ask the compliance agent to check primary sources."

# 3. Mirror drift: any source newer than the stamp the sync script writes.
if [ -f "$MIRROR_STAMP" ]; then
  set -f; srcs=($MIRROR_SOURCES); set +f
  exist=()
  for s in "${srcs[@]}"; do [ -e "$s" ] && exist+=("$s"); done
  if [ "${#exist[@]}" -gt 0 ] && [ -n "$(find "${exist[@]}" -type f -newer "$MIRROR_STAMP" 2>/dev/null | head -1)" ]; then
    say "- The agent mirror may be stale (.claude/ changed after the last sync). Check: $MIRROR_SYNC -Check"
  fi
fi

[ -z "$OUT" ] && exit 0
printf 'setup-health:\n%s' "$OUT"
exit 0
