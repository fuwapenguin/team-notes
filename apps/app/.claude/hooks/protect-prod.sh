#!/usr/bin/env bash
# protect-prod.sh
# PreToolUse(Bash|PowerShell): blocks destructive or production-touching shell commands:
#   prod deploys/imports/deletes (Firebase, gcloud, k8s, helm, docker, package
#   scripts like deploy:prod), any script run through an interpreter that names
#   a prod project id, force pushes to and deletes of protected branches,
#   git reset --hard, git clean -f, git -c keys that run commands, recursive rm and
#   find -delete outside build/cache dirs, prod release builds, package publishing, destructive SQL.
#   PowerShell forms count too: & "...\firebase.cmd", Start-Process/iex/cmd /c launchers,
#   'a','b' argument arrays, backtick line continuations, Remove-Item -Recurse, rd /s, lone CRs.
#   Bash \<newline> continuations are joined first; one the hook cannot follow is blocked.
#   A Bash line made only of read-only lookups (ls, cat, grep, find, git log...) is allowed early.
#   Also, best effort, any command naming a .claude/.allow-* file (some hooks read them as a skip).
# No override the agent can grant itself: in Default, Accept-edits and Plan mode a match asks the
# user in the app (permissionDecision "ask"); in every other mode (bypass, auto, dontAsk) it blocks.
# Exit 2 = block (stderr is Claude's feedback). Exit 0 = allow, or JSON "ask" on stdout.
set -uo pipefail

# ---- config ----------------------------------------------------------------
PROD_PROJECT_IDS="none"   # space or comma separated
PROTECTED_BRANCHES="main staging"   # force-push and delete targets to block (owner decision 2026-10-10: main branch + staging)
FORCE_PUSH_GUARD="protected"              # protected = PROTECTED_BRANCHES only (a push naming no branch checks HEAD); all = every force push
STRICT_PROD_MENTION=0                     # 1 = block every command that names a prod id
HEREDOC_SCRIPTS=0                         # 1 = a python/node heredoc script that only names a prod id as text may run (heuristic; see merge note)
RM_SAFE_DIRS="build .dart_tool coverage node_modules .pub-cache .next dist .gradle Pods DerivedData .fvm .firebase .cache"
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
    printf '%s' "$out" | tr -d '\r'; return 0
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
  }' | tr -d '\r'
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

CMD=$(json_get tool_input.command)
[ -z "$CMD" ] && exit 0
CMD_SHOWN="$CMD"
TOOL_NAME="-"
is_ps() { [ "$TOOL_NAME" = - ] && TOOL_NAME=$(json_get tool_name); [ "$TOOL_NAME" = PowerShell ]; }
BT='`'
case "$CMD" in *"$BT"$'\n'*) is_ps && CMD="${CMD//"$BT"$'\n'/ }" ;; esac
# The parsers drop CRs, so look for them in the raw JSON (a CR byte, or an escaped \r or \u000d).
CR_IN=0; PS_LONE_CR=0
case "$INPUT" in *$'\r'*) CR_IN=1 ;; esac
re_cr='(^|[^\\])(\\\\)*\\(r|u000[dD])'
[[ $INPUT =~ $re_cr ]] && CR_IN=1
# A lone CR separates PowerShell statements; with the CRs gone they would read as one.
if [ "$CR_IN" = 1 ] && is_ps; then
  re_lone='(^|[^\\])(\\\\)*\\(r|u000[dD])($|[^\\]|\\[^n])'
  case "$INPUT" in *$'\r'[!$'\n']*) PS_LONE_CR=1 ;; esac
  [[ $INPUT =~ $re_lone ]] && PS_LONE_CR=1
fi

