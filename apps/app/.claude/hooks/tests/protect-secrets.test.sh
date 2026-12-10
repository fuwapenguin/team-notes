#!/usr/bin/env bash
# Tests for protect-secrets.sh: feeds real PreToolUse JSON, asserts exit codes.
# Runs against the master with every stack block present.
#   bash protect-secrets.test.sh          (or HOOK=/path/to/copy bash ...)
# Runs every case through each JSON parser present (jq, node, python, awk).
set -u
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
HOOK="${HOOK:-$HERE/../protect-secrets.sh}"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
export CLAUDE_PROJECT_DIR="$TMP"; mkdir -p "$TMP/.claude"
PASS=0; FAIL=0

PARSERS="awk"
command -v jq >/dev/null 2>&1 && PARSERS="$PARSERS jq"
command -v node >/dev/null 2>&1 && PARSERS="$PARSERS node"
{ python3 -c '' 2>/dev/null || python -c '' 2>/dev/null; } && PARSERS="$PARSERS python"

jstr() { local s="$1"; s=${s//\\/\\\\}; s=${s//\"/\\\"}; s=${s//$'\n'/\\n}; s=${s//$'\t'/\\t}; printf '"%s"' "$s"; }
edit() { printf '{"session_id":"t","hook_event_name":"PreToolUse","tool_name":"Edit","tool_input":{"file_path":%s,"old_string":"a \\"x\\"","new_string":"b"}}' "$(jstr "$1")"; }
write() { printf '{"session_id":"t","hook_event_name":"PreToolUse","tool_name":"Write","tool_input":{"file_path":%s,"content":"API_KEY=\\"x\\"\\n\\"file_path\\": \\"/.env\\""}}' "$(jstr "$1")"; }

check() { # $1 expected, $2 json
  local p rc
  for p in ${ONLY:-$PARSERS}; do
    printf '%s' "$2" | HOOK_JSON_PARSER=$p bash "$HOOK" >/dev/null 2>&1; rc=$?
    if [ "$rc" = "$1" ]; then PASS=$((PASS + 1)); else FAIL=$((FAIL + 1)); echo "  FAIL [$p] got $rc want $1: $2"; fi
  done
}
run() { check "$1" "$(edit "$2")"; }

echo "parsers: $PARSERS"
echo "should BLOCK (2):"
for f in \
  ".env" "apps/api/.env.local" "/home/dev/app/.ENV" "config/app.env.dev" "app/.envrc" \
  'C:\work\app\android\key.properties' "android/app/upload-keystore.jks" "android/app/release.keystore" \
  "certs/server.pem" "certs/tls.key" "certs/client.p12" "ios/AuthKey_ABC.p8" "home/.ssh/id_rsa" "home/.ssh/id_ed25519.pub" \
  "secrets/db.txt" "config/.secrets/x" "deploy/.deploy-secrets" "values.enc.yaml" "deploy/kubeconfig" \
  "android/app/google-services.json" "ios/Runner/GoogleService-Info.plist" "ios/firebase_app_id_file.json" \
  ".firebaserc" "functions/.runtimeconfig.json" ".firebase/hosting.cache" "firebase-debug.log" \
  "functions/serviceAccount.json" "keys/my-service-account.json" "x-firebase-adminsdk-abc.json" \
  "credentials.json" "gcp/key.json" "gcp/deploy-key.json" "token.txt" ".mcp.json" "config/stripe_key.txt" \
  ".git/config" ".git/hooks/pre-commit" ".claude/settings.local.json" ".claude/audit.log" \
  ".claude/.allow-prod-action" ".claude/.allow-protected-edit" \
  "/srv/AI team/apps/backend/.env"
do run 2 "$f"; done
for f in "lib/firebase_options.dart" "lib/firebase_options_prod.dart" "pubspec.lock" "ios/Runner/Runner.entitlements" \
  "android/app/src/main/AndroidManifest.xml"
do run 2 "$f"; done
check 2 "$(write ".env.production")"
check 2 '{"tool_name":"Write","tool_input":{"path":"secrets/a.txt","content":"x"}}'

echo "should ALLOW (0):"
for f in \
  "lib/main.dart" "lib/environment.dart" "lib/keyboard.dart" "docs/monkey.json" ".env.example" \
  "google-services.json.sample" "README.md" "lib/services/api_key_service.dart" "build/app.js" \
  "functions/src/index.ts" "docs/secrets-policy.md" "lib/pubspec_helper.dart" "assets/keys.png"
do run 0 "$f"; done
check 0 "$(write "lib/new_file.dart")"
check 0 '{"tool_name":"Edit","tool_input":{}}'
check 0 'not json at all'
check 0 ''

echo "edge input (onFailure=block: any exit but 0/2 would block every edit):"
check 0 '   '
check 0 '[1,2,3]'
check 0 'null'
check 0 '{"tool_name":"Edit"}'
check 0 '{"tool_input":null}'
check 0 '{"tool_input":{"file_path":42}}'
check 0 '{"tool_input":{"file_path":["x"]}}'
check 0 '{"tool_input":{"file_path":"lib/a.dart'
check 0 "$(printf '{"tool_input":{"file_path":"lib/a.dart"}}\r\n')"
check 0 '{"tool_input":{"file_path":"d\u00f6cs/\u00e9.md"}}'
run 0 "/srv/my docs/sub folder/notes.md"
run 0 'C:\Program Files\app\lib\main.dart'
run 2 'C:\Program Files\x y\.env'
rc=$(bash "$HOOK" </dev/null >/dev/null 2>&1; echo $?)
[ "$rc" = 0 ] && PASS=$((PASS + 1)) || { FAIL=$((FAIL + 1)); echo "  FAIL got $rc want 0: stdin /dev/null"; }
rc=$(bash "$HOOK" <&- >/dev/null 2>&1; echo $?)
[ "$rc" = 0 ] && PASS=$((PASS + 1)) || { FAIL=$((FAIL + 1)); echo "  FAIL got $rc want 0: stdin closed"; }

echo "override files are ignored:"
touch "$TMP/.claude/.allow-protected-edit"
run 2 ".env"
[ -f "$TMP/.claude/.allow-protected-edit" ] && PASS=$((PASS + 1)) || { FAIL=$((FAIL + 1)); echo "  FAIL hook removed the override file"; }
rm -f "$TMP/.claude/.allow-protected-edit"

echo "permission modes (ask in the app, or block):"
with_mode() { printf '%s' "$2" | sed "s/^{/{\"permission_mode\":\"$1\",/"; }
valid_ask() {
  if command -v node >/dev/null 2>&1; then
    printf '%s' "$1" | node -e 'const h=JSON.parse(require("fs").readFileSync(0,"utf8")).hookSpecificOutput;if(h.hookEventName!=="PreToolUse"||h.permissionDecision!=="ask"||!h.permissionDecisionReason.includes("protect-secrets"))process.exit(1)'
  else
    local py
    for py in python3 python; do
      "$py" -c '' 2>/dev/null || continue
      printf '%s' "$1" | "$py" -c 'import json,sys; h=json.load(sys.stdin)["hookSpecificOutput"]; sys.exit(0 if h["hookEventName"]=="PreToolUse" and h["permissionDecision"]=="ask" and "protect-secrets" in h["permissionDecisionReason"] else 1)'
      return
    done
    echo "  FAIL no JSON validator (node or python) to check the ask output"; return 1
  fi
}
mode_case() { # $1 mode, $2 want rc, $3 want ask JSON (1/0), $4 path
  local p rc out ok
  for p in ${ONLY:-$PARSERS}; do
    out=$(with_mode "$1" "$(edit "$4")" | HOOK_JSON_PARSER=$p bash "$HOOK" 2>/dev/null); rc=$?
    ok=1; [ "$rc" = "$2" ] || ok=0
    if [ "$3" = 1 ]; then valid_ask "$out" || ok=0; else [ -z "$out" ] || ok=0; fi
    if [ "$ok" = 1 ]; then PASS=$((PASS + 1)); else FAIL=$((FAIL + 1)); echo "  FAIL [$p] mode=$1 got rc=$rc out=$out: $4"; fi
  done
}
for m in default acceptEdits plan; do
  mode_case "$m" 0 1 ".env"
  mode_case "$m" 0 1 'C:\a "b"\.claude\.allow-prod-action'
  mode_case "$m" 0 0 "lib/main.dart"
done
for m in bypassPermissions auto dontAsk manual ""; do
  mode_case "$m" 2 0 ".env"
  mode_case "$m" 0 0 "lib/main.dart"
done
OUT=$(edit ".env" | bash "$HOOK" 2>&1 >/dev/null)
case "$OUT" in *"no override"*) PASS=$((PASS + 1)) ;; *) FAIL=$((FAIL + 1)); echo "  FAIL block message lacks the no-override instruction" ;; esac
case "$OUT" in *"touch .claude"*) FAIL=$((FAIL + 1)); echo "  FAIL block message still tells Claude to create an override file" ;; *) PASS=$((PASS + 1)) ;; esac

