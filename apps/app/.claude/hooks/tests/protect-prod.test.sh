#!/usr/bin/env bash
# Tests for protect-prod.sh: feeds real PreToolUse JSON, asserts exit codes.
# Self-contained: copies the hook and sets its config lines to known test values
# (PROD_PROJECT_IDS="acme-prod", PROTECTED_BRANCHES="<main branch> staging", FORCE_PUSH_GUARD="protected"),
# whatever the placeholders and config hold. An unfilled main branch counts as main.
#   HOOK=/path/to/protect-prod.sh bash protect-prod.test.sh
# Runs every case through each JSON parser present (jq, node, python, awk).
set -u
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
HOOK_FROM_ENV="${HOOK:-}"
HOOK_SRC="${HOOK:-$HERE/../protect-prod.sh}"
PROD="${TEST_PROD_ID:-acme-prod}"
MAIN_RAW="main"
case "$MAIN_RAW" in '{{'*) MAIN=main ;; *) MAIN=$(printf '%s' "$MAIN_RAW" | tr '[:upper:]' '[:lower:]') ;; esac
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
HOOK="$TMP/protect-prod.sh"
sed -e "s|^PROD_PROJECT_IDS=.*|PROD_PROJECT_IDS=\"$PROD\"|" \
    -e "s|^PROTECTED_BRANCHES=.*|PROTECTED_BRANCHES=\"$MAIN_RAW staging\"|" \
    -e 's|^FORCE_PUSH_GUARD=.*|FORCE_PUSH_GUARD="protected"|' "$HOOK_SRC" > "$HOOK"
grep -q "^PROD_PROJECT_IDS=\"$PROD\"\$" "$HOOK" && grep -qxF "PROTECTED_BRANCHES=\"$MAIN_RAW staging\"" "$HOOK" &&
  grep -q '^FORCE_PUSH_GUARD="protected"$' "$HOOK" ||
  { echo "protect-prod: could not set config lines in $HOOK_SRC"; exit 1; }
export CLAUDE_PROJECT_DIR="$TMP"; mkdir -p "$TMP/.claude"
export GIT_CEILING_DIRECTORIES="$(dirname "$TMP")"
PASS=0; FAIL=0

PARSERS="awk"
command -v jq >/dev/null 2>&1 && PARSERS="$PARSERS jq"
command -v node >/dev/null 2>&1 && PARSERS="$PARSERS node"
{ python3 -c '' 2>/dev/null || python -c '' 2>/dev/null; } && PARSERS="$PARSERS python"