# Bash joins an escaped newline to the next line (fire\<newline>base is firebase), except in '...',
# a comment or a quoted here-doc body. The tracker follows quotes, $'...', "...", $(...) and here-docs.
# Anything it does not model (backticks, ${...}, ((...)), [[...]], case, <(...), control characters,
# an unclosed construct, a \<newline> inside a comment) makes it unsure; a continuation it is unsure
# of, or one next to a CR (Git Bash joins \<CR><LF>, Linux bash does not), is not joined and asks.
# It also drops the bodies of quoted here-docs that only feed a commit/PR message (git commit -F - <<'EOF',
# git commit -m "$(cat <<'EOF' ...)"), so message text is not read as commands; only when it is sure.
read -r -d '' TRACK_AWK <<'AWK'
function emit(s) { out = out s; nb = nb s }
function msgcmd(s) { return s ~ /^[ \t\n]*(git[ \t]+(commit|tag|notes)|gh[ \t]+(pr|issue|release)[ \t]+(create|edit|comment))([ \t\n]|$)/ }
function bodies(   k, raw, lg, cmp, e, done, keep) {
  for (k = 1; k <= nh; k++) {
    done = 0; keep = !(hq[k] && hm[k] && nh == 1 && after ~ /^[ \t]*$/)
    while (i <= n) {
      lg = ""
      while (1) {
        e = index(substr(t, i), "\n"); raw = e ? substr(t, i, e - 1) : substr(t, i); i = e ? i + e : n + 1
        if (!hq[k] && raw ~ /(^|[^\\])(\\\\)*\\$/) { lg = lg substr(raw, 1, length(raw) - 1); j = 1; if (i > n) break; continue }
        lg = lg raw; break
      }
      cmp = lg; if (hd[k]) sub(/^\t+/, "", cmp)
      if (cmp == hl[k]) { emit(lg "\n"); done = 1; break }
      out = out lg "\n"; if (keep) nb = nb lg "\n"
      if (!hq[k] && lg ~ /\$|`/) unc = 1
    }
    if (!done) unc = 1
  }
  nh = 0; after = ""
}
function top() { return st[sp] }
{ t = (NR == 1) ? $0 : t "\n" $0 }
END {
  n = length(t); out = ""; nb = ""; q = ""; com = 0; prev = " "; unc = 0; j = 0; nh = 0; i = 1
  sp = 0; st[0] = "n"; seg = ""; after = ""
  while (i <= n) {
    c = substr(t, i, 1); c2 = substr(t, i + 1, 1)
    if (nh && c != "\n") after = after c
    if (com) {
      if (c == "\\" && c2 == "\n") unc = 1
      emit(c); i++; if (c == "\n") { com = 0; prev = c; if (nh) bodies() }; continue
    }
    if (q == "s") { emit(c); i++; if (c == "\047") q = ""; continue }
    if (q == "a") {
      if (c == "\\") { emit(c c2); i += 2; continue }
      emit(c); i++; if (c == "\047") q = ""; continue
    }
    if (c == "\\") {
      if (c2 == "\n") { j = 1; i += 2; continue }
      emit(c c2); if (sp == 0) seg = seg c c2; else ct[sp] = ct[sp] c c2
      i += 2; prev = "x"; continue
    }
    if (c == "`" || c == "$" && (c2 == "{" || c2 == "[" || c2 == "(" && substr(t, i + 2, 1) == "(")) unc = 1
    if (top() == "d") {
      if (c == "\"") { sp--; emit(c); i++; prev = "x"; continue }
      if (c == "$" && c2 == "(") { st[++sp] = "c"; ct[sp] = ""; emit(c c2); i += 2; prev = "("; continue }
      emit(c); i++; continue
    }
    # n, c (inside $(...)) and p (inside (...)) contexts
    if (prev ~ /[ \t\n;&|()<>]/) {
      x = substr(t, i + 4, 1)
      if (substr(t, i, 2) == "[[" || substr(t, i, 4) == "case" && (x == "" || x ~ /[ \t\n]/)) unc = 1
    }
    if (c == "\047") { q = "s"; emit(c); if (sp == 0) seg = seg c; i++; prev = "x"; continue }
    if (c == "$" && c2 == "\047") { q = "a"; emit(c c2); i += 2; prev = "x"; continue }
    if (c == "\"") { st[++sp] = "d"; emit(c); i++; prev = "x"; continue }
    if (c == "$" && c2 == "(") { st[++sp] = "c"; ct[sp] = ""; emit(c c2); i += 2; prev = "("; continue }
    if (c ~ /[<>]/ && c2 == "(") unc = 1
    if (c == "(") { if (c2 == "(") unc = 1; st[++sp] = "p"; ct[sp] = ""; emit(c); i++; prev = c; continue }
    if (c == ")") { if (sp == 0) unc = 1; else sp--; emit(c); i++; prev = c; continue }
    if (c == "#" && prev ~ /[ \t\n;&|()<>]/) { com = 1; emit(c); i++; continue }
    if (c == "<" && c2 == "<") {
      if (substr(t, i + 2, 1) == "<") { emit("<<<"); i += 3; prev = "<"; continue }
      k = i + 2; dash = 0; d = ""; quoted = 0
      if (substr(t, k, 1) == "-") { dash = 1; k++ }
      while (k <= n && substr(t, k, 1) ~ /[ \t]/) k++
      while (k <= n) {
        ch = substr(t, k, 1)
        if (ch == "\047" || ch == "\"") { e = index(substr(t, k + 1), ch); if (!e) { unc = 1; k = n + 1; break }; d = d substr(t, k + 1, e - 1); k += e + 1; quoted = 1; continue }
        if (ch == "\\") { d = d substr(t, k + 1, 1); k += 2; quoted = 1; continue }
        if (ch ~ /[ \t\n;&|()<>]/) break
        d = d ch; k++
      }
      if (d == "") unc = 1
      else {
        nh++; hl[nh] = d; hd[nh] = dash; hq[nh] = quoted
        hm[nh] = (sp == 0 && msgcmd(seg)) || (sp == 2 && st[1] == "d" && st[2] == "c" && ct[2] ~ /^[ \t]*cat[ \t]*$/ && msgcmd(seg))
      }
      emit(substr(t, i, k - i)); i = k; prev = "x"; after = ""; continue
    }
    if (c == "\n") {
      emit(c); i++; prev = c
      if (sp == 0) seg = ""
      if (nh) bodies()
      continue
    }
    if (sp == 0) { if (c ~ /[;&|]/) seg = ""; else seg = seg c }
    else ct[sp] = ct[sp] c
    emit(c); i++; prev = c
  }
  if (q != "" || nh || sp) unc = 1
  printf "%d%d%s\001%s", j, unc, out, nb
}
AWK
CONT_UNSURE=0
CMD_NB=""
if case "$CMD" in *\\$'\n'*|*'<<'*) ! is_ps ;; *) false ;; esac; then
  ctl=0
  if (LC_ALL=C; case "$CMD" in *[$'\001'-$'\010'$'\013'-$'\037'$'\177']*) exit 0 ;; esac; exit 1); then ctl=1; fi
  if [ "$ctl" = 1 ]; then
    case "$CMD" in *\\$'\n'*) CONT_UNSURE=1 ;; esac
  else
    TRACKED=$(printf '%s' "$CMD" | awk "$TRACK_AWK")
    t_rest="${TRACKED:2}"
    if [ "${TRACKED:1:1}" = 1 ]; then
      case "$CMD" in *\\$'\n'*) CONT_UNSURE=1 ;; esac
    elif [ "${TRACKED:0:1}" = 1 ]; then
      if [ "$CR_IN" = 1 ]; then CONT_UNSURE=1; else CMD="${t_rest%%$'\001'*}"; fi
    fi
    if [ "${TRACKED:1:1}" = 0 ] && [ "$CR_IN" = 0 ] && [ "$CONT_UNSURE" = 0 ]; then CMD_NB="${t_rest#*$'\001'}"; fi
  fi
fi
derive() {
  case "$CMD" in *,*) CMD=$(printf '%s' "$CMD" | sed -E "s/(['\"])[[:space:]]*,[[:space:]]*(['\"])/\1 \2/g") ;; esac
  N=$(printf '%s' "$CMD" | tr '\n\t' '  ' | tr -s ' ')
  N="${N# }"
  L=$(printf '%s' "$N" | tr '[:upper:]' '[:lower:]')
}
derive

PROJECT_DIR="${CLAUDE_PROJECT_DIR:-$(pwd)}"
PROJECT_DIR="${PROJECT_DIR//\\//}"

MATCHED=""
REASON=""
hit() { [ -z "$MATCHED" ] && { MATCHED="$1"; REASON="$2"; }; return 0; }

# Best effort: quotes, backticks, carets, backslashes and {a,b} are shell escapes (.al\low- runs as .allow-).
NAMES_OVERRIDE=0
OV_A=$(printf '%s' "$L" | tr -d "\"'\`^" | tr '\\' ' ')
OV_B=$(printf '%s' "$L" | tr -d "\"'\`^\\\\" | sed -e 's/,[^}]*}//g' -e 's/[{}]//g')
re_ov='(^|[^a-z0-9_-])\.allow-'
{ [[ $OV_A =~ $re_ov ]] || [[ $OV_B =~ $re_ov ]]; } && NAMES_OVERRIDE=1
# From here on a commit/PR message body fed by a quoted here-doc is data, not commands.
if [ -n "$CMD_NB" ] && [ "$CMD_NB" != "$CMD" ]; then CMD="$CMD_NB"; derive; fi