echo "EXTRA_PROTECTED_FILES:"
runh() { # $1 expected, $2 hook copy, $3 path
  local p rc
  for p in $PARSERS; do
    edit "$3" | HOOK_JSON_PARSER=$p bash "$2" >/dev/null 2>&1; rc=$?
    if [ "$rc" = "$1" ]; then PASS=$((PASS + 1)); else FAIL=$((FAIL + 1)); echo "  FAIL [$p] got $rc want $1: $3 ($2)"; fi
  done
}
sed 's|^EXTRA_PROTECTED=.*|EXTRA_PROTECTED="Docs/Access.txt vault/ *.odd"|' "$HOOK" > "$TMP/extra.sh"
sed 's|^EXTRA_PROTECTED=.*|EXTRA_PROTECTED=""|' "$HOOK" > "$TMP/empty.sh"
# Built in two parts so an installer filling placeholders leaves it unfilled.
sed "s|^EXTRA_PROTECTED=.*|EXTRA_PROTECTED=\"{""{EXTRA_PROTECTED_FILES}""}\"|" "$HOOK" > "$TMP/unfilled.sh"
grep -q '^EXTRA_PROTECTED="Docs/Access.txt' "$TMP/extra.sh" && grep -q '^EXTRA_PROTECTED=""$' "$TMP/empty.sh" ||
  { FAIL=$((FAIL + 1)); echo "  FAIL could not set EXTRA_PROTECTED in $HOOK"; }
runh 2 "$TMP/extra.sh" "docs/access.txt"
runh 2 "$TMP/extra.sh" 'C:\work\app\DOCS\ACCESS.TXT'
runh 2 "$TMP/extra.sh" "tools/vault/notes.md"
runh 0 "$TMP/extra.sh" "docs/other.txt"
runh 0 "$TMP/extra.sh" "lib/a.odd"
runh 0 "$TMP/empty.sh" "docs/access.txt"
runh 0 "$TMP/empty.sh" "lib/main.dart"
runh 2 "$TMP/empty.sh" ".env"
runh 0 "$TMP/unfilled.sh" "docs/access.txt"
runh 2 "$TMP/unfilled.sh" ".env"

echo "protect-secrets: $PASS passed, $FAIL failed"
[ "$FAIL" = 0 ]
