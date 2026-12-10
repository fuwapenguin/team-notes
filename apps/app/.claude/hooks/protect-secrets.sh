#!/usr/bin/env bash
# protect-secrets.sh
# PreToolUse(Edit|Write|MultiEdit): blocks edits to secrets, keys, signing
# material, Firebase/cloud config, lockfiles, git internals and local Claude files.
# No override the agent can grant itself: in Default, Accept-edits and Plan mode a match asks the
# user in the app (permissionDecision "ask"); in every other mode (bypass, auto, dontAsk) it blocks.
# Exit 2 = block (stderr is Claude's feedback). Exit 0 = allow, or JSON "ask" on stdout.
set -uo pipefail

# ---- config ----------------------------------------------------------------
# Extra project paths to protect: space separated, case-insensitive substring match; may be empty.
EXTRA_PROTECTED=""
case "$EXTRA_PROTECTED" in *'{{'*) EXTRA_PROTECTED="" ;; esac
# -----------------------------------------------------------------------------

INPUT=""
[ -t 0 ] || INPUT=$(cat)

# Reads a string at a dotted path from the hook JSON. jq, node, python, awk:
# first one present wins (HOOK_JSON_PARSER forces one, for tests).
json_get() {
  local p="$1" k="${1##*.}" out want="${HOOK_JSON_PARSER:-}"
  if { [ -z "$want" ] || [ "$want" = jq ]; } && command -v jq >/dev/null 2>&1 &&
     out=$(printf '%s' "$INPUT" | jq -r --arg p "$p" 'getpath($p|split(".")) | select(type=="string")' 2>/dev/null); then
    printf '%s' "$out" | tr -d '\r'; return 0
  fi
  if { [ -z "$want" ] || [ "$want" = node ]; } && command -v node >/dev/null 2>&1 &&
     out=$(printf '%s' "$INPUT" | node -e 'let v=JSON.parse(require("fs").readFileSync(0,"utf8"));for(const k of process.argv[1].split("."))v=v==null?undefined:v[k];if(typeof v==="string")process.stdout.write(v)' "$p" 2>/dev/null); then
    printf '%s' "$out"; return 0
  fi
  local py
  for py in python3 python; do
    if { [ -z "$want" ] || [ "$want" = python ]; } && command -v "$py" >/dev/null 2>&1 &&
       out=$(printf '%s' "$INPUT" | PYTHONIOENCODING=utf-8 "$py" -c '
import sys, json
v = json.loads(sys.stdin.buffer.read().decode("utf-8"))
for k in sys.argv[1].split("."):
    v = v.get(k) if isinstance(v, dict) else None
if isinstance(v, str):
    sys.stdout.write(v)
' "$p" 2>/dev/null); then
      printf '%s' "$out" | tr -d '\r'; return 0
    fi
  done
  printf '%s' "$INPUT" | awk -v key="$k" 'BEGIN { RS = "\001" } {
    if (!match($0, "\"" key "\"[ \t\r\n]*:[ \t\r\n]*\"")) exit
    i = RSTART + RLENGTH; out = ""
    while (i <= length($0)) {
      c = substr($0, i, 1)
      if (c == "\\") {
        n = substr($0, i + 1, 1)
        if (n == "n") out = out "\n"; else if (n == "t") out = out "\t"
        else if (n == "r") out = out "\r"; else if (n == "u") out = out "\\u"
        else out = out n
        i += 2; continue
      }
      if (c == "\"") break
      out = out c; i++
    }
    printf "%s", out
  }'
}

json_esc() {
  local s="$1"
  s=${s//\\/\\\\}; s=${s//\"/\\\"}; s=${s//$'\r'/\\r}; s=${s//$'\n'/\\n}; s=${s//$'\t'/\\t}
  printf '%s' "$s" | tr -d '\000-\037'
}
# $1 = prompt text for the user, $2 = block message for Claude. Never returns.
ask_or_block() {
  case "$(json_get permission_mode)" in
    default|acceptEdits|plan)
      printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"ask","permissionDecisionReason":"%s"}}\n' "$(json_esc "$1")"
      exit 0 ;;
  esac
  printf '%s\n' "$2" >&2
  exit 2
}