# A line made only of read-only lookups runs nothing, whatever firebase/deploy paths it names
# (ls lib/firebase deploy.yml). Split more eagerly than the shell does, so a hidden second command
# shows up as a segment that is not on the list. Bash only (PowerShell has other quote characters and
# --%); ASCII only; no $, backtick, #, < or redirect other than a standalone 2>&1 or >/dev/null word.
ro_unq() { T="${1//\'/}"; T="${T//\"/}"; T="${T//\\/}"; }
ro_glob() { # an unquoted glob could expand to a file named like an option (-exec, --output=...)
  local r="$1"
  case "$r" in *[*?[]*) ;; *) return 1 ;; esac
  case "$r" in *[\"\']*) r=$(printf '%s' "$r" | sed -e "s/'[^']*'//g" -e 's/"[^"]*"//g') ;; esac
  case "$r" in *[*?[]*) return 0 ;; esac
  return 1
}
ro_line() {
  local src seg tok first sub LC_ALL=C nonascii=$'*[!\t\n -~]*'
  [ "$CONT_UNSURE" = 1 ] && return 1
  set -f; set -- $CMD; set +f
  case "${1:-}" in ls|dir|cat|head|tail|wc|grep|egrep|fgrep|pwd|cd|stat|true|git|find|rg) ;; *) return 1 ;; esac
  case "$CMD" in *'$'*|*'`'*|*'<'*|*'#'*|*'\'$'\n'*|$nonascii) return 1 ;; esac
  src=$(printf '%s' "$CMD" | tr '\t' ' ' |
        sed -E -e ':a' -e 's#(^| )(2>&1|2> ?/dev/null|> ?/dev/null)( |$)#\1 \3#' -e 'ta' -e 'y/;|&(){}/\n\n\n\n\n\n\n/')
  case "$src" in *'>'*) return 1 ;; esac
  while IFS= read -r seg; do
    set -f; set -- $seg; set +f
    [ "$#" = 0 ] && continue
    ro_unq "$1"; first="$T"; shift
    case "$first" in
      ls|dir|cat|head|tail|wc|grep|egrep|fgrep|pwd|cd|stat|true) continue ;;
      git)
        while :; do
          ro_unq "${1:-}"
          case "$T" in
            --no-pager) shift ;;
            -C) [ "$#" -ge 2 ] && ! ro_glob "$2" && shift 2 || return 1 ;;
            *) break ;;
          esac
        done
        sub="$T"
        case "$sub" in log|show|diff|status|ls-files|ls-tree|rev-parse|blame) ;; *) return 1 ;; esac ;;
      find|rg) ;;
      *) return 1 ;;
    esac
    for tok in "$@"; do
      ro_glob "$tok" && return 1
      ro_unq "$tok"
      case "$first:$T" in
        find:-exec|find:-execdir|find:-ok|find:-okdir|find:-delete|find:-fprint*|find:-fls) return 1 ;;
        rg:--pre*) return 1 ;;
        git:--ou*|git:--ex*|git:--te*) return 1 ;;
      esac
    done
  done <<EOF
$src
EOF
  ! is_ps
}
if [ "$NAMES_OVERRIDE" = 0 ] && [ "$STRICT_PROD_MENTION" != 1 ] && ro_line; then
  exit 0
fi

# One-segment text commands (commit messages, echo payloads) carry data, not shell.
# Anything chained, piped, substituted or multi-line is checked in full.
case "$CMD" in
  *';'*|*'&'*|*'|'*|*'$('*|*'`'*|*$'\n'*) SINGLE=0 ;;
  *) SINGLE=1 ;;
esac
# In PowerShell a bare (...) runs a command: echo (firebase deploy) is not data.
if [ "$SINGLE" = 1 ]; then
  case "$CMD" in *'('*) is_ps && SINGLE=0 ;; esac
fi
if [ "$SINGLE" = 1 ] && [ "$NAMES_OVERRIDE" = 0 ] && [ "$PS_LONE_CR$CONT_UNSURE" = 00 ]; then
  set -f; set -- $L; set +f
  case "${1:-}" in
    echo|printf|cat|tee|write-output|write-host|get-content|gc|tee-object) exit 0 ;;
    git) case "${2:-}" in commit|tag|notes|stash) exit 0 ;; esac ;;
  esac
fi

