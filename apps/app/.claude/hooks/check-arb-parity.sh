#!/usr/bin/env bash
# Stop hook: every ARB locale file must expose the same message keys as the
# template ARB. `flutter gen-l10n` does not fail on a missing key; it silently
# falls back to the template locale. Blocks (exit 2) on drift or invalid JSON.
# Reads arb-dir and template-arb-file from l10n.yaml (Flutter defaults otherwise).
set -u

INPUT=$(cat)

json_get() {
  if command -v node >/dev/null 2>&1; then
    node -e '
let v;
try { v = JSON.parse(require("fs").readFileSync(0, "utf8")); } catch (e) { process.exit(0); }
for (const k of process.argv[1].split(".")) v = v == null ? undefined : v[k];
if (v != null) process.stdout.write(String(v));
' "$1" <<< "$INPUT"
  elif command -v jq >/dev/null 2>&1; then
    jq -r ".$1 // empty" <<< "$INPUT" 2>/dev/null
  else
    printf '%s' "$INPUT" | tr -d '\r\n' \
      | sed -n -E 's/.*"'"${1##*.}"'"[[:space:]]*:[[:space:]]*("(([^"\\]|\\.)*)"|(true|false)).*/\2\4/p' \
      | sed -e 's/\\\\/\\/g'
  fi
}

[ "$(json_get stop_hook_active)" = "true" ] && exit 0

# Anchor to this repo via the hook's own location: in a multi-root session the
# CWD can belong to another project, which would compare the wrong ARB files.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT" || exit 0

yaml_value() {
  [ -f l10n.yaml ] || return 0
  sed -n -E "s/^$1:[[:space:]]*['\"]?([^'\"#]*[^'\"#[:space:]])['\"]?.*$/\1/p" l10n.yaml | head -n 1
}

ARB_DIR=$(yaml_value arb-dir)
TEMPLATE=$(yaml_value template-arb-file)
[ -n "$ARB_DIR" ] || ARB_DIR="lib/l10n"
[ -n "$TEMPLATE" ] || TEMPLATE="app_en.arb"
[ -f "$ARB_DIR/$TEMPLATE" ] || exit 0

# The Windows python.exe alias stub passes `command -v` but fails at runtime, so Node only.
command -v node >/dev/null 2>&1 || exit 0

OUT=$(node - "$ARB_DIR" "$TEMPLATE" <<'NODEEOF'
const fs = require('fs');
const path = require('path');
const [dir, template] = process.argv.slice(2);
const m = template.match(/^(.*?_)[a-z]{2,3}([_-][A-Za-z0-9]+)*\.arb$/);
const prefix = m ? m[1] : '';
const files = fs.readdirSync(dir).filter((f) => f.endsWith('.arb') && f.startsWith(prefix));
const keys = {};
const problems = [];
for (const f of files) {
  try {
    const d = JSON.parse(fs.readFileSync(path.join(dir, f), 'utf8'));
    keys[f] = new Set(Object.keys(d).filter((k) => !k.startsWith('@')));
  } catch (e) {
    problems.push(`${f}: not valid JSON (${e.message})`);
  }
}
const base = keys[template];
if (base) {
  for (const f of files) {
    if (f === template || !keys[f]) continue;
    const missing = [...base].filter((k) => !keys[f].has(k)).sort();
    const orphan = [...keys[f]].filter((k) => !base.has(k)).sort();
    if (missing.length) problems.push(`Missing in ${f} (falls back to ${template}):\n  ${missing.join('\n  ')}`);
    if (orphan.length) problems.push(`In ${f} but not in ${template}:\n  ${orphan.join('\n  ')}`);
  }
}
if (problems.length) {
  console.log(problems.join('\n'));
  process.exit(1);
}
NODEEOF
)
RC=$?

if [ "$RC" -ne 0 ]; then
  cat >&2 <<EOF
check-arb-parity: ARB files in $ARB_DIR are out of sync with $TEMPLATE.
Add each missing key to every locale file with a real translation, remove or
add orphans to the template, then run \`flutter gen-l10n\`.

$OUT
EOF
  exit 2
fi
exit 0
