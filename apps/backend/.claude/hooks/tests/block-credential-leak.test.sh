#!/usr/bin/env bash
# Tests for block-credential-leak.sh: writes files, feeds real PostToolUse JSON,
# asserts exit codes. Self-contained: copies the hook and sets CREDENTIAL_FILES to
# "vault.txt", whatever the placeholder holds.
#   HOOK=/path/to/block-credential-leak.sh bash block-credential-leak.test.sh
# Runs every case through each JSON parser present (jq, node, python, awk).
set -u
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
HOOK_SRC="${HOOK:-$HERE/../block-credential-leak.sh}"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
HOOK="$TMP/block-credential-leak.sh"
sed 's|^CREDENTIAL_FILES=.*|CREDENTIAL_FILES="vault.txt"|' "$HOOK_SRC" > "$HOOK"
grep -q '^CREDENTIAL_FILES="vault.txt"$' "$HOOK" ||
  { echo "block-credential-leak: could not set CREDENTIAL_FILES in $HOOK_SRC"; exit 1; }
# Built in two parts so an installer filling placeholders leaves it unfilled.
UNFILLED='{''{CREDENTIAL_FILES}''}'
export CLAUDE_PROJECT_DIR="$TMP"; mkdir -p "$TMP/.claude" "$TMP/docs"
PASS=0; FAIL=0

PARSERS="awk"
command -v jq >/dev/null 2>&1 && PARSERS="$PARSERS jq"
command -v node >/dev/null 2>&1 && PARSERS="$PARSERS node"
{ python3 -c '' 2>/dev/null || python -c '' 2>/dev/null; } && PARSERS="$PARSERS python"