# Data, not commands: quoted arguments of read-only tools (grep "firebase deploy") and here-doc bodies
# fed to text tools or to python/node reading their script from stdin. Only when every command in the
# line is on the allow-list below and the parse is unambiguous; otherwise the full text is checked.
read -r -d '' DATA_AWK <<'AWK'
function endword() { if (inw) { nw[c]++; wd[c, nw[c]] = wl }; wl = ""; inw = 0 }
function newcmd() { endword(); c++; nw[c] = 0; ln[c] = line }
# Exact, lowercased: no path, no .exe/.cmd, no VAR=value prefix (PATH=., GIT_EXTERNAL_DIFF=... run code).
function w(k, j) { return (j <= nw[k]) ? tolower(wd[k, j]) : "" }
function sed_ok(k,   j, x, quiet, script) {
  quiet = 0; script = 0
  for (j = 2; j <= nw[k]; j++) {
    x = wd[k, j]
    if (x ~ /^--(quiet|silent)$/ || x ~ /^-[nEr]*n[nEr]*$/) { quiet = 1; continue }
    if (x ~ /^-[Er]+$/ || x == "--regexp-extended") continue
    if (x ~ /^-/) return 0
    if (script) continue
    script = 1
    if (x !~ /^[ \t]*(([0-9]+|\$|\/[^\/]*\/)([ \t]*,[ \t]*([0-9]+|\$|\/[^\/]*\/|\+[0-9]+))?)?[ \t]*!?[ \t]*[p=q]?[ \t]*$/) return 0
  }
  return quiet && script
}
function script_from_stdin(k,   j, x, b) {
  b = w(k, 1)
  for (j = 2; j <= nw[k]; j++) {
    x = wd[k, j]
    if (x ~ /^[0-9]*>/) { if (x ~ /^[0-9]*>+&?$/) j++; continue }
    if (x == "-" || b != "node" && x ~ /^-(u|I|E|B|S|s|q|3)$/) continue
    return 0
  }
  return 1
}
# Python may import only plain text modules; node may not load modules at all (a repo script is code too).
function marked(s, b,   n, ln_, k, st, m, j, stmts) {
  if (s ~ /subprocess|popen|spawn|child_process|startfile|__|builtins|getattr|setattr|globals|importlib|runpy|marshal|pickle|ctypes|constructor|binding|dlopen|mainmodule|breakpoint|pydoc|pager|websocket|fetch *\(|functiontype|codetype|new +function/) return 1
  if (s ~ /(exec|eval|system)[a-z_]* *\(|(^|[^.a-z_])(compile|help) *\(|import *\(/) return 1
  if (b == "node") return s ~ /(^|[^a-z0-9_$])(require|import)([^a-z0-9_$]|$)/
  m = "(sys|json|re|textwrap|string|datetime|collections|itertools|functools|math|io|csv|difflib|unicodedata|html|typing)"
  n = split(s, ln_, "\n")
  for (k = 1; k <= n; k++) {
    if (ln_[k] !~ /(^|[^a-z0-9_])import([^a-z0-9_]|$)/) continue
    j = split(ln_[k], stmts, ";")
    for (st = 1; st <= j; st++) {
      if (stmts[st] !~ /(^|[^a-z0-9_])import([^a-z0-9_]|$)/) continue
      if (stmts[st] ~ ("^[ \t]*import[ \t]+" m "([ \t]+as[ \t]+[a-z_][a-z0-9_]*)?([ \t]*,[ \t]*" m "([ \t]+as[ \t]+[a-z_][a-z0-9_]*)?)*[ \t]*$")) continue
      if (stmts[st] ~ ("^[ \t]*from[ \t]+" m "[ \t]+import[ \t]+[a-z_][a-z0-9_]*([ \t]*,[ \t]*[a-z_][a-z0-9_]*)*[ \t]*$")) continue
      return 1
    }
  }
  return 0
}
{ t = (NR == 1) ? $0 : t "\n" $0 }
END {
  esc = ENVIRON["PP_ESC"]; hd = ENVIRON["PP_HD"] == "1"; scripts = ENVIRON["PP_SCRIPTS"] == "1"
  n = length(t); c = 1; nw[1] = 0; line = 1; ln[1] = 1; wl = ""; inw = 0; q = ""; nq = 0; nh = 0; pend = 0; last = ""
  i = 1
  while (i <= n) {
    ch = substr(t, i, 1)
    if (q != "") {
      if (q == "\"" && ch == esc) { wl = wl substr(t, i, 2); i += 2; continue }
      if (ch == q) { qe[nq] = i; q = ""; last = "q"; i++; continue }
      if (ch == "\n") qnl[nq] = 1
      wl = wl ch; i++; continue
    }
    if (ch == esc) { wl = wl substr(t, i + 1, 1); inw = 1; last = "x"; i += 2; continue }
    if (ch == "'" || ch == "\"") { q = ch; nq++; qs[nq] = i + 1; qc[nq] = c; qnl[nq] = 0; inw = 1; i++; continue }
    if (ch == "#" || ch == "{" || ch == "}" || ch == "(" || ch == ")") exit 1
    if (ch == " " || ch == "\t") { endword(); i++; continue }
    if (ch == "&" && (substr(t, i - 1, 1) ~ /[<>]/ || substr(t, i + 1, 1) == ">")) { wl = wl ch; inw = 1; last = "x"; i++; continue }
    if (ch ~ /[;&|]/) { newcmd(); last = ch; i++; continue }
    if (hd && ch == "<" && substr(t, i + 1, 1) == "<") {
      if (substr(t, i + 2, 1) == "<") exit 1
      endword(); i += 2; dash = 0
      if (substr(t, i, 1) == "-") { dash = 1; i++ }
      while (i <= n && substr(t, i, 1) ~ /[ \t]/) i++
      d = ""
      while (i <= n) {
        ch = substr(t, i, 1)
        if (ch == "'" || ch == "\"") { e = index(substr(t, i + 1), ch); if (!e) exit 1; d = d substr(t, i + 1, e - 1); i += e + 1; continue }
        if (ch == esc) { d = d substr(t, i + 1, 1); i += 2; continue }
        if (ch ~ /[ \t\n;&|()<>]/) break
        d = d ch; i++
      }
      if (d == "" || d ~ /\n/) exit 1
      nh++; hdl[nh] = d; hdd[nh] = dash; hln[nh] = line; hc[nh] = c; pend++; last = "x"
      continue
    }
    if (ch == "\n") {
      endword()
      if (!pend) { line++; newcmd(); last = ""; i++; continue }
      p = i + 1
      for (k = nh - pend + 1; k <= nh; k++) {
        hkeep[k] = (last == "|" || last == "&"); bs[k] = p; found = 0
        while (p <= n) {
          e = index(substr(t, p), "\n"); s = e ? substr(t, p, e - 1) : substr(t, p)
          if (hdd[k]) sub(/^\t+/, "", s)
          if (s == hdl[k]) { found = 1; break }
          if (!e) break
          p += e
        }
        if (!found) exit 1
        bend[k] = p; de[k] = e ? p + e - 2 : n; p = e ? p + e : n + 1
      }
      pend = 0
      i = (p <= n + 1 && substr(t, p - 1, 1) == "\n") ? p - 1 : n + 1
      continue
    }
    wl = wl ch; inw = 1; last = "x"; i++
  }
  if (q != "" || pend) exit 1
  endword()
  removed = 0
  for (k = 1; k <= nh; k++) {
    ok = !hkeep[k]; body = tolower(substr(t, bs[k], bend[k] - bs[k])); interp = 0; other = 0
    for (x = 1; x <= c; x++) {
      if (ln[x] != hln[k] || nw[x] == 0) continue
      b = w(x, 1)
      if (scripts && b ~ /^(python|python3|py|node)$/ && x == hc[k] && script_from_stdin(x) && !marked(body, b)) { interp = 1; continue }
      if (b ~ /^(cat|tee|gh|grep|egrep|fgrep|head|tail)$/) continue
      if (b ~ /^(rg|wc|cut|tr|base64|jq|diff|uniq)$/) { other = 1; continue }
      ok = 0
    }
    # A transformer (tr, base64, jq...) next to an interpreter could hand it code the marker check never saw.
    if (interp && other) ok = 0
    hrm[k] = ok
    if (!ok) continue
    removed = 1
    hcons[hc[k]] = 1
  }
  for (x = 1; x <= c; x++) {
    if (nw[x] == 0) continue
    b = w(x, 1); b2 = w(x, 2); b3 = w(x, 3); ro[x] = 0
    if (b ~ /[\/\\=]/) exit 1
    if (b ~ /^(grep|egrep|fgrep|cat|head|tail)$/) { ro[x] = 1; continue }
    if (b ~ /^(wc|cut|tr|base64|jq|diff|uniq|tee|echo|printf|ls|pwd|cd|true|false)$/) continue
    if (b == "rg") { for (j = 2; j <= nw[x]; j++) if (tolower(wd[x, j]) ~ /^--pre/) exit 1; ro[x] = 1; continue }
    if (b == "sed") { if (!sed_ok(x)) exit 1; ro[x] = 1; continue }
    if (b == "gh" && b2 ~ /^(pr|run|issue)$/ && b3 ~ /^(view|list|diff|checks|edit|comment)$/) { ro[x] = (b2 != "issue" && b3 == "view"); continue }
    if (b == "git" && !removed && b2 ~ /^(log|show|diff|status|rev-parse|ls-files|ls-tree|blame)$/) {
      for (j = 3; j <= nw[x]; j++) if (tolower(wd[x, j]) ~ /^--(output|ext-diff|textconv)/) exit 1
      ro[x] = (b2 ~ /^(log|show|diff)$/); continue
    }
    if (hcons[x]) continue
    exit 1
  }
  for (k = 1; k <= nh; k++) if (hrm[k]) for (j = bs[k]; j <= de[k]; j++) skip[j] = 1
  for (x = 1; x <= nq; x++) if (ro[qc[x]] && !qnl[x]) for (j = qs[x]; j < qe[x]; j++) skip[j] = 1
  out = ""; s0 = 0
  for (j = 1; j <= n + 1; j++) {
    if (j <= n && !(j in skip)) { if (!s0) s0 = j; continue }
    if (s0) { out = out substr(t, s0, j - s0); s0 = 0 }
  }
  printf "%s", out
}
AWK
strip_data() {
  local esc='\' hd=1
  case "$CMD" in *'$('*|*'$['*|*"\$'"*|*'<('*|*'>('*|*$'\xe2\x80'*) return 1 ;; esac
  if is_ps; then
    esc='`'; hd=0
  else
    case "$CMD" in *'`'*|*\\$'\n'*) return 1 ;; esac
  fi
  printf '%s' "$CMD" | PP_ESC="$esc" PP_HD="$hd" PP_SCRIPTS="$HEREDOC_SCRIPTS" awk "$DATA_AWK"
}
if [ "$STRICT_PROD_MENTION" != 1 ]; then
  case "$CMD" in
    *[\"\']*|*'<<'*)
      if STRIPPED=$(strip_data); then
        CMD="$STRIPPED"
        N=$(printf '%s' "$CMD" | tr '\r\n\t' '   ' | tr -s ' ')
        N="${N# }"
        L=$(printf '%s' "$N" | tr '[:upper:]' '[:lower:]')
      fi ;;
  esac
fi

SEGSRC=$(printf '%s' "$CMD" | tr '\t' ' ' | tr '[:upper:]' '[:lower:]')
segments() { printf '%s\n' "$SEGSRC" | tr ';|&(){}`' '\n\n\n\n\n\n\n\n'; }
has() { [[ $1 =~ $2 ]]; }
# A command word may carry a path (/ or \, maybe quoted), a Windows shim suffix and an npx @version.
# W is L with backslashes as / and quotes as spaces, so CW_PRE also matches "C:\...\gcloud.cmd".
W=$(printf '%s' "$L" | tr "\\\\\"'" '/  ')
CW_PRE='(^|[ /])'
CW_SUF='(\.(cmd|exe|ps1|bat|js))?'
CW_VER='(@(latest|next|[0-9][0-9a-z.^~-]*))?'
# Sets B to a token's bare command name: quotes, path and shim suffix stripped.
tok_base() {
  B="${1//\\//}"; B="${B//\"/}"; B="${B//\'/}"; B="${B##*/}"
  case "$B" in *.cmd|*.exe|*.ps1|*.bat) B="${B%.*}" ;; esac
}
# Sets B to the bare command name of a segment's first word (a quoted first word may hold spaces).
seg_base() {
  local s="${1#"${1%%[![:space:]]*}"}"
  s="${s//\\//}"
  case "$s" in
    \"*) s="${s#\"}"; s="${s%%\"*}" ;;
    \'*) s="${s#\'}"; s="${s%%\'*}" ;;
    *) s="${s%% *}" ;;
  esac
  tok_base "$s"
}

PROD_HIT=""
for id in $(printf '%s' "$PROD_PROJECT_IDS" | tr ',' ' '); do
  case "$id" in ''|'{{'*) continue ;; esac
  idl=$(printf '%s' "$id" | tr '[:upper:]' '[:lower:]')
  case "$L" in *"$idl"*) PROD_HIT="$id"; break ;; esac
