#!/usr/bin/env bash
# block-credential-leak.sh
# PostToolUse(Edit|Write|MultiEdit): flags a written file that now contains a
# value from one of the project's local credential files (working-session
# secrets that must never reach source, docs, fixtures or deliverables).
# Values are read at hook time and never printed; only the fact of a match.
# Exit 2 = feedback to Claude (the write already happened: remove the value).
set -uo pipefail

# ---- config ----------------------------------------------------------------
CREDENTIAL_FILES="service-account*.json"   # space separated globs, relative to the project root
MIN_SECRET_LEN=8
PROD_PROJECT_IDS="none"   # space or comma separated
DEV_PROJECT_IDS="demo-team-notes"     # space or comma separated
# Public identifiers are not secrets, so these vault values never become patterns:
# - an exact project id from PROD_PROJECT_IDS / DEV_PROJECT_IDS (unfilled = none);
# - a GCP-style id: lowercase words joined by hyphens (^[a-z][a-z0-9]*(-[a-z0-9]+)+$),
#   at most 30 chars, fewer than 6 digits (e.g. acme-dev, my-app-a1b2c);
# - a Firebase host <id>.firebaseapp.com / .firebasestorage.app / .appspot.com / .web.app
#   whose <id> passes one of the two tests above (committed firebase options hold these);
# - a Firebase app id: digits:digits:(web|android|ios):hex (e.g. 1:1234567890:web:0a1b2c),
#   also without its leading `1:` (a `label 1: value` line splits there);
# - a reverse-domain package / bundle id (com.acme.my_app, com.acme.myApp): public in every
#   store listing. Values ending in a TLD (.com, .nl, ...) are hostnames and are not skipped;
# - a date (2024-05-01, optionally with a time) and a plain file name such as
#   upload-keystore.jks or service-account.json: the vault names them, they are not secrets.
# Anything with uppercase, `_`, punctuation, 6+ digits or over 30 chars stays blocked
# (tokens, keys, mixed-class passwords, numeric client ids). Firebase web API keys
# (AIza...) are semi-public too but stay blocked on purpose: keep them out of the vault
# or accept the block. Known gap: an all-lowercase hyphenated passphrase of 30 chars or
# less is treated as an id.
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

PROJECT_DIR="${CLAUDE_PROJECT_DIR:-}"
[ -z "$PROJECT_DIR" ] && PROJECT_DIR=$(git rev-parse --show-toplevel 2>/dev/null)
[ -z "$PROJECT_DIR" ] && PROJECT_DIR=$(pwd)
PROJECT_DIR="${PROJECT_DIR//\\//}"

# Globs are expanded against the project root, never the cwd.
VAULTS=()
set -f; ENTRIES=($CREDENTIAL_FILES); set +f
OLD_IFS=$IFS; IFS=
for f in ${ENTRIES[@]+"${ENTRIES[@]}"}; do
  case "$f" in ''|'{{'*) continue ;; esac
  f="${f//\\//}"
  case "$f" in /*|[A-Za-z]:/*) pat="$f" ;; *) pat="$PROJECT_DIR/$f" ;; esac
  for v in $pat; do
    [ -f "$v" ] && VAULTS+=("$v")
  done
done
IFS=$OLD_IFS
[ "${#VAULTS[@]}" -eq 0 ] && exit 0

FILE_PATH=$(json_get tool_input.file_path)
[ -z "$FILE_PATH" ] && FILE_PATH=$(json_get tool_input.path)
[ -z "$FILE_PATH" ] && exit 0
NORM="${FILE_PATH//\\//}"
[ -f "$NORM" ] || exit 0

case "$NORM" in */.claude/hooks/block-credential-leak.sh) exit 0 ;; esac
for v in "${VAULTS[@]}"; do
  [ "${NORM##*/}" = "${v##*/}" ] && exit 0
done

PUBLIC_IDS=""
for id in $(printf '%s %s' "$PROD_PROJECT_IDS" "$DEV_PROJECT_IDS" | tr ',' ' '); do
  case "$id" in '{{'*) continue ;; esac
  PUBLIC_IDS="$PUBLIC_IDS $id"
done

PATTERNS=$(mktemp "${TMPDIR:-/tmp}/credleak.XXXXXX") || exit 0
trap 'rm -f "$PATTERNS"' EXIT

# Two passes because vault files mix formats: `label: value` lines (values with
# punctuation, taken verbatim) and bare opaque tokens of 20+ chars. URLs are not secrets.
for v in "${VAULTS[@]}"; do
  tr -d '\r' < "$v" | sed -n 's/^[[:space:]]*[A-Za-z_][A-Za-z0-9_ -]*:[[:space:]]*\(..*\)$/\1/p'
  tr -d '\r' < "$v" | sed -E 's/[0-9]+:[0-9]+:(web|android|ios):[0-9a-f]+//g' | grep -oE '[A-Za-z0-9_-]{20,}'
done 2>/dev/null \
  | sed 's/[[:space:]]*$//' \
  | grep -vE '^https?://' \
  | awk -v n="$MIN_SECRET_LEN" -v ids="$PUBLIC_IDS" '
      function pubid(s) {
        if (s in pub) return 1
        return s ~ /^[a-z][a-z0-9]*(-[a-z0-9]+)+$/ && length(s) <= 30 && gsub(/[0-9]/, "&", s) < 6
      }
      BEGIN { k = split(ids, a, " "); for (i = 1; i <= k; i++) pub[a[i]] = 1 }
      length($0) < n || pubid($0) { next }
      $0 ~ /^([0-9]+:)?[0-9]+:(web|android|ios):[0-9a-f]+$/ { next }
      $0 ~ /^[0-9]{4}-[0-9]{2}-[0-9]{2}([ T][0-9:]+)?$/ { next }
      $0 ~ /^[A-Za-z0-9_.-]+\.(jks|keystore|p12|pfx|pem|key|json|txt|properties|env|plist)$/ && $0 !~ /[A-Z].*[0-9].*[A-Z]/ { next }
      $0 ~ /^[a-z][a-z0-9]+(\.[A-Za-z][A-Za-z0-9_]*){2,}$/ && $0 !~ /\.(com|net|org|io|app|nl|de|be)$/ { next }
      $0 ~ /^[a-z0-9-]+\.(firebaseapp\.com|firebasestorage\.app|appspot\.com|web\.app)$/ {
        h = $0; sub(/\..*$/, "", h); if (pubid(h)) next
      }
      { print }' \
  | sort -u > "$PATTERNS"

[ -s "$PATTERNS" ] || exit 0

if grep -qF -f "$PATTERNS" -- "$NORM" 2>/dev/null; then
  cat >&2 <<EOF
BLOCKED by block-credential-leak: $NORM

This file now contains a value that also appears in a local credential file
($CREDENTIAL_FILES). Those values must never leave that file: not into source,
docs, deliverables, tracker entries or test fixtures.

Remove the value. If code needs it at runtime, read it from the environment or
a secret manager on the server, never hard-code it.
EOF
  exit 2
fi
exit 0