jstr() { local s="$1"; s=${s//\\/\\\\}; s=${s//\"/\\\"}; s=${s//$'\n'/\\n}; s=${s//$'\t'/\\t}; printf '"%s"' "$s"; }
post() { printf '{"session_id":"t","hook_event_name":"PostToolUse","tool_name":"Write","tool_input":{"file_path":%s,"content":"..."},"tool_response":{"success":true}}' "$(jstr "$1")"; }

run() { # $1 expected exit, $2 file path, $3 hook (optional)
  local p rc hook="${3:-$HOOK}"
  for p in ${ONLY:-$PARSERS}; do
    post "$2" | HOOK_JSON_PARSER=$p bash "$hook" >/dev/null 2>&1; rc=$?
    if [ "$rc" = "$1" ]; then PASS=$((PASS + 1)); else FAIL=$((FAIL + 1)); echo "  FAIL [$p] got $rc want $1: $2"; fi
  done
}

printf 'Portal: https://portal.example.com/login\r\nClient ID: demo-client-1234567\r\nPassword: p@ss.W0rd!x\r\nshort: abc\r\ntoken abcdefghijklmnopqrstuvwxyz012345\r\nProject: acme-dev\r\nBackend project: acme-backend-a1b2c\r\nProd project: acmeproduct\r\nAPI key: AIzaSyD-Example_Key1234567890abcd\r\nAuth domain: acme-dev.firebaseapp.com\r\nBucket: acme-dev.firebasestorage.app\r\nHosting: acme-backend-a1b2c.web.app\r\nLegacy bucket: acmeproduct.appspot.com\r\nOdd host: Xy_Secret9.firebaseapp.com\r\nWeb app: 1:1234567890:web:0a1b2c3d4e5f60718293a4\r\nAndroid app: 1:1234567890:android:fedcba9876543210fedcba\r\niOS app 1: 1:1234567890:ios:00aa11bb22cc33dd44ee55\r\nAndroid package: com.acme.my_app\r\niOS bundle: com.acme.myApp\r\nKeystore file: upload-keystore.jks\r\nCreated: 2024-05-01\r\n' > "$TMP/vault.txt"

printf 'const pw = "p@ss.W0rd!x";\n' > "$TMP/docs/a.ts"
printf 'id=demo-client-1234567\n' > "$TMP/docs/b.env"
printf 'key: abcdefghijklmnopqrstuvwxyz012345\n' > "$TMP/docs/c.md"
printf 'See https://portal.example.com/login for access.\n' > "$TMP/docs/d.md"
printf 'abc is a short word\n' > "$TMP/docs/e.md"
printf 'nothing here\n' > "$TMP/docs/f.md"
printf 'projectId: "acme-dev", other: "acme-backend-a1b2c"\n' > "$TMP/docs/h.dart"
printf 'firebase use acmeproduct\n' > "$TMP/docs/i.md"
printf 'apiKey: "AIzaSyD-Example_Key1234567890abcd"\n' > "$TMP/docs/j.dart"
printf 'authDomain: "acme-dev.firebaseapp.com", storageBucket: "acme-dev.firebasestorage.app",\nsite: "acme-backend-a1b2c.web.app", appId: "1:1234567890:web:0a1b2c3d4e5f60718293a4",\nandroid: "1:1234567890:android:fedcba9876543210fedcba"\n' > "$TMP/docs/k.dart"
printf 'storageBucket: "acmeproduct.appspot.com"\n' > "$TMP/docs/l.dart"
printf 'authDomain: "Xy_Secret9.firebaseapp.com"\n' > "$TMP/docs/m.dart"
mkdir -p "$TMP/AI team"; printf 'p@ss.W0rd!x\n' > "$TMP/AI team/g.md"

echo "parsers: $PARSERS"
echo "should BLOCK (2):"
run 2 "$TMP/docs/a.ts"
run 2 "$TMP/docs/b.env"
run 2 "$TMP/docs/c.md"
run 2 "$TMP/AI team/g.md"
run 2 "$TMP/docs/j.dart"
run 2 "$TMP/docs/i.md"
run 2 "$TMP/docs/l.dart"
run 2 "$TMP/docs/m.dart"
if command -v cygpath >/dev/null 2>&1; then run 2 "$(cygpath -w "$TMP/docs/a.ts")"; fi

echo "should ALLOW (0):"
run 0 "$TMP/docs/d.md"
run 0 "$TMP/docs/e.md"
run 0 "$TMP/docs/f.md"
run 0 "$TMP/vault.txt"
run 0 "$TMP/docs/missing.md"
run 0 "$TMP/docs/h.dart"
run 0 "$TMP/docs/k.dart"
printf 'iosAppId: "1:1234567890:ios:00aa11bb22cc33dd44ee55",\napplicationId "com.acme.my_app"\nbundle: com.acme.myApp\n' > "$TMP/docs/l.dart"
run 0 "$TMP/docs/l.dart"
printf 'storeFile: upload-keystore.jks\nfinal day = DateTime.parse("2024-05-01");\n' > "$TMP/docs/n.dart"
run 0 "$TMP/docs/n.dart"

echo "edge input (onFailure=block: any exit but 0/2 turns into a block):"
raw() { # $1 expected exit, $2 raw stdin
  local p rc
  for p in ${ONLY:-$PARSERS}; do
    printf '%s' "$2" | HOOK_JSON_PARSER=$p bash "$HOOK" >/dev/null 2>&1; rc=$?
    if [ "$rc" = "$1" ]; then PASS=$((PASS + 1)); else FAIL=$((FAIL + 1)); echo "  FAIL [$p] got $rc want $1: raw $2"; fi
  done
}
raw 0 ''
raw 0 '   '
raw 0 'not json at all'
raw 0 '[1,2,3]'
raw 0 'null'
raw 0 '{"tool_name":"Write"}'
raw 0 '{"tool_input":null}'
raw 0 '{"tool_input":{"file_path":42}}'
raw 0 '{"tool_input":{"file_path":["x"]}}'
raw 2 "{\"tool_input\":{\"file_path\":\"$TMP/docs/a.ts"
raw 0 "$(printf '{"tool_input":{"file_path":"%s"}}\r\n' "$TMP/docs/f.md")"
mkdir -p "$TMP/my docs/sub folder"; printf 'x p@ss.W0rd!x\n' > "$TMP/my docs/sub folder/a b.ts"
run 2 "$TMP/my docs/sub folder/a b.ts"
run 0 'C:\Program Files\nothing here\x.md'
rc=$(bash "$HOOK" </dev/null >/dev/null 2>&1; echo $?)
[ "$rc" = 0 ] && PASS=$((PASS + 1)) || { FAIL=$((FAIL + 1)); echo "  FAIL got $rc want 0: stdin /dev/null"; }
rc=$(bash "$HOOK" <&- >/dev/null 2>&1; echo $?)
[ "$rc" = 0 ] && PASS=$((PASS + 1)) || { FAIL=$((FAIL + 1)); echo "  FAIL got $rc want 0: stdin closed"; }

echo "project ids from PROD/DEV_PROJECT_IDS are public, not secrets:"
sed -e 's|^PROD_PROJECT_IDS=.*|PROD_PROJECT_IDS="acmeproduct, other-prod"|' \
    -e 's|^DEV_PROJECT_IDS=.*|DEV_PROJECT_IDS="acme-dev"|' "$HOOK" > "$TMP/ids.sh"
grep -q '^PROD_PROJECT_IDS="acmeproduct, other-prod"$' "$TMP/ids.sh" ||
  { echo "block-credential-leak: could not set PROD_PROJECT_IDS"; exit 1; }
run 0 "$TMP/docs/i.md" "$TMP/ids.sh"
run 0 "$TMP/docs/h.dart" "$TMP/ids.sh"
run 2 "$TMP/docs/j.dart" "$TMP/ids.sh"
run 2 "$TMP/docs/a.ts" "$TMP/ids.sh"
run 0 "$TMP/docs/k.dart" "$TMP/ids.sh"
run 0 "$TMP/docs/l.dart" "$TMP/ids.sh"
run 2 "$TMP/docs/m.dart" "$TMP/ids.sh"

echo "no vault configured / present:"
sed 's|^CREDENTIAL_FILES=.*|CREDENTIAL_FILES="nope.txt"|' "$HOOK" > "$TMP/novault.sh"
run 0 "$TMP/docs/a.ts" "$TMP/novault.sh"
sed "s|^CREDENTIAL_FILES=.*|CREDENTIAL_FILES=\"$UNFILLED\"|" "$HOOK" > "$TMP/unfilled.sh"
run 0 "$TMP/docs/a.ts" "$TMP/unfilled.sh"

echo "globs resolve against the project root, not the cwd:"
runin() { # $1 expected, $2 cwd, $3 file, $4 hook, $5 project dir ("" = unset)
  local p rc
  for p in $PARSERS; do
    rc=$(cd "$2" && post "$3" | if [ -n "$5" ]; then CLAUDE_PROJECT_DIR="$5" HOOK_JSON_PARSER=$p bash "$4"; \
         else env -u CLAUDE_PROJECT_DIR HOOK_JSON_PARSER=$p bash "$4"; fi >/dev/null 2>&1; echo $?)
    if [ "$rc" = "$1" ]; then PASS=$((PASS + 1)); else FAIL=$((FAIL + 1)); echo "  FAIL [$p] got $rc want $1: $3 (cwd $2)"; fi
  done
}
sed 's|^CREDENTIAL_FILES=.*|CREDENTIAL_FILES="vau*.txt nope*.json"|' "$HOOK" > "$TMP/glob.sh"
mkdir -p "$TMP/docs/sub"
runin 2 "$TMP/docs/sub" "$TMP/docs/a.ts" "$TMP/glob.sh" "$TMP"
runin 2 "$TMP" "$TMP/docs/a.ts" "$TMP/glob.sh" "$TMP"
runin 0 "$TMP/docs/sub" "$TMP/docs/f.md" "$TMP/glob.sh" "$TMP"
cp "$TMP/vault.txt" "$TMP/AI team/vault-2.txt"
runin 2 "$TMP/docs" "$TMP/AI team/g.md" "$TMP/glob.sh" "$TMP/AI team"
if git -C "$TMP" init -q 2>/dev/null; then
  runin 2 "$TMP/docs/sub" "$TMP/docs/a.ts" "$TMP/glob.sh" ""
  runin 2 "$TMP/docs/sub" "$TMP/docs/a.ts" "$HOOK" ""
else
  echo "  (git not available: skipped the git-toplevel fallback cases)"
fi

echo "block-credential-leak: $PASS passed, $FAIL failed"
[ "$FAIL" = 0 ]