done
PRODISH=0
[ -n "$PROD_HIT" ] && PRODISH=1
has "$W" '(--project|--context)[= ]+[^ ]*prod' && PRODISH=1
has "$N" '(^| )-P[= ]+[^ ]*[Pp][Rr][Oo][Dd]' && PRODISH=1

# --- cloud / Firebase -------------------------------------------------------
if [ "$PRODISH" = 1 ] && has "$W" "firebase(-tools)?$CW_VER$CW_SUF .*deploy"; then
  hit "firebase deploy to prod" "Production deploys need the owner's explicit confirmation."
fi
# Without --project the active alias decides, and that may be prod. Case matters here:
# -P is --project, -p is deploy's --public.
while IFS= read -r seg; do
  segw=$(printf '%s' "$seg" | tr '[:upper:]' '[:lower:]' | tr "\\\\\"'" '/  ')
  segq="${seg//[\"\']/ }"
  if has "$segw" "${CW_PRE}firebase(-tools)?$CW_VER$CW_SUF +([^ ]+ +)*[^ ]*deploy" && ! has "$segq" '(^| )(--project|-P)[= ]+[^ -]'; then
    hit "firebase deploy without --project" "The active Firebase alias may be prod. Name the target: --project <dev or staging id>."
  fi
done <<EOF
$(printf '%s\n' "$CMD" | tr '\t;|&(){}`' ' \n\n\n\n\n\n\n\n')
EOF
case "$L" in *firestore:delete*) hit "firestore:delete" "Deletes Firestore documents; only a backup restore brings them back." ;; esac
case "$L" in *firestore:import*) hit "firestore:import" "Overwrites Firestore data from an export." ;; esac
case "$L" in *functions:secrets:destroy*) hit "functions:secrets:destroy" "Destroys a Secret Manager secret." ;; esac
if [ "$PRODISH" = 1 ]; then
  case "$L" in *auth:import*) hit "auth:import to prod" "Importing users into prod can collide with live accounts." ;; esac
  case "$L" in *hosting:channel:deploy*live*) hit "hosting channel to live prod" "Promotes a channel to the live prod site." ;; esac