jstr() { local s="$1"; s=${s//\\/\\\\}; s=${s//\"/\\\"}; s=${s//$'\n'/\\n}; s=${s//$'\r'/\\r}; s=${s//$'\t'/\\t}; s=${s//$'\001'/\\u0001}; printf '"%s"' "$s"; }
TOOL=Bash
payload() { printf '{"session_id":"t","cwd":"/x","hook_event_name":"PreToolUse","tool_name":"%s","tool_input":{"command":%s,"description":"test run"}}' "$TOOL" "$(jstr "$1")"; }

run() { # $1 expected exit, $2 command, $3 hook (optional). VERBOSE=1 prints every case.
  local p rc err hook="${3:-$HOOK}"
  for p in ${ONLY:-$PARSERS}; do
    err=$(payload "$2" | HOOK_JSON_PARSER=$p bash "$hook" 2>&1 >/dev/null); rc=$?
    [ -n "${VERBOSE:-}" ] && printf '  [%s] want %s got %s | %s | %s\n' "$p" "$1" "$rc" "$2" "${err%%$'\n'*}"
    if [ "$rc" = "$1" ]; then PASS=$((PASS + 1)); else FAIL=$((FAIL + 1)); echo "  FAIL [$p] got $rc want $1: $2"; fi
  done
}

echo "parsers: $PARSERS"
echo "should BLOCK (2):"
run 2 "node scripts/purge_unreferenced_media.js $PROD --apply"
run 2 "node scripts/purge_unreferenced_media.js $PROD"
run 2 "npm run purge -- $PROD"
run 2 "python tools/wipe.py --project $PROD"
run 2 "cd functions && node scripts/x.js $PROD --apply"
run 2 "firebase deploy --only firestore --project $PROD"
run 2 "firebase deploy --only hosting --project=other-production"
run 2 "gcloud storage ls --project $PROD"
run 2 "gcloud run services list --project=foo-prod"
run 2 "firebase firestore:delete --all-collections --project acme-dev"
run 2 "firebase firestore:import ./backup --project acme-dev"
run 2 "firebase functions:secrets:destroy API_KEY"
run 2 "firebase auth:import users.json --project $PROD"
run 2 "firebase hosting:channel:deploy live --project $PROD"
run 2 "firebase deploy --only functions"
run 2 "npx firebase-tools deploy --only hosting"
run 2 "cd functions && firebase deploy"
run 2 "firebase hosting:channel:deploy preview"
run 2 "npm run deploy:prod"
run 2 "npm run deploy:functions:prod"
run 2 "npm --prefix functions run deploy:prod"
run 2 "npm --prefix functions run deploy:functions:prod"
run 2 "cd functions && npm --silent run deploy:prod"
run 2 "pnpm -C functions deploy:prod"
run 2 "yarn --cwd functions deploy:production"
run 2 "npm run prod:deploy"
run 2 "npm run deploy -- --env=production"
run 2 "git push --force origin staging"
run 2 "git push -f origin HEAD:$MAIN"
run 2 "git push --force origin feature/x:refs/heads/$MAIN"
run 2 "git push -f origin $MAIN"
run 2 "git push origin +$MAIN"
run 2 "git push --force-with-lease"
run 2 "git push --force --all origin"
run 2 "git push --force --branches origin"
run 2 "git push --force --mirror origin"
run 2 "git push --mirror origin"
run 2 "git push --prune origin 'refs/heads/*:refs/heads/*'"
run 2 "git push origin '+refs/heads/*:refs/heads/*'"
run 2 "git push --force origin 'refs/heads/*:refs/heads/*'"
run 2 "git push -f origin :"
run 2 "git push origin --delete $MAIN"
run 2 "git push origin :$MAIN"
run 2 "git push origin :refs/heads/staging"
run 2 "git push -d origin staging"
run 2 "git push origin feature/x --delete staging"
run 2 "git push origin ':refs/heads/*'"
run 2 "git push --force -o ci.skip origin $MAIN"
run 2 "git push --force --push-option ci.skip origin staging"
run 2 "git push -fo ci.skip origin staging"
run 2 "git push -f --recurse-submodules no origin $MAIN"
run 2 "git push --force-w origin $MAIN"
run 2 "git push --forc origin staging"
run 2 "git push --del origin $MAIN"
run 2 "git push --mir origin"
run 2 "git push --force --al origin"
run 2 "git push --force --push-o ci.skip origin $MAIN"
run 2 "bash -c \"git push --force origin $MAIN\""
run 2 "sh -c 'git push -d origin staging'"
run 2 "/usr/bin/git push -f origin $MAIN"
run 2 "git.exe push -f origin $MAIN"
run 2 "git add a.txt && git commit -m \"wip\" && git push --force"
run 2 "git reset --hard HEAD~1"
run 2 "cat notes.txt && git reset --hard"
run 2 "git clean -fdx"
run 2 "git clean -f"
run 2 "rm -rf /home/dev/app/lib"
run 2 "rm -rf ~"
run 2 "rm -rf /"
run 2 "rm -r src"
run 2 "rm -rf build/../src"
run 2 "rm -rf build lib"
run 2 "rm -rf \"my dir\""
run 2 "cd app; rm -rf lib"
run 2 "find . -name tmp | xargs rm -rf"
run 2 "bash -c \"rm -rf /tmp/x\""
run 2 "echo start
rm -rf src"
run 2 "flutter build apk --release -t lib/main_prod.dart"
run 2 "flutter build ipa --release --flavor prod"
run 2 "dart pub publish"
run 2 "npm publish"
run 2 "semantic-release --no-dry-run"
run 2 "kubectl --context aks-app-prod apply -f deploy.yaml"
run 2 "kubectl delete pod web-1 --force --grace-period=0"
run 2 "helmfile -e prod apply"
run 2 "helm upgrade api ./chart -f values-prod.yaml"
run 2 "docker push registry.example.com/app:prod"
run 2 "psql -c \"DROP TABLE users\""
echo "should BLOCK (2): command word with a path, quotes or a Windows shim suffix"
run 2 "/c/Users/dev/AppData/Roaming/npm/firebase functions:list --project $PROD --json"
run 2 "C:/Users/dev/AppData/Roaming/npm/firebase.cmd functions:list --project $PROD"
run 2 "C:\\Users\\dev\\AppData\\Roaming\\npm\\firebase.cmd functions:list --project $PROD"
run 2 "./node_modules/.bin/firebase functions:list --project $PROD"
run 2 "gcloud.cmd storage ls --project $PROD"
run 2 "GCLOUD.CMD storage ls --project $PROD"
run 2 "gcloud.exe run services list --project=$PROD"
run 2 "firebase.ps1 functions:list --project $PROD"
run 2 "bq.bat ls --project_id=$PROD"
run 2 "\"C:/Program Files (x86)/Google/Cloud SDK/google-cloud-sdk/bin/gcloud.cmd\" storage ls --project $PROD"
run 2 "\"C:\\Program Files\\Google\\Cloud SDK\\bin\\gcloud.cmd\" storage ls --project $PROD"
run 2 "npx firebase-tools functions:list --project $PROD"
run 2 "npx -y firebase-tools@latest functions:list --project $PROD"
run 2 "npx.cmd firebase-tools@13.29.1 functions:list --project $PROD"
run 2 "firebase.cmd deploy --only functions --project $PROD"
run 2 "firebase.cmd deploy --only functions"
run 2 "/c/Users/dev/AppData/Roaming/npm/firebase deploy --only hosting"
run 2 "npx firebase-tools@latest deploy --only hosting"
run 2 "node tools/firebase-cli/node_modules/firebase-tools/lib/bin/firebase.js deploy"
run 2 "node tool/firebase-cli/node_modules/firebase-tools/lib/bin/firebase.js deploy -P prod"
run 2 "gcloud.cmd run services list --project=foo-prod"
run 2 "/usr/bin/node scripts/x.js $PROD"
run 2 "\"C:/Program Files/nodejs/node.exe\" scripts/x.js $PROD"
run 2 "cd functions && node.exe scripts/x.js $PROD"
run 2 "python.exe tools/wipe.py --project $PROD"
run 2 "\"C:/Program Files/Git/cmd/git.exe\" push --force origin $MAIN"
run 2 "C:\\Program Files\\Git\\cmd\\git.exe push -f origin staging"
run 2 "git.cmd reset --hard"
run 2 "/usr/bin/rm -rf src"
run 2 "rm.exe -rf src"
run 2 "\"C:/Program Files/Git/usr/bin/rm.exe\" -rf lib"
run 2 "C:/Program Files/nodejs/npm.cmd run deploy:prod"
run 2 "C:\\nodejs\\npm.cmd --prefix functions run deploy:prod"
run 2 "npm.cmd publish"
run 2 "/usr/local/bin/npm publish"
run 2 "kubectl.exe --context aks-app-prod apply -f d.yaml"
run 2 "/usr/local/bin/helm upgrade api ./chart -f values-prod.yaml"
run 2 "docker.exe push registry.example.com/app:prod"
run 2 "flutter.bat build apk --release -t lib/main_prod.dart"
run 2 "dart.bat pub publish"
run 2 "\"C:/x/firebase.cmd\" deploy --only hosting"
run 2 "bash -c \"node scripts/x.js $PROD\""
run 2 "GOOGLE_CLOUD_PROJECT=$PROD node scripts/x.js"
run 2 "env FOO=1 python tools/wipe.py $PROD"

echo "should ALLOW (0):"
run 0 "node tool/firebase-cli/node_modules/firebase-tools/lib/bin/firebase.js deploy --project acme-dev"
run 0 "node scripts/purge_unreferenced_media.js acme-dev --apply"
run 0 "node scripts/purge_unreferenced_media.js acme-staging --apply"
run 0 "git commit -m \"note about $PROD and node, never rm -rf / or git reset --hard\""
run 0 "echo node $PROD"
run 0 "echo \"firebase deploy --project $PROD\""
run 0 "grep -rn $PROD doc/"
run 0 "sed -i s/a/b/ doc/tech/x.md"
run 0 "./bin/mynode $PROD"
run 0 "node scripts/list_items.js"
run 0 "firebase deploy --only functions --project acme-dev"
run 0 "firebase deploy --only functions -P acme-dev"
run 2 "firebase deploy --only hosting -p dist"
run 2 "firebase deploy -P prod --only hosting"
run 2 "firebase deploy --only functions -P=production"
run 0 "firebase deploy --project=acme-staging --only hosting"
run 0 "firebase emulators:start"
run 0 "npm run deploy:dev"
run 0 "npm --prefix functions run deploy:dev"
run 0 "npm run deploy:dev -- --only functions:products"
run 0 "npm --prefix functions run lint"
run 0 "npm run build:prod"
run 0 "git push --force origin feature/x"
run 0 "git push --follow-tags origin $MAIN"
run 0 "git push --set-upstream origin feature/x"
run 0 "git push -f --recurse-submodules=check origin feature/x"
run 0 "git push -f --recurse-submodules no origin feature/x"
run 0 "bash -c \"git push --force origin feature/x\""
run 0 "git push --force-with-lease origin feature/x"
run 0 "git push origin +feature/x"
[ "$MAIN" = master ] || run 0 "git push --force origin master"
run 0 "git push --all origin"
run 0 "git push origin --delete feature/x"
run 0 "git push origin :feature/x"
run 0 "git push -d origin feature/x"
run 0 "git push -o ci.skip origin $MAIN"
run 0 "git push --force -o ci.skip origin feature/x"
run 0 "git push --force --push-option=ci.skip origin feature/x"
run 0 "git push --force -oci.skip origin feature/x"
run 0 "gcloud run services list --project acme-dev"
run 0 "git push origin feature/x"
run 0 "git push -u origin feature/x"
run 0 "git push --follow-tags"
run 0 "git status"
run 0 "git clean -n"
run 0 "git clean -fdn"
run 0 "git reset --soft HEAD~1"
run 0 "rm -rf build/"
run 0 "rm -rf node_modules .dart_tool coverage"
run 0 "cd app && rm -rf ios/Pods"
run 0 "rm notes.txt"
run 0 "git rm -r --cached generated/"
run 0 "npm publish --dry-run"
run 0 "dart pub publish --dry-run"
run 0 "flutter build apk --debug"
run 0 "ls -la"
run 0 ""
echo "should ALLOW (0): non-prod targets and words that merely contain a CLI name"
run 0 "firebase functions:list --project acme-dev"
run 0 "/c/Users/dev/AppData/Roaming/npm/firebase functions:list --project acme-dev --json"
run 0 "gcloud.cmd storage ls --project acme-staging"
run 0 "npx firebase-tools@latest functions:list --project acme-staging"
run 0 "firebase.cmd deploy --only functions --project acme-dev"
run 0 "\"C:/Program Files/nodejs/node.exe\" scripts/x.js acme-dev"
run 0 "cat my-firebase-notes.txt"
run 0 "ls my-firebase-notes.txt $PROD.md"
run 0 "cat firebase.json"
run 0 "grep -n $PROD firebase.json"
run 0 "grep firebase src"
run 0 "grep -rn gcloud docs/notes.md"
run 0 "ls ./mygcloud.cmd $PROD"
run 0 "git.exe rm -r --cached generated/"
run 0 "/usr/bin/git push --force origin feature/x"
run 0 "rm.exe -rf node_modules"
run 0 "npm.cmd run deploy:dev"
run 0 "npm.cmd publish --dry-run"
run 0 "flutter.bat build apk --debug"
run 0 "git commit -m \"fix(booking): never rm -rf / here\""
run 0 "rm -Force notes.txt"
echo "should ALLOW (0): read-only lookups naming firebase/deploy paths, a pinned CLI, continued lines"
run 0 "ls -d lib/constants/firebase lib/domain/firebase .github/workflows/deploy-web.yml"
run 0 "git diff -- lib/constants/firebase .github/workflows/deploy-web.yml"
run 0 "git log --oneline -- lib/domain/firebase .github/workflows/deploy-web.yml | head"
run 0 "git --no-pager show HEAD -- lib/firebase/deploy.md 2>/dev/null"
run 0 "find lib/domain/firebase -name '*deploy*'"
run 0 "cat lib/firebase/deploy-notes.md | grep -n x | wc -l"
run 0 "tool/firebase-cli/node_modules/.bin/firebase deploy --only hosting:bounce --project acme-dev"
run 0 "tool/firebase-cli/node_modules/.bin/firebase --version"
run 0 "ls tool/firebase-cli/node_modules/.bin"
run 0 "\"tool/firebase-cli/node_modules/.bin/firebase\" deploy --project \"acme-dev\""
run 0 "tool/firebase-cli/node_modules/.bin/firebase deploy \\
  --only hosting \\
  --project acme-dev"
echo "should BLOCK (2): continued lines and read-only commands that still run something"
run 2 "firebase \\
  deploy -P prod"
run 2 "tool/firebase-cli/node_modules/.bin/firebase \\
  deploy --only hosting \\
  -P prod"
run 2 "tool/firebase-cli/node_modules/.bin/firebase deploy \\
  --only hosting"
run 2 "fire\\
base deploy --only hosting"
run 2 "ls C:\\\\Users\\\\
firebase deploy"
run 2 "ls lib/firebase; firebase deploy"
run 2 "git log -- lib/firebase && git reset --hard"
run 2 "find lib/firebase -exec firebase deploy \\;"
run 2 "find lib/firebase -e'x'ec firebase deploy \\;"
run 2 "find lib/firebase -delete -name deploy"
run 2 "find lib/firebase * firebase deploy"
run 2 "find . -name x -exec firebase deploy \\;"
run 2 "git log --output=x lib/firebase deploy"
run 2 "git -c core.pager=sh log lib/firebase deploy"
run 2 "rg --pre=sh x lib/firebase deploy"
run 2 "ls lib/firebase > .git/hooks/x deploy"
run 2 "ls \$(firebase deploy)"
run 2 "ls \`firebase deploy\`"
run 2 "ls .claude/.allow-prod-action"
run 2 "echo firebase deploy | sh"
run 2 "git submodule foreach firebase deploy"
run 2 "FOO=1 firebase deploy"
run 2 "\"tool/firebase-cli/node_modules/.bin/firebase\" deploy"
run 2 "tool/firebase-cli/node_modules/.bin/firebase.cmd deploy --project production"
echo "should BLOCK (2): a backslash ending a comment, CRLF, look-alike quotes, glued redirects, find -delete"
run 2 "ls # x \\
firebase deploy --project $PROD"
run 2 "ls # x \\
rm -rf /"
run 2 "echo hi # \\
firebase deploy --project $PROD"
run 2 "git status # \\
rm -rf ~/x"
run 2 "git log --oneline # \\
git reset --hard"
run 2 "echo done # \\
git push --force origin $MAIN"
run 2 "ls 'x # \\
'; firebase deploy"
run 2 "ls x\\"$'\r'"
rm -rf /"
run 2 "find lib -maxdepth 0 ‘-exec’ firebase deploy --only hosting --project $PROD --% ;"
run 2 "ls x2>&1name lib/firebase deploy"
run 2 "find . -delete"
run 2 "find -delete"
run 2 "find src -name '*.orig' -delete"
run 2 "find build ../src -delete"
echo "should BLOCK (2): continuations next to here-strings, \$'...', here-docs, substitutions, CRs"
run 2 "no\\
de scripts/x.js $PROD <<< y"
run 2 "echo \$'\\''; no\\
de scripts/x.js $PROD"
run 2 "no\\"$'\r'"
de scripts/x.js $PROD"
run 2 "echo \"\$(echo ')')\" # \\
node scripts/x.js $PROD"
run 2 "ls \`echo '#'\` \\
; firebase deploy"
run 2 "cat <<'EOF'
x \\
EOF
no\\
de scripts/x.js $PROD"
run 2 "bash <<EOF
fire\\
base deploy --only hosting
EOF"
run 2 "echo '<<' # x \\
firebase deploy --project $PROD"
run 2 "echo \"a\\
b\"; fire\\
base deploy"
echo "should BLOCK (2): a # the joiner must not read as a comment, control characters"
run 2 "true \${x:- #}; no\\
de scripts/x.js $PROD"
run 2 "(( 1 #)); fire\\
base deploy --only hosting"
run 2 "true \${x:- #}; r\\
m -rf /"
run 2 ": \${x:-|#}; fire\\
base deploy --only hosting"
run 2 "for (( i=0; i<1; i++ #)); do no\\
de scripts/x.js $PROD; done"
run 2 "x=abc; echo \"\${x//'\"'/}\" ; fire\\
base deploy --only hosting # '"
run 2 "echo \$'\\001'"$'\001'"; no\\
de scripts/x.js $PROD"
run 2 "[[ a =~ ( #) ]]; fire\\
base deploy --only hosting"
run 2 "case x in x) fire\\
base deploy --only hosting;; esac"
echo "should BLOCK (2): find -delete inside (...) and \$(...), with -H/-L/-P"
run 2 "(find . -delete)"
run 2 "x=\$(find ~/proj -delete)"
run 2 "echo \$(find . -delete)"
run 2 "git log \$(find . -delete)"
run 2 "(cd ~/proj && find . -name '*.bak' -delete)"
run 2 "true && (cd src && find . -delete)"
run 2 "find -L src -name '*.tmp' -delete"
run 2 "find . \\( -name a -o -name b \\) -delete"
echo "should BLOCK (2): git settings that run commands, PowerShell gate on the read-only exit"
run 2 "git -c alias.z='!rm -rf ~/x' z"
run 2 "git -c core.pager='rm -rf ~/x' log"
run 2 "git --config-env=alias.z=EVIL z"
run 2 "git -C . -c diff.external=./x.sh diff"
run 2 "git -C * log lib/firebase deploy"
run 2 "echo \`
rm -rf ~/x
\`"
echo "should BLOCK (2): commit-message here-docs drop only for message commands"
run 2 "bash <<'EOF'
rm -rf ~/x
EOF"
run 2 "cat <<'EOF' | bash
find . -delete
EOF"
run 2 "\$(cat <<'EOF'
rm -rf ~/x
EOF
)"
run 2 "bash -c \"\$(cat <<'EOF'
rm -rf ~/x
EOF
)\""
run 2 "git commit -F - <<'EOF' | bash
rm -rf ~/x
EOF"
run 2 "git commit -m \"\$(cat <<'EOF' | bash
rm -rf ~/x
EOF
)\""
echo "should ALLOW (0): read-only and message text, find -delete in a build dir, continued lines"
run 0 "find build -name '*.tmp' -delete"
run 0 "find -L build -name '*.tmp' -delete"
run 0 "find build -delete ../src"
run 0 "find ./build \\( -name a -o -name b \\) -delete"
run 0 "echo 'a \\
b' # done"
run 0 "echo find . -delete; ls"
run 0 "git add x && git commit -m \"find . -delete is now blocked\""
run 0 "git -C app log --oneline -- lib/firebase deploy.yml 2> /dev/null"
run 0 "cat <<'EOF' | grep -c x
a \\
EOF"
run 0 "git commit -m \"\$(cat <<'EOF'
fix(hooks): block a find -delete rule bypass

- adds a \`find -delete\` rule; ran find build ../src -delete
- rm -rf / and firebase deploy --project $PROD stay blocked
EOF
)\""
run 0 "git add hooks/x.sh && git commit -F - <<'EOF'
ran find build ../src -delete and rm -rf ~/x by hand
EOF"
run 0 "gh pr create --title x --body \"\$(cat <<'EOF'
- git reset --hard is blocked
EOF
)\""
run 0 "git -c color.ui=never log --oneline"

echo "PowerShell tool: should BLOCK (2):"
TOOL=PowerShell
run 2 "Remove-Item -Recurse -Force lib"
run 2 "Remove-Item -Path lib -Recurse"
run 2 "Remove-Item -LiteralPath:lib -Recurse"
run 2 "Remove-Item build,lib -Recurse -Force"
run 2 "Remove-Item -Recurse -Force C:\\Users\\dev\\app\\lib"
run 2 "ri lib -r -fo"
run 2 "rm -r src"
run 2 "del -Recurse src"
run 2 "Get-ChildItem build | Remove-Item -Recurse -Force"
run 2 "Get-ChildItem | ForEach-Object { Remove-Item \$_ -Recurse -Force }"
run 2 "cmd /c rd /s /q lib"
run 2 "cmd /c \"rmdir /s /q lib\""
run 2 "& \"C:\\Users\\dev\\AppData\\Roaming\\npm\\firebase.cmd\" deploy --only hosting"
run 2 "& firebase.cmd deploy --only hosting --project $PROD"
run 2 "\$env:GCLOUD_PROJECT='$PROD'; firebase deploy --only hosting --project acme-dev"
run 2 "\$env:CI='1'; firebase deploy --only functions"
run 2 "Start-Process firebase -ArgumentList 'deploy','--only','hosting' -Wait"
run 2 "Start-Process firebase -ArgumentList 'deploy', '--project', 'foo-prod'"
run 2 "Start-Process -FilePath \"C:\\Program Files\\nodejs\\node.exe\" -ArgumentList 'scripts/x.js','$PROD'"
run 2 "& node scripts/x.js $PROD"
run 2 "cmd /c node scripts/x.js $PROD"
run 2 "Invoke-Expression \"firebase deploy --only hosting\""
run 2 "iex 'gcloud storage ls --project $PROD'"
run 2 "Get-ChildItem | ForEach-Object { node scripts/x.js $PROD }"
run 2 "git push --force origin $MAIN"
run 2 "git push --force origin staging; Write-Output done"
run 2 "Start-Process git -ArgumentList 'push','--force','origin','staging'"
run 2 "Start-Process git -ArgumentList 'reset','--hard'"
run 2 "Start-Process git -ArgumentList 'clean','-fdx' -NoNewWindow"
run 2 "& git.exe reset --hard"
run 2 "git clean -fdx"
run 2 "Write-Output (firebase deploy --only hosting --project $PROD)"
run 2 "echo (git reset --hard)"
run 2 "git commit -m \"fix(booking): never rm -rf / here\""
run 2 "npm run deploy:prod; Write-Output ok"
run 2 "Start-Process npm -ArgumentList 'run','deploy:prod'"
run 2 "firebase deploy \`
  --only hosting"
run 2 "gcloud.cmd run services list --project=foo-prod"
run 2 "ls (firebase deploy)"
run 2 "ls lib/firebase deploy.yml"
run 2 "Set-Location x"$'\r'"Remove-Item -Recurse -Force C:\\Users\\x"
run 2 "Write-Output x"$'\r'"Remove-Item -Recurse -Force C:\\Users\\x"
run 2 "firebase deploy \\
  --project acme-dev"

run 2 "find lib -maxdepth 0 ‘-exec’ firebase deploy --only hosting --project $PROD --% ;"

echo "PowerShell tool: should ALLOW (0):"
run 0 "Write-Output a"$'\r\n'"Write-Output b"
run 0 "Get-Content firebase.json"
run 0 "gc firebase.json"
run 0 "Select-String -Pattern firebase -Path docs/notes.md"
run 0 "Get-Content firebase.json | Select-String hosting"
run 0 "Get-ChildItem -Recurse lib | Select-String firebase"
run 0 "Select-String -Path docs/notes.md -Pattern $PROD"
run 0 "Write-Output 'firebase deploy --project $PROD'"
run 0 "Write-Host \"git reset --hard\""
run 0 "Remove-Item -Recurse -Force build"
run 0 "Remove-Item -Recurse -Force .\\build"
run 0 "Remove-Item build -Recurse -Force -ErrorAction SilentlyContinue"
run 0 "Remove-Item -Recurse -Force node_modules,.dart_tool -ea 0"
run 0 "Remove-Item -Path:coverage -Recurse:\$true"
run 0 "Remove-Item -Recurse lib -WhatIf"
run 0 "Remove-Item lib -Recurse:\$false"
run 0 "rm -Force notes.txt"
run 0 "Remove-Item notes.txt"
run 0 "cmd /c rd /s /q build"
run 0 "& firebase.cmd deploy --only hosting --project acme-dev"
run 0 "Start-Process firebase -ArgumentList 'deploy','--only','hosting','--project','acme-dev'"
run 0 "firebase deploy \`
  --project acme-dev --only hosting"
run 0 "& node scripts/x.js acme-dev"
run 0 "Start-Process node -ArgumentList 'scripts/x.js','acme-dev'"
run 0 "git push --force origin feature/x"
run 0 "Start-Process git -ArgumentList 'push','--force','origin','feature/x'"
run 0 "git commit -m \"fix(booking): read roster absences\""
run 0 "git status; git --no-pager diff --stat"
run 0 "git clean -fdn"
TOOL=Bash

echo "edge input (onFailure=block: any exit but 0/2 would block every command):"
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
raw 0 '{"tool_name":"Bash"}'
raw 0 '{"tool_input":null}'
raw 0 '{"tool_input":{"command":42}}'
raw 0 '{"tool_input":{"command":{"a":1}}}'
raw 0 "$(printf '{"tool_input":{"command":"ls\\r\\n"}}\r\n')"
raw 0 '{"tool_input":{"command":"echo \u00e9\u2603 caf\u00e9"}}'
raw 2 '{"tool_input":{"command":"rm -rf /'
run 0 "ls '$TMP/my dir/sub folder'"
run 0 'dir "C:\Program Files\app"'
run 2 "rm -rf '$TMP/my dir'"
rc=$(bash "$HOOK" </dev/null >/dev/null 2>&1; echo $?)
[ "$rc" = 0 ] && PASS=$((PASS + 1)) || { FAIL=$((FAIL + 1)); echo "  FAIL got $rc want 0: stdin /dev/null"; }
rc=$(bash "$HOOK" <&- >/dev/null 2>&1; echo $?)
[ "$rc" = 0 ] && PASS=$((PASS + 1)) || { FAIL=$((FAIL + 1)); echo "  FAIL got $rc want 0: stdin closed"; }

echo "trigger words as data: each case runs with HEREDOC_SCRIPTS=0 (default) and =1:"
sed 's/^HEREDOC_SCRIPTS=[01]/HEREDOC_SCRIPTS=0/' "$HOOK" > "$TMP/scripts0.sh"
sed 's/^HEREDOC_SCRIPTS=[01]/HEREDOC_SCRIPTS=1/' "$HOOK" > "$TMP/scripts1.sh"
grep -q '^HEREDOC_SCRIPTS=0' "$TMP/scripts0.sh" && grep -q '^HEREDOC_SCRIPTS=1' "$TMP/scripts1.sh" &&
  PASS=$((PASS + 1)) || { FAIL=$((FAIL + 1)); echo "  FAIL could not set HEREDOC_SCRIPTS"; }
both() { run "$1" "$3" "$TMP/scripts0.sh"; run "$2" "$3" "$TMP/scripts1.sh"; }
echo "trigger words as data (quoted args of read-only tools, here-doc bodies): should ALLOW (0):"
both 0 0 'grep -n "firebase deploy\|--only" .github/workflows/*.yml'
both 0 0 "grep -n \"$PROD\|BLOCKED\|firebase deploy\" hooks/protect-prod.sh"
both 2 0 "gh pr view 12 --json body -q .body | python - <<'EOF'
import sys
body = sys.stdin.read()
print(body.replace('staging only', 'staging and $PROD'))
EOF"
both 2 0 "gh pr view 12 --json body -q .body | python3 - <<'EOF' > /tmp/body.md
print(open(0).read().replace('x', '$PROD'))
EOF"
both 0 0 "rg -n 'firebase deploy --project $PROD' docs"
both 0 0 "sed -n '/firebase deploy/,+3p' .github/workflows/deploy.yml"
both 0 0 "git log --oneline --grep 'firebase deploy' -5"
both 0 0 "git show HEAD~1 -- 'firebase.json' | grep -n \"$PROD\""
both 0 0 "gh run view 42 --log | grep -n 'firebase deploy'"
both 0 0 "cat <<'EOF' | grep -c deploy
firebase deploy --only hosting --project $PROD
EOF"
both 0 0 "head -5 \"notes $PROD.md\" && tail -3 'firebase deploy.log'"
both 2 0 "node - <<'EOF'
const s = 'gcloud storage ls --project $PROD';
console.log(s.length);
EOF"
both 2 0 "python3 - <<'EOF'
import sys, json
from re import sub
print(json.dumps({'project': sub('x', '$PROD', sys.argv[0])}))
EOF"
TOOL=PowerShell
both 0 0 'grep -n "firebase deploy" .github/workflows/deploy.yml'
TOOL=Bash
echo "trigger words as data: real commands still BLOCK (2):"
both 2 2 "((cat<<EOF))
firebase deploy --only hosting --project $PROD
EOF"
both 2 2 "cat \$[x<<EOF]
firebase deploy --only hosting
EOF"
both 2 2 "cat <<<'import os; os.system(\"firebase deploy --only hosting --project $PROD\")' | python - ; cat <<'E'
hi
E"
both 2 2 "cat - tools/wipe.py <<'EOF' | python -
import sys; sys.argv = ['wipe.py', '$PROD']
EOF"
both 2 2 "python - <<'EOF'
import pydoc
pydoc.pipepager('', 'firebase deploy --only hosting --project $PROD')
EOF"
both 2 2 "python - <<'EOF'
import mytool
mytool.run('$PROD')
EOF"
both 2 2 "node - <<'EOF'
process.argv[2] = '$PROD'; module.require('./scripts/x.js');
EOF"
both 2 2 "git log -1 --format='firebase deploy --only hosting' --output=.git/hooks/post-checkout"
both 2 2 'grep -n "firebase deploy" x.yml; firebase deploy --only hosting'
both 2 2 "grep -n \"$PROD\" x.yml && node scripts/x.js $PROD"
both 2 2 "grep -n 'x' x.yml && firebase deploy --only hosting --project $PROD"
both 2 2 "grep -n \"firebase deploy --project $PROD\" notes.sh | bash"
both 2 2 "grep -n \"\$(firebase deploy --project $PROD)\" x"
both 2 2 "grep -n 'firebase deploy' x | xargs -I{} sh -c '{}'"
both 2 2 "./grep 'firebase deploy --project $PROD'"
both 2 2 "/tmp/grep 'firebase deploy --only hosting'"
both 2 2 "sed -n '1e firebase deploy --only hosting' x"
both 2 2 "sed -n 's/a/firebase deploy --only hosting/e' x"
both 2 2 "sed -i 's/a/b/' x; firebase deploy --only hosting"
both 2 2 "grep \$'it\\'' x; firebase deploy --project $PROD; grep 'y' x"
both 2 2 "grep 'x' f # it's
firebase deploy --project $PROD 'x'"
both 2 2 "grep 'x' f && git push --force origin $MAIN"
both 2 2 "cat 'notes' | node scripts/x.js $PROD"
both 2 2 "gh pr view 12 | python - <<'EOF'
import subprocess
subprocess.run(['firebase', 'deploy', '--only', 'hosting'])
EOF"
both 2 2 "python - <<'EOF'
from google.cloud import firestore
firestore.Client(project='$PROD').collection('x').get()
EOF"
both 2 2 "python - <<'EOF'
from os import system as s
s('node scripts/x.js $PROD')
EOF"
both 2 2 "python - <<'EOF'
import sys, requests
requests.delete('https://firestore.googleapis.com/v1/projects/$PROD/databases')
EOF"
both 2 2 "node - <<'EOF'
require('child_process').execSync('node scripts/x.js $PROD');
EOF"
both 2 2 "python wipe.py <<'EOF'
$PROD
EOF"
both 2 2 "python - $PROD <<'EOF'
print(1)
EOF"
both 2 2 "GOOGLE_CLOUD_PROJECT=$PROD python - <<'EOF'
print(1)
EOF"
both 2 2 "python -c 'import sys; print(sys.stdin.read())' <<'EOF'
$PROD
EOF"
both 2 2 "python - <<'EOF'
print('$PROD')"
both 2 2 "bash <<'EOF'
firebase deploy --only hosting
EOF"
both 2 2 "cat <<'EOF' | bash
firebase deploy --only hosting
EOF"
both 2 2 "cat <<'EOF' |
firebase deploy --only hosting
EOF
bash"
both 2 2 "cat <<'EOF' > x.sh
firebase deploy --only hosting --project $PROD
EOF
./x.sh"
both 2 2 "cat <<'EOF' > .git/hooks/pre-commit
firebase deploy --only hosting --project $PROD
EOF
git commit -m x"
both 2 2 "psql <<'EOF'
DROP TABLE users;
EOF"
both 2 2 "node scripts/x.js $PROD <<'EOF'
hello
EOF"
both 2 2 "PATH=.:\$PATH grep 'firebase deploy --project $PROD' x"
both 2 2 "GIT_EXTERNAL_DIFF='firebase deploy --only hosting' git diff"
both 2 2 "sed -n 's/x/firebase deploy --only hosting/eg' f"
both 2 2 "sed -n -e '/x/p' -e '1e firebase deploy --only hosting' f"
both 2 2 "grep.cmd 'firebase deploy --only hosting' f"
both 2 2 "{ grep 'x' f; firebase deploy --only hosting; }"
both 2 2 "tr a-z a-z <<'EOF' | python -
print('$PROD')
EOF"
both 2 2 "base64 -d <<'EOF' | node -
c3Vi
EOF
echo node scripts/x.js $PROD"
TOOL=PowerShell
both 2 2 "ls | cat -Path { . 'firebase' 'deploy' '--only' 'hosting' }"
both 2 2 "grep 'x' f <# it's #> ; firebase deploy --project $PROD; grep 'y' f"
both 2 2 "grep ’x' ; firebase deploy --project $PROD ; grep 'y' f"
both 2 2 "grep 'x' f; & firebase.cmd deploy --only hosting"
TOOL=Bash
sed 's/^STRICT_PROD_MENTION=0/STRICT_PROD_MENTION=1/' "$HOOK" > "$TMP/strict-data.sh"
run 2 "grep -n \"$PROD\|x\" docs/notes.md" "$TMP/strict-data.sh"

echo "override files are ignored, and naming one is blocked:"
touch "$TMP/.claude/.allow-prod-action"
run 2 "git reset --hard"
[ -f "$TMP/.claude/.allow-prod-action" ] && PASS=$((PASS + 1)) || { FAIL=$((FAIL + 1)); echo "  FAIL hook removed the override file"; }
rm -f "$TMP/.claude/.allow-prod-action"
run 2 "touch .claude/.allow-prod-action"
run 2 "echo > .claude/.allow-prod-action"
run 2 'New-Item -ItemType File .claude\.allow-protected-edit'
run 2 "touch .claude/.al''low-engine-action"
run 2 "cp x .CLAUDE/.ALLOW-PROD-ACTION"
run 2 "git commit -m \"remove .allow-prod-action\""
run 2 'touch .claude/.al\low-prod-action'
run 2 "touch .claude/.{allow,x}-prod-action"
run 2 'type nul > .claude\.allow-untested-code'
run 0 "grep -rn config.allow-list src"
OUT=$(payload "git push --force origin $MAIN; touch .claude/.allow-prod-action" | bash "$HOOK" 2>&1 >/dev/null)
case "$OUT" in *"BLOCKED by protect-prod: git push --force to $MAIN"*) PASS=$((PASS + 1)) ;; *) FAIL=$((FAIL + 1)); echo "  FAIL override-file reason hid the force push: $OUT" ;; esac
run 0 "npm version patch --allow-same-version"

echo "permission modes (ask in the app, or block):"
with_mode() { printf '%s' "$2" | sed "s/^{/{\"permission_mode\":\"$1\",/"; }
valid_ask() {
  if command -v node >/dev/null 2>&1; then
    printf '%s' "$1" | node -e 'const h=JSON.parse(require("fs").readFileSync(0,"utf8")).hookSpecificOutput;if(h.hookEventName!=="PreToolUse"||h.permissionDecision!=="ask"||!h.permissionDecisionReason.includes("protect-prod"))process.exit(1)'
  else
    local py
    for py in python3 python; do
      "$py" -c '' 2>/dev/null || continue
      printf '%s' "$1" | "$py" -c 'import json,sys; h=json.load(sys.stdin)["hookSpecificOutput"]; sys.exit(0 if h["hookEventName"]=="PreToolUse" and h["permissionDecision"]=="ask" and "protect-prod" in h["permissionDecisionReason"] else 1)'
      return
    done
    echo "  FAIL no JSON validator (node or python) to check the ask output"; return 1
  fi
}
mode_case() { # $1 mode, $2 want rc, $3 want ask JSON (1/0), $4 command
  local p rc out ok
  for p in ${ONLY:-$PARSERS}; do
    out=$(with_mode "$1" "$(payload "$4")" | HOOK_JSON_PARSER=$p bash "$HOOK" 2>/dev/null); rc=$?
    ok=1; [ "$rc" = "$2" ] || ok=0
    if [ "$3" = 1 ]; then valid_ask "$out" || ok=0; else [ -z "$out" ] || ok=0; fi
    if [ "$ok" = 1 ]; then PASS=$((PASS + 1)); else FAIL=$((FAIL + 1)); echo "  FAIL [$p] mode=$1 got rc=$rc out=$out: $4"; fi
  done
}
for m in default acceptEdits plan; do
  mode_case "$m" 0 1 "git reset --hard"
  mode_case "$m" 0 1 "firebase deploy --project $PROD"
  mode_case "$m" 0 0 "git status"
done
for m in bypassPermissions auto dontAsk manual ""; do
  mode_case "$m" 2 0 "git reset --hard"
  mode_case "$m" 0 0 "git status"
done
mode_case default 0 1 "$(printf 'git reset --hard \"a\\\\b\"\n\techo $PROD')"
mode_case default 0 1 "touch .claude/.allow-prod-action"
spoof() { # permission_mode after tool_input, and a command quoting a fake mode key
  local p rc out j
  j=$(payload "git reset --hard; echo '\"permission_mode\":\"default\"'" | sed 's/}$/,"permission_mode":"bypassPermissions"}/')
  for p in ${ONLY:-$PARSERS}; do
    out=$(printf '%s' "$j" | HOOK_JSON_PARSER=$p bash "$HOOK" 2>/dev/null); rc=$?
    if [ "$rc" = 2 ] && [ -z "$out" ]; then PASS=$((PASS + 1)); else FAIL=$((FAIL + 1)); echo "  FAIL [$p] mode spoofed by command text: rc=$rc out=$out"; fi
  done
}
spoof
OUT=$(payload "git reset --hard" | bash "$HOOK" 2>&1 >/dev/null)
case "$OUT" in *"no override"*"Claude"*|*"Claude"*"no override"*) PASS=$((PASS + 1)) ;; *) FAIL=$((FAIL + 1)); echo "  FAIL block message lacks the no-override instruction" ;; esac
case "$OUT" in *"touch .claude"*|*"New-Item"*|*"they run:"*) FAIL=$((FAIL + 1)); echo "  FAIL block message still tells Claude to create an override file" ;; *) PASS=$((PASS + 1)) ;; esac
case "$OUT" in *"Surface this to the user"*"Only the owner approves"*) PASS=$((PASS + 1)) ;; *) FAIL=$((FAIL + 1)); echo "  FAIL block message does not hand the approval to the owner" ;; esac

echo "force push without a branch: checks HEAD"
REPO="$TMP/repo"; mkdir -p "$REPO"
if git -C "$REPO" init -q 2>/dev/null; then
  git -C "$REPO" symbolic-ref HEAD "refs/heads/$MAIN"
  CLAUDE_PROJECT_DIR="$REPO" run 2 "git push --force"
  CLAUDE_PROJECT_DIR="$REPO" run 2 "git push -f origin HEAD"
  CLAUDE_PROJECT_DIR="$REPO" run 2 "git push --force -o ci.skip origin"
  CLAUDE_PROJECT_DIR="$REPO" run 2 "git push --force --push-option ci.skip origin"
  CLAUDE_PROJECT_DIR="$REPO" run 2 "git push --force --push-option=ci.skip origin"
  CLAUDE_PROJECT_DIR="$REPO" run 2 "git push -f -o ci.skip origin"
  CLAUDE_PROJECT_DIR="$REPO" run 2 "git push --force --all origin"
  git -C "$REPO" symbolic-ref HEAD refs/heads/feature/x
  CLAUDE_PROJECT_DIR="$REPO" run 0 "git push --force"
  CLAUDE_PROJECT_DIR="$REPO" run 0 "git push --force-with-lease origin HEAD"
  CLAUDE_PROJECT_DIR="$REPO" run 0 "git push --force -o ci.skip origin"
  CLAUDE_PROJECT_DIR="$REPO" run 2 "git push --force --all origin"
  git -C "$REPO" symbolic-ref HEAD refs/heads/staging
  CLAUDE_PROJECT_DIR="$REPO" run 2 "git push --force-with-lease origin"
else
  echo "  (git not available: skipped)"
fi

echo "config switches:"
# Library master only (placeholder still unfilled; built in two parts so an installer leaves it): repos may tune these.
if [ -z "${HOOK_FROM_ENV:-}" ] && grep -q '^PROD_PROJECT_IDS="{''{PROD_PROJECT_IDS}''}"' "$HOOK_SRC"; then
  grep -q '^PROTECTED_BRANCHES="{''{MAIN_BRANCH}''} staging" ' "$HOOK_SRC" && grep -q '^FORCE_PUSH_GUARD="protected" ' "$HOOK_SRC" &&
    PASS=$((PASS + 1)) || { FAIL=$((FAIL + 1)); echo "  FAIL library default is not: force-push guard on the main branch + staging"; }
fi
sed "s|^PROTECTED_BRANCHES=.*|PROTECTED_BRANCHES=\"{""{MAIN_BRANCH}""} staging\"|" "$HOOK" > "$TMP/unfilled.sh"
run 2 "git push --force origin main" "$TMP/unfilled.sh"
run 2 "git push origin --delete main" "$TMP/unfilled.sh"
run 0 "git push --force origin master" "$TMP/unfilled.sh"
sed 's/^FORCE_PUSH_GUARD=.*/FORCE_PUSH_GUARD="all"/' "$HOOK" > "$TMP/all.sh"
run 2 "git push --force origin feature/x" "$TMP/all.sh"
run 2 "git push origin +feature/x" "$TMP/all.sh"
sed 's/^STRICT_PROD_MENTION=0/STRICT_PROD_MENTION=1/' "$HOOK" > "$TMP/strict.sh"
run 2 "grep -rn $PROD doc/" "$TMP/strict.sh"
run 0 "grep -rn acme-dev doc/" "$TMP/strict.sh"

echo "protect-prod: $PASS passed, $FAIL failed"
[ "$FAIL" = 0 ]