FILE_PATH=$(json_get tool_input.file_path)
[ -z "$FILE_PATH" ] && FILE_PATH=$(json_get tool_input.path)
[ -z "$FILE_PATH" ] && FILE_PATH="${1:-}"
[ -z "$FILE_PATH" ] && exit 0

NORM="${FILE_PATH//\\//}"
P="/$(printf '%s' "$NORM" | tr '[:upper:]' '[:lower:]')"

case "$P" in
  *.example|*.sample) exit 0 ;;
esac

R=""
case "$P" in
  */.claude/settings.local.json|*/.claude/audit.log) R="local Claude settings / audit log" ;;
  */.claude/.allow-*) R="override file (older hook versions read these; only the user handles them)" ;;
  */.git/*) R="git internals" ;;
  */.env|*/.env.*|*.env|*.env.*|*/.envrc) R="environment file" ;;
  */secrets/*|*/.secrets/*|*.secret|*.secret.*|*.secrets|*.secrets.*|*/.secret*|*/.deploy-secrets) R="secrets file or directory" ;;
  */id_rsa*|*/id_ed25519*|*/id_ecdsa*) R="SSH key" ;;
  *.pem|*.key|*.crt|*.cer|*.p12|*.pfx|*.p8|*.jks|*.keystore|*.gpg|*.asc|*.pub) R="key, certificate, keystore or encrypted file" ;;
  */key.properties|*upload-keystore*|*keystore.properties) R="signing config" ;;
  *.enc.yaml|*_encrypted.yaml|*.sops.yaml) R="SOPS-encrypted yaml (use the sops CLI)" ;;
  *kubeconfig*|*/.kube/config) R="kubeconfig" ;;
  */google-services.json|*/googleservice-info.plist|*/firebase_app_id_file.json) R="Firebase app config" ;;
  */.firebaserc|*/.runtimeconfig.json|*/.firebase/*|*/firebase-debug.log) R="Firebase project config / deploy cache" ;;
  *serviceaccount*|*service-account*|*firebase-adminsdk*) R="service account credentials" ;;
  */credentials.json|*/key.json|*[-_]key.json|*apikey.json|*/token.txt|*/.mcp.json) R="credentials file" ;;
  */firebase_options*.dart) R="generated Firebase options (regenerate with flutterfire configure)" ;;
  */pubspec.lock) R="pubspec.lock (change pubspec.yaml and run pub get)" ;;
  */runner.entitlements|*/androidmanifest.xml) R="platform entitlements / manifest" ;;
esac

if [ -z "$R" ]; then
  case "$P" in
    *api_key*|*apikey*|*stripe_key*)
      case "$P" in
        *.dart|*.ts|*.tsx|*.js|*.jsx|*.mjs|*.py|*.go|*.php|*.kt|*.swift|*.java|*.cs|*.md) ;;
        *) R="API key file" ;;
      esac ;;
  esac
fi

if [ -z "$R" ] && [ -n "$EXTRA_PROTECTED" ]; then
  set -f
  for pat in $(printf '%s' "$EXTRA_PROTECTED" | tr '\\' '/' | tr '[:upper:]' '[:lower:]'); do
    case "$P" in *"$pat"*) R="project-protected path ($pat)"; break ;; esac
  done
  set +f
fi

[ -z "$R" ] && exit 0

ask_or_block "protect-secrets: edit to $NORM ($R). Approve only if you asked for this edit." "BLOCKED by protect-secrets: $NORM
Reason: $R. Editing it by accident can leak credentials, break builds or corrupt the repo.

Claude: do not write this file another way (shell, script, copy) and do not create .claude/.allow-*
files; no override exists that you can grant. Tell the user which edit you need and why, then stop.
The user can make the edit themselves, or switch this session to Default or Accept-edits
permission mode and ask Claude to retry: the app then asks them to approve it."
