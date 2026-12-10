#!/usr/bin/env bash
# NON-BLOCKING compliance reminder for the git pre-push hook and CI (not a Claude Code
# event hook). Lists register rows still awaiting legal review. Always exits 0:
# compliance flags, it never gates a push, merge or deploy.
# Wire in .githooks/pre-push:
#   bash "$(git rev-parse --show-toplevel)/.claude/hooks/compliance-register-warn.sh" || true

# ---- config ---------------------------------------------------------------
REGISTER_REL="../../docs/compliance/compliance_register.md"
ROW_ID_PREFIX="COMP-"
OPEN_STATUS="NEEDS-LEGAL-REVIEW"
# ---------------------------------------------------------------------------

case "$REGISTER_REL" in
  *'{{'*) CANDIDATES="docs/compliance/compliance_register.md doc/compliance/compliance_register.md" ;;
  *) CANDIDATES="$REGISTER_REL" ;;
esac
REGISTER=""
# An absolute DOCS_DIR (docs living in a sibling repo) is checked as is.
case "$REGISTER_REL" in
  /*|[A-Za-z]:/*|[A-Za-z]:\\*) [ -f "$REGISTER_REL" ] && REGISTER="$REGISTER_REL"; CANDIDATES="" ;;
esac
for base in "${CLAUDE_PROJECT_DIR:-}" "$(git rev-parse --show-toplevel 2>/dev/null)" "."; do
  for rel in $CANDIDATES; do
    [ -n "$base" ] && [ -f "$base/$rel" ] && { REGISTER="$base/$rel"; break 2; }
  done
done
[ -z "$REGISTER" ] && exit 0

OPEN=$(grep -E "^\|[[:space:]]*(\*\*)?${ROW_ID_PREFIX}" "$REGISTER" 2>/dev/null | grep -F "$OPEN_STATUS" || true)
[ -z "$OPEN" ] && exit 0

COUNT=$(printf '%s\n' "$OPEN" | grep -c .)

# sed instead of xargs: xargs aborts on an apostrophe in the text.
trim() { sed -e 's/\*\*//g' -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//'; }

echo ""
echo "-----------------------------------------------------------------------"
echo "  COMPLIANCE (non-blocking): $COUNT item(s) awaiting legal review"
echo "  before a PRODUCTION launch. This does NOT block this push/merge/deploy."
echo "-----------------------------------------------------------------------"
printf '%s\n' "$OPEN" | while IFS='|' read -r _ id obligation _rest; do
  echo "  - $(printf '%s' "$id" | trim): $(printf '%s' "$obligation" | trim | cut -c1-110)"
done
echo "  Review: $REGISTER_REL"
echo "-----------------------------------------------------------------------"
echo ""

if [ "${GITHUB_ACTIONS:-}" = "true" ] || [ "${CI:-}" = "true" ]; then
  echo "::warning title=Compliance review pending::$COUNT compliance item(s) await legal review before a prod launch (see $REGISTER_REL). Non-blocking."
fi

exit 0
