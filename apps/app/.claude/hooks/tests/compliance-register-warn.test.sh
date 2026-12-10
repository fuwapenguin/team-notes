#!/usr/bin/env bash
# Exercises compliance-register-warn.sh (pre-push / CI reminder) against a sample register.
# Run: bash .claude/hooks/tests/compliance-register-warn.test.sh   (exits non-zero on any failure)

HOOK_SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/compliance-register-warn.sh"
# Known register path, whatever DOCS_DIR the install filled in.
HOOKDIR=$(mktemp -d); HOOK="$HOOKDIR/compliance-register-warn.sh"
sed 's|^REGISTER_REL=.*|REGISTER_REL="docs/compliance/compliance_register.md"|' "$HOOK_SRC" > "$HOOK"
FAILED=0
WORK=$(mktemp -d)
export CLAUDE_PROJECT_DIR="$WORK"
unset CI GITHUB_ACTIONS
# run outside any repo: the hook falls back to the git top level, which may hold a real register
cd "$WORK" || exit 1

ok() { if [ "$2" = 0 ]; then echo "  ok   $1"; else echo "  FAIL $1"; FAILED=1; fi; }

OUT=$(bash "$HOOK" 2>&1); RC=$?
ok "no register -> exit 0" "$RC"
[ -z "$OUT" ]; ok "no register -> silent" $?

mkdir -p "$WORK/docs/compliance"
cat > "$WORK/docs/compliance/compliance_register.md" <<'EOF'
# Register
| ID | Obligation | Status |
|----|------------|--------|
| COMP-001 | DPIA for the customer's booking data | NEEDS-LEGAL-REVIEW |
| **COMP-002** | Processor agreement with the **email** vendor | NEEDS-LEGAL-REVIEW |
| COMP-003 | Cookie banner | DONE |
| COMP-004 | Retention policy | DRAFTED |
EOF

OUT=$(bash "$HOOK" 2>&1); RC=$?
ok "open items -> still exit 0" "$RC"
printf '%s' "$OUT" | grep -q "2 item(s) awaiting legal review"; ok "counts only NEEDS-LEGAL-REVIEW rows" $?
printf '%s' "$OUT" | grep -q "COMP-001: DPIA for the customer's booking data"; ok "apostrophe survives (no xargs)" $?
printf '%s' "$OUT" | grep -q "COMP-002: Processor agreement with the email vendor"; ok "bold markers stripped" $?
! printf '%s' "$OUT" | grep -q "COMP-003"; ok "done rows not listed" $?
! printf '%s' "$OUT" | grep -q "::warning"; ok "no CI annotation locally" $?

OUT=$(GITHUB_ACTIONS=true bash "$HOOK" 2>&1); RC=$?
ok "CI -> exit 0" "$RC"
printf '%s' "$OUT" | grep -q "^::warning title=Compliance review pending::2 compliance item(s)"; ok "CI annotation emitted" $?

OUT=$(cd "$WORK" && CLAUDE_PROJECT_DIR= bash "$HOOK" 2>&1)
printf '%s' "$OUT" | grep -q "2 item(s)"; ok "falls back to cwd without CLAUDE_PROJECT_DIR" $?

sed -i.bak 's/NEEDS-LEGAL-REVIEW/DONE/' "$WORK/docs/compliance/compliance_register.md"
OUT=$(bash "$HOOK" 2>&1); RC=$?
ok "all done -> exit 0" "$RC"
[ -z "$OUT" ]; ok "all done -> silent" $?

# Unfilled DOCS_DIR (split so an install does not fill it): docs/ and doc/ are both tried.
L='{''{'
sed "s|^REGISTER_REL=.*|REGISTER_REL=\"${L}DOCS_DIR}}compliance/compliance_register.md\"|" "$HOOK_SRC" > "$HOOKDIR/raw.sh"
rm -rf "$WORK/docs"; mkdir -p "$WORK/doc/compliance"
printf '| ID | Obligation | Status |\n|---|---|---|\n| COMP-009 | DPA | NEEDS-LEGAL-REVIEW |\n' > "$WORK/doc/compliance/compliance_register.md"
OUT=$(bash "$HOOKDIR/raw.sh" 2>&1); RC=$?
ok "unfilled DOCS_DIR -> exit 0" "$RC"
printf '%s' "$OUT" | grep -q "COMP-009"; ok "unfilled DOCS_DIR -> doc/ register found" $?

# Absolute DOCS_DIR (docs in a sibling repo): the path is checked as is, not under the project.
EXT=$(mktemp -d); mkdir -p "$EXT/docs/compliance"
printf '| ID | Obligation | Status |\n|---|---|---|\n| COMP-077 | DPA | NEEDS-LEGAL-REVIEW |\n' > "$EXT/docs/compliance/compliance_register.md"
abs_case() { # $1 label, $2 absolute docs dir
  sed "s|^REGISTER_REL=.*|REGISTER_REL=\"$2compliance/compliance_register.md\"|" "$HOOK_SRC" > "$HOOKDIR/abs.sh"
  OUT=$(bash "$HOOKDIR/abs.sh" 2>&1); RC=$?
  ok "absolute DOCS_DIR ($1) -> exit 0" "$RC"
  printf '%s' "$OUT" | grep -q "COMP-077"; ok "absolute DOCS_DIR ($1) -> register found" $?
}
abs_case "leading /" "$EXT/docs/"
if command -v cygpath >/dev/null 2>&1; then
  abs_case "X:/" "$(cygpath -m "$EXT")/docs/"
  abs_case "X:\\" "$(cygpath -w "$EXT" | sed 's|\\|\\\\|g')\\\\docs/"
fi
sed "s|^REGISTER_REL=.*|REGISTER_REL=\"$EXT/missing/compliance/compliance_register.md\"|" "$HOOK_SRC" > "$HOOKDIR/abs.sh"
OUT=$(bash "$HOOKDIR/abs.sh" 2>&1); RC=$?
ok "absolute DOCS_DIR missing -> exit 0" "$RC"
[ -z "$OUT" ]; ok "absolute DOCS_DIR missing -> silent (no project fallback)" $?

rm -rf "$WORK" "$HOOKDIR" "$EXT"
exit $FAILED