fi
if [ -n "$PROD_HIT" ] && has "$W" "$CW_PRE(gcloud|gsutil|bq|firebase|firebase-tools)$CW_VER$CW_SUF( |$)"; then
  hit "cloud CLI against $PROD_HIT" "Runs a cloud CLI command against the production project."
fi
if [ "$PRODISH" = 1 ] && has "$W" "${CW_PRE}gcloud$CW_SUF( |$)"; then
  hit "gcloud against prod" "Runs gcloud against a production project."
fi
# Interpreter as the verb: a one-off script naming a prod id may read or delete; treat it as a write.
is_interp() { case "$1" in node|npx|npm|pnpm|yarn|bun|deno|ts-node|tsx|python|python3|py|dart|ruby|perl|go) return 0 ;; esac; return 1; }
if [ -n "$PROD_HIT" ]; then
  while IFS= read -r seg; do
    seg_base "$seg"
    if is_interp "$B"; then
      hit "a script run against $PROD_HIT" "Runs a script against production. Nothing here can tell a read from a delete."
      continue
    fi
    # Behind a launcher (bash -c, cmd /c, Start-Process, iex, VAR=x) any later word may be the interpreter.
    case "$B" in
      bash|sh|zsh|dash|cmd|pwsh|powershell|start-process|saps|start|start-job|invoke-expression|iex|invoke-command|icm|env|nohup|sudo|xargs|timeout|*=*)
        set -f
        for t in $seg; do
          tok_base "$t"
          is_interp "$B" && { hit "a script run against $PROD_HIT" "Runs a script against production. Nothing here can tell a read from a delete."; break; }
        done
        set +f ;;
    esac
  done <<EOF
$(segments)
EOF
fi
if [ "$STRICT_PROD_MENTION" = 1 ] && [ -n "$PROD_HIT" ]; then
  hit "command naming $PROD_HIT" "Every command that names the production project needs the owner's confirmation."
fi
# Package scripts: options may come before `run` (npm --prefix functions run deploy:prod).
while IFS= read -r seg; do
  set -f; set -- $seg; set +f
  pm=0; deploy=0
  for tok in "$@"; do
    tok="${tok//\"/}"; tok="${tok//\'/}"
    if [ "$pm" = 0 ]; then
      tok_base "$tok"
      case "$B" in npm|pnpm|yarn|bun) pm=1 ;; esac
      continue
    fi
    isprod=0
    has "$tok" '(^|[^a-z])prod(uction)?([^a-z]|$)' && isprod=1
    case "$tok" in
      -*) ;;
      *deploy*) [ "$isprod" = 1 ] && hit "prod deploy script ($tok)" "This package script deploys to production."
                deploy=1; continue ;;
    esac
    [ "$deploy" = 1 ] && [ "$isprod" = 1 ] && hit "prod deploy script ($tok)" "This deploy script targets production."
  done
done <<EOF
$(segments)
EOF

# --- Kubernetes / Helm / containers ----------------------------------------
if has "$W" "${CW_PRE}kubectl$CW_SUF .*--context[= ][^ ]*prod"; then
  hit "kubectl against prod context" "Runs kubectl against a production cluster."
fi
if has "$W" "${CW_PRE}kubectl$CW_SUF +delete .*--force.*--grace-period=0"; then
  hit "kubectl delete --force --grace-period=0" "Force-deletes resources without graceful shutdown."
fi
if has "$W" "${CW_PRE}helmfile$CW_SUF .*(-e|--environment)[= ]prod"; then
  hit "helmfile prod environment" "Applies a Helm release set to production."
fi
if has "$W" "${CW_PRE}helm$CW_SUF +(upgrade|install) .*prod"; then
  hit "helm upgrade/install to prod" "Changes a production Helm release."
fi
if has "$W" "${CW_PRE}docker$CW_SUF +push +[^ ]+:(prod|production|release-[0-9])"; then
  hit "docker push to a prod tag" "Pushes an image tag that production pulls."
fi

# --- git --------------------------------------------------------------------
PROTECTED_LC=""
for b in $(printf '%s' "$PROTECTED_BRANCHES" | tr ',' ' ' | tr '[:upper:]' '[:lower:]'); do
  case "$b" in '{{'*) b=main ;; esac   # unfilled main-branch placeholder (library master)
  PROTECTED_LC="$PROTECTED_LC $b"
