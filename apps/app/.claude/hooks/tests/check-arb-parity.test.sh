#!/usr/bin/env bash
# Exercises check-arb-parity.sh with real Stop-hook JSON and real ARB files.
# Run: bash .claude/hooks/tests/check-arb-parity.test.sh   (exit 1 if any case fails)
set -u

HOOK_SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/check-arb-parity.sh"
WORK=$(mktemp -d "${HOOK_TEST_TMP:-${TMPDIR:-/tmp}}/check-arb-parity.XXXXXX")
trap 'rm -rf "$WORK"' EXIT
NODE_DIR=$(dirname "$(command -v node 2>/dev/null || echo /nonexistent/node)")
P="$WORK/p"
FAILED=0

reset() { # $1 = l10n.yaml content ("" = no l10n.yaml), $2 = arb dir
  rm -rf "$P"; mkdir -p "$P/.claude/hooks" "$P/$2"
  cp "$HOOK_SRC" "$P/.claude/hooks/"
  [ -n "$1" ] && printf '%s\n' "$1" > "$P/l10n.yaml"
  ARB="$P/$2"
}

arb() { # file, then key=value pairs
  local f="$1"; shift
  node -e '
const o = {"@@locale": process.argv[1].replace(/^.*_|\.arb$/g, "")};
for (const kv of process.argv.slice(2)) { const [k, v] = kv.split("="); o[k] = v; o["@" + k] = {description: "d"}; }
require("fs").writeFileSync(process.argv[1], JSON.stringify(o, null, 2));
' "$ARB/$f" "$@"
}

check() { # expected-exit label json [quiet|loud|-] [path] [cwd]
  local path="${5:-/usr/bin:/bin:$NODE_DIR}" cwd="${6:-$P}" rc ok=1
  (cd "$cwd" && printf '%s' "$3" | PATH="$path" "$BASH" "$P/.claude/hooks/check-arb-parity.sh" >"$WORK/out" 2>"$WORK/err")
  rc=$?
  [ "$rc" = "$1" ] || ok=0
  [ "${4:--}" = quiet ] && [ -s "$WORK/err" ] && ok=0
  [ "${4:--}" = loud ] && [ ! -s "$WORK/err" ] && ok=0
  if [ $ok = 1 ]; then echo "  ok   ($rc) $2"; else echo "  FAIL (got $rc, want $1 ${4:-}) $2"; sed 's/^/       | /' "$WORK/err" | head -8; FAILED=1; fi
}

STOP='{"session_id":"abc","hook_event_name":"Stop","stop_hook_active":false}'
REENTRY='{"session_id":"abc","hook_event_name":"Stop","stop_hook_active":true}'
YAML_EN='arb-dir: lib/localization
template-arb-file: app_en.arb
output-localization-file: app_localizations.dart'
YAML_NL="arb-dir: 'lib/localization' # quoted, with a comment
template-arb-file: \"app_nl.arb\""

echo "check-arb-parity:"
reset "$YAML_EN" lib/localization
arb app_en.arb hello=Hello bye=Bye
arb app_nl.arb hello=Hallo bye=Doei
check 0 "keys in sync: silent" "$STOP" quiet

arb app_nl.arb hello=Hallo
check 2 "key missing in a locale file blocks" "$STOP" loud
grep -q 'Missing in app_nl.arb' "$WORK/err" && grep -q '^  bye$' "$WORK/err" && echo "  ok   names the file and key" || { echo "  FAIL message"; FAILED=1; }
check 0 "stop_hook_active=true never re-runs" "$REENTRY" quiet
check 0 "no node: skipped" "$STOP" quiet "/usr/bin:/bin"
check 2 "CWD in another project still checks this repo" "$STOP" loud "" "$WORK"

arb app_nl.arb hello=Hallo bye=Doei extra=Extra
check 2 "orphan key (not in template) blocks" "$STOP" loud
grep -q 'In app_nl.arb but not in app_en.arb' "$WORK/err" && echo "  ok   orphan reported" || { echo "  FAIL orphan message"; FAILED=1; }

arb app_nl.arb hello=Hallo bye=Doei
arb app_de.arb hello=Hallo
check 2 "third locale is checked too" "$STOP" loud
grep -q 'Missing in app_de.arb' "$WORK/err" && echo "  ok   app_de.arb reported" || { echo "  FAIL de not reported"; FAILED=1; }
rm "$ARB/app_de.arb"

arb app_fr.arb hello=Bonjour bye=Salut
arb app_fr_CA.arb hello=Bonjour
check 2 "region locale (fr_CA) is checked too" "$STOP" loud
grep -q 'Missing in app_fr_CA.arb' "$WORK/err" && echo "  ok   app_fr_CA.arb reported" || { echo "  FAIL fr_CA not reported"; FAILED=1; }
rm "$ARB/app_fr.arb" "$ARB/app_fr_CA.arb"

printf '{"hello": "Hallo",\n' > "$ARB/app_nl.arb"
check 2 "invalid JSON blocks" "$STOP" loud
grep -q 'not valid JSON' "$WORK/err" && echo "  ok   parse error reported" || { echo "  FAIL parse message"; FAILED=1; }

reset "$YAML_NL" lib/localization
arb app_nl.arb hello=Hallo onlynl=Alleen
arb app_en.arb hello=Hello
check 2 "Dutch template from quoted l10n.yaml values" "$STOP" loud
grep -q 'Missing in app_en.arb (falls back to app_nl.arb)' "$WORK/err" && echo "  ok   template direction respected" || { echo "  FAIL direction"; FAILED=1; }

reset "" lib/l10n
arb app_en.arb a=A
arb app_nl.arb a=A
check 0 "no l10n.yaml: Flutter defaults lib/l10n + app_en.arb" "$STOP" quiet
arb app_nl.arb
check 2 "defaults still detect drift" "$STOP" loud

reset "" lib
check 0 "no ARB files at all: skipped" "$STOP" quiet

exit $FAILED