done
PROTECTED_LC="${PROTECTED_LC# }"
is_protected() { case " $PROTECTED_LC " in *" $1 "*) return 0 ;; esac; return 1; }
is_prefix() { case "$2" in "$1"*) return 0 ;; esac; return 1; }
current_branch() {
  local b
  b=$(git -C "$PROJECT_DIR" symbolic-ref --short -q HEAD 2>/dev/null | tr '[:upper:]' '[:lower:]')
  printf '%s\n' "${b:-:unknown}"
}
# Parses a (lowercased) git push segment. Sets P_FORCE, P_DELETE, P_MIRROR (--mirror/--prune),
# P_TARGETS (branches written) and P_DELS (branches deleted); ":unknown" when not knowable.
parse_push() {
  local tok after=0 pos=0 skip=0 endopt=0 all=0 rest c src dst name
  P_FORCE=0; P_DELETE=0; P_MIRROR=0; P_TARGETS=""; P_DELS=""
  set -f; set -- $1; set +f
  for tok in "$@"; do
    tok="${tok//\"/}"; tok="${tok//\'/}"
    if [ "$after" = 0 ]; then [ "$tok" = push ] && after=1; continue; fi
    if [ "$skip" = 1 ]; then skip=0; continue; fi
    if [ "$endopt" = 0 ]; then
      case "$tok" in
        --) endopt=1; continue ;;
        --*)
          # git accepts unambiguous prefixes of long options (--force-w, --del): match by prefix
          name="${tok#--}"; name="${name%%=*}"
          if [ "${#name}" -ge 2 ]; then
            if is_prefix "$name" push-option || is_prefix "$name" repo || is_prefix "$name" receive-pack \
               || is_prefix "$name" exec || is_prefix "$name" recurse-submodules; then
              case "$tok" in *=*) ;; *) skip=1 ;; esac
            elif is_prefix "$name" force-with-lease || is_prefix "$name" force-if-includes || is_prefix "$name" force; then
              P_FORCE=1
            elif is_prefix "$name" delete; then P_DELETE=1
            elif is_prefix "$name" all || is_prefix "$name" branches; then all=1
            elif is_prefix "$name" mirror || is_prefix "$name" prune; then P_MIRROR=1
            fi
          fi
          continue ;;
        -?*)
          rest="${tok#-}"
          while [ -n "$rest" ]; do
            c="${rest%"${rest#?}"}"; rest="${rest#?}"
            case "$c" in
              f) P_FORCE=1 ;;
              d) P_DELETE=1 ;;
              o) [ -z "$rest" ] && skip=1; break ;;
            esac
          done
          continue ;;
      esac
    fi
    pos=$((pos + 1))
    [ "$pos" = 1 ] && continue
    case "$tok" in +*) P_FORCE=1; tok="${tok#+}" ;; esac
    src="$tok"; dst="$tok"
    case "$tok" in *:*) src="${tok%%:*}"; dst="${tok#*:}" ;; esac
    dst="${dst#refs/heads/}"
    case "$dst" in ''|head|@) [ -n "$src" ] && [ "$src" != head ] && [ "$src" != @ ] && dst="${src#refs/heads/}" || dst=$(current_branch) ;; esac
    case "$tok" in *'*'*|:) dst=":unknown" ;; esac
    if [ -z "$src" ] && [ "$tok" != : ]; then P_DELS="$P_DELS $dst"; else P_TARGETS="$P_TARGETS $dst"; fi
  done
  [ "$pos" -le 1 ] && [ "$all" = 0 ] && [ "$P_MIRROR" = 0 ] && P_TARGETS=$(current_branch)
  [ "$all" = 1 ] && P_TARGETS="$P_TARGETS :unknown"
  [ "$P_DELETE" = 1 ] && P_DELS="$P_DELS $P_TARGETS"
  return 0
}
while IFS= read -r seg; do
  unq="${seg//\\//}"; unq="${unq//\"/ }"; unq="${unq//\'/ }"   # sh -c "git push ..." and /usr/bin/git, C:\...\git.exe
  has "$unq" "${CW_PRE}git$CW_SUF( |\$)" || continue
  # git -c / --config-env can set a key that runs a command (alias.x=!..., core.pager, diff.external...).
  set -f; set -- $unq; set +f
  gstate=0
  for t in "$@"; do
    gkey=""
    case "$gstate" in
      0) tok_base "$t"; [ "$B" = git ] && gstate=1; continue ;;
      c) gkey="$t"; gstate=1 ;;
      v) gstate=1; continue ;;
      1) case "$t" in
           -c|--config-env) gstate=c; continue ;;
           --config-env=*) gkey="${t#--config-env=}" ;;
           -C|--git-dir|--work-tree|--namespace|--exec-path|--super-prefix) gstate=v; continue ;;
           -*) continue ;;
           *) break ;;
         esac ;;
    esac
    gkey="${gkey%%=*}"
    case "$gkey" in
      alias.*|core.pager|core.editor|core.sshcommand|core.fsmonitor|core.hookspath|core.askpass|core.gitproxy|\
      pager.*|diff.*|difftool.*|merge.*|mergetool.*|filter.*|credential*|sequence.editor|gpg.*|uploadpack.*|\
      receivepack.*|remote.*|protocol.*|url.*|include*|ssh.*|http.*)
        hit "git -c $gkey" "That git setting runs a command or redirects where git reads and writes; it can do anything." ;;
    esac
  done
  if has "$unq" '(^| )push( |$)'; then
    parse_push "$seg"
    set -f
    if [ "$P_MIRROR" = 1 ]; then
      hit "git push --mirror/--prune" "Overwrites or deletes remote branches wholesale, protected ones ($PROTECTED_LC) included."
    fi
    for t in $P_DELS; do
      if [ "$t" = ":unknown" ]; then
        hit "git push delete (target branch unknown)" "Cannot tell which remote branches this deletes; it may be one of: $PROTECTED_LC. Name the branch."
      elif is_protected "$t"; then
        hit "git push --delete $t" "Deleting a protected branch on the remote destroys shared history."
      fi
    done
    if [ "$P_FORCE" = 1 ]; then
      if [ "$FORCE_PUSH_GUARD" = all ]; then
        hit "git push --force" "Force-pushing rewrites remote history and can destroy other people's work."
      else
        for t in $P_TARGETS; do
          if [ "$t" = ":unknown" ]; then
            hit "git push --force (target branch unknown)" "Cannot tell which branch this force push rewrites; it may be one of: $PROTECTED_LC. Name the branch."
          elif is_protected "$t"; then
            hit "git push --force to $t" "Force-pushing a protected branch rewrites shared history."
          fi
        done
      fi
    fi
    set +f
  fi
  if has "$unq" '(^| )reset( |$)' && has "$unq" '(^| )--hard( |$)'; then
    hit "git reset --hard" "Discards uncommitted work irrecoverably."
  fi
  cl=" $unq "
  if has "$cl" ' clean '; then
    cl=" ${cl#* clean }"
    if has "$cl" ' (--force|-[dfinqx]*f[dfinqx]*)( |$)' && ! has "$cl" ' (--dry-run|-[dfinqx]*n[dfinqx]*)( |$)'; then
      hit "git clean -f" "Deletes untracked (and with -x ignored) files; they cannot be recovered."
    fi
  fi
done <<EOF
$(segments)
EOF

# --- recursive rm outside build/cache dirs ----------------------------------
RM_SAFE_LC=" $(printf '%s' "$RM_SAFE_DIRS" | tr '[:upper:]' '[:lower:]') "
rm_target_safe() {
  local rest="$1" part
  case "/$1/" in */../*) return 1 ;; esac
  while [ -n "$rest" ]; do
    part="${rest%%/*}"
    if [ -n "$part" ]; then
      case "$RM_SAFE_LC" in *" $part "*) return 0 ;; esac
    fi
    [ "$rest" = "$part" ] && break
    rest="${rest#*/}"
  done
  return 1
}
rm_add() { # counts each comma-separated target (PowerShell takes a,b lists)
  local t IFS=,
  set -f
  for t in $1; do
    [ -n "$t" ] || continue
    targets=$((targets + 1)); rm_target_safe "${t//\\//}" || unsafe="$t"
  done
  set +f
}
# PowerShell parameters match by unambiguous prefix (-Rec, -fo); single letters stay rm-style clusters.
ps_param() {
  local n="$1" w; shift
  [ "${#n}" -ge 2 ] || return 1
  for w in "$@"; do is_prefix "$n" "$w" && return 0; done
  return 1
}
while IFS= read -r seg; do
  set -f; set -- $seg; set +f
  case "${1:-}" in echo|printf|write-output|write-host) continue ;; esac
  in_rm=0; verb=""; recursive=0; dry=0; skip=0; prev=""; targets=0; unsafe=""
  for tok in "$@"; do
    tok="${tok//\"/}"; tok="${tok//\'/}"
    if [ "$in_rm" = 0 ]; then
      tok_base "$tok"
      case "$B" in rm|remove-item|ri|rd|rmdir|del|erase) [ "$prev" != git ] && { in_rm=1; verb="$B"; } ;; esac
      prev="$B"; continue
    fi
    [ "$skip" = 1 ] && { skip=0; continue; }
    case "$verb:$tok" in rd:/?|rmdir:/?|del:/?|erase:/?) [ "$tok" = /s ] && recursive=1; continue ;; esac
    case "$tok" in
      --recursive) recursive=1 ;;
      --*) ;;
      -?*)
        name="${tok#-}"; val=""
        case "$name" in *:*) val="${name#*:}"; name="${name%%:*}" ;; esac
        if ps_param "$name" recurse; then
          [ "$val" = '$false' ] || recursive=1
        elif ps_param "$name" whatif || [ "$name" = wi ]; then
          dry=1
        elif ps_param "$name" path literalpath pspath || [ "$name" = lp ]; then
          [ -n "$val" ] && rm_add "$val"
        elif ps_param "$name" include exclude filter credential stream erroraction errorvariable warningaction \
               warningvariable informationaction informationvariable outvariable outbuffer pipelinevariable progressaction; then
          [ -n "$val" ] || skip=1
        elif ps_param "$name" force confirm verbose debug; then
          :
        else
          case "$name" in
            ea|ev|wa|wv|iv|ov|ob|pv|infa|proga) [ -n "$val" ] || skip=1 ;;
            vb|db) ;;
            *r*) recursive=1 ;;
          esac
        fi ;;
      *) rm_add "$tok" ;;
    esac
  done
  if [ "$in_rm" = 1 ] && [ "$recursive" = 1 ] && [ "$dry" = 0 ] && { [ "$targets" = 0 ] || [ -n "$unsafe" ]; }; then
    hit "recursive rm ${unsafe:-<piped targets>}" "Recursive delete outside a build/cache dir ($RM_SAFE_DIRS). Name the exact build/cache directory, or ask the owner."
  fi
done <<EOF
$(segments)
EOF
# find -delete removes everything it matches below its start paths (none given means .).
# Split like segments(), so (find ...) and $(find ...) are found, but keep find's own \( ... \) groups.
find_delete() {
  local seg tok in_find state del targets unsafe src="$SEGSRC" p
  for p in '\(' "'('" '"("'; do src="${src//"$p"/ @lp }"; done
  for p in '\)' "')'" '")"'; do src="${src//"$p"/ @rp }"; done
  while IFS= read -r seg; do
    set -f; set -- $seg; set +f
    case "${1:-}" in echo|printf|write-output|write-host|git) continue ;; esac
    in_find=0; state=opt; targets=0; unsafe=""; del=0
    for tok in "$@"; do
      tok="${tok//\"/}"; tok="${tok//\'/}"; tok="${tok//\\/}"
      if [ "$in_find" = 0 ]; then tok_base "$tok"; [ "$B" = find ] && in_find=1; continue; fi
      case "$state:$tok" in
        skip:*) state=opt; continue ;;
        opt:-h|opt:-l|opt:-p|opt:-o*) continue ;;
        opt:-d) state=skip; continue ;;
      esac
      case "$tok" in
        -delete) del=1; state=expr ;;
        -*|@lp|@rp|'!'|,) state=expr ;;
        *) [ "$state" != expr ] && { state=start; rm_add "$tok"; } ;;
      esac
    done
    if [ "$del" = 1 ] && { [ "$targets" = 0 ] || [ -n "$unsafe" ]; }; then
      hit "find -delete ${unsafe:-.}" "Deletes every match below a path outside a build/cache dir ($RM_SAFE_DIRS). Name the exact build/cache directory, or ask the owner."
    fi
  done <<EOF
$(printf '%s\n' "$src" | tr ';|&(){}`' '\n\n\n\n\n\n\n\n')
EOF
}
L_UNQ="${L//[\"\'\\\`]/}"
case "$L_UNQ" in *find*-delete*) find_delete ;; esac

# --- releases and publishing ------------------------------------------------
if has "$W" "flutter$CW_SUF +build" && has "$L" '--release' && has "$L" '(main_prod\.dart|main\.dart|--flavor[= ](prod|production)( |$))'; then
  hit "flutter build --release (prod entry)" "Builds a production release binary."
fi
if has "$W" "(dart|flutter)$CW_SUF +pub +publish" && ! has "$L" '--dry-run'; then
  hit "pub publish" "pub publish is irreversible once accepted."
fi
if has "$W" "${CW_PRE}npm$CW_SUF +publish( |\$)" && ! has "$L" '--dry-run'; then
  hit "npm publish" "Publishes to the registry; it cannot be unpublished after 72h."
fi
if has "$L" 'semantic-release' && has "$L" '--no-dry-run'; then
  hit "semantic-release --no-dry-run" "Cuts and publishes a real release."
fi

# --- databases --------------------------------------------------------------
if has "$L" '(drop +database|drop +table|truncate +table)'; then
  hit "destructive SQL" "DROP/TRUNCATE removes data irrecoverably."
fi

[ "$PS_LONE_CR" = 1 ] && hit "a carriage return inside a PowerShell command" "PowerShell runs each CR-separated part as its own statement; this hook cannot see where they split. Put each statement on its own line or join them with ;."
[ "$CONT_UNSURE" = 1 ] && hit "a line continuation the hook cannot follow" "A backslash line break next to backticks, \${...}, ((...)), [[...]], case, <(...), an unclosed quote or here-doc, a control character or a CR, or at the end of a comment: the shell may join it into a command this hook never sees. Put the command on one line."
[ "$NAMES_OVERRIDE" = 1 ] && hit "a .claude/.allow-* override file" "Some hooks read these files as a skip or override (protect-* hooks before 2026-11-21); only the user handles them."
[ -z "$MATCHED" ] && exit 0

ask_or_block "protect-prod: $MATCHED. $REASON Approve only if you asked for exactly this command." "BLOCKED by protect-prod: $MATCHED
Reason: $REASON

Command was:
  $CMD_SHOWN

Claude: do not retry this in another form, and never create, copy or edit a .claude/.allow-* file;
no override exists that you can grant. Surface this to the user: say what you wanted to run and why,
then stop. Only the owner approves it: they run the command in their own terminal, or switch this
session to Default or Accept-edits permission mode and ask Claude to retry, and the app asks them."
