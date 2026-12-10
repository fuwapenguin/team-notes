#!/usr/bin/env bash
# Stop hook: runs the Dart/Flutter analyzer when Claude finishes a turn.
# Blocks (exit 2, output on stderr) on error or warning findings; infos pass.
# Silent when clean. A non-zero exit without findings (missing SDK, stale
# pub get, timeout) is reported as a tooling problem and does not block.
# Optional: a baselined project convention checker at tool/check_conventions.dart
# (exit 1 = new violations) runs after a clean analyze and blocks the same way.
#
# Clean-result cache: after a proven clean run, a fingerprint of every analyzer input
# (all .dart/.yaml file contents, pubspec.lock, package_config, convention baselines,
# the file list, the SDK identity, this hook) is stored in .dart_tool/run-analyze/.
# A later stop with the same fingerprint skips the run. It fails closed: no cache when
# the fingerprint cannot be taken completely, when inputs live outside the project
# (analysis_options shapes outside a small allow-list, a plugin whose dependencies are
# not exact versions), when the run went through the fvm shim, or when any input or
# input folder changed during the run. Limit: only a plugin's direct dependencies are
# checked; its own dependencies can still float, so a cached clean can lag a new release
# of one of them until the next audit run. The convention checker is skipped with the
# analyzer, so it may only read files the fingerprint covers (.dart, .yaml, baselines).
# Every RUN_ANALYZE_AUDIT_EVERY-th skip runs in full; an audit that finds issues on an
# unchanged tree switches the cache off (.claude/.run-analyze-disabled).
# RUN_ANALYZE_NO_CACHE=1 forces a full run. Decisions are logged to .dart_tool/run-analyze/log.
set -u

ANALYZE_COMMAND="dart analyze"
case "$ANALYZE_COMMAND" in *"{{"*) ANALYZE_COMMAND="flutter analyze" ;; esac
APP_DIR="."
ANALYZE_TIMEOUT="${RUN_ANALYZE_TIMEOUT:-240}"
AUDIT_EVERY="${RUN_ANALYZE_AUDIT_EVERY:-10}"
CONVENTIONS_SCRIPT="tool/check_conventions.dart"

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

with_timeout() {
  local secs="$1"; shift
  if command -v timeout >/dev/null 2>&1; then timeout "$secs" "$@"; else "$@"; fi
}

[ "$(json_get stop_hook_active)" = "true" ] && exit 0

HOOK_FILE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/$(basename "${BASH_SOURCE[0]}")"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
DISABLED_FLAG="$ROOT/.claude/.run-analyze-disabled"
cd "$ROOT/$APP_DIR" 2>/dev/null || exit 0
[ -f pubspec.yaml ] || exit 0

PINNED=0
{ [ -f .fvmrc ] || [ -f .fvm/fvm_config.json ]; } && PINNED=1

# The pinned SDK's dart binary, not `fvm.bat dart`: the shim returns 0 whatever dart returned.
PINNED_DART=""
if [ "$PINNED" = 1 ]; then
  for candidate in .fvm/flutter_sdk/bin/cache/dart-sdk/bin/dart.exe .fvm/flutter_sdk/bin/cache/dart-sdk/bin/dart; do
    if [ -x "$candidate" ]; then PINNED_DART="./$candidate"; break; fi
  done
fi

# fvm only when the project pins a version; fvm without a pin can pick another SDK.
set -- $ANALYZE_COMMAND
case "$1" in
  flutter|dart)
    if [ "$1" = dart ] && [ -n "$PINNED_DART" ]; then
      shift; set -- "$PINNED_DART" "$@"
    elif [ "$PINNED" = 1 ]; then
      if command -v fvm.bat >/dev/null 2>&1; then set -- fvm.bat "$@"
      elif command -v fvm >/dev/null 2>&1; then set -- fvm "$@"
      fi
    fi
    ;;
esac
command -v "$1" >/dev/null 2>&1 || [ -x "$1" ] || exit 0

CACHE_DIR=".dart_tool/run-analyze"
HASHER=""
if command -v sha1sum >/dev/null 2>&1; then HASHER="sha1sum"
elif command -v shasum >/dev/null 2>&1; then HASHER="shasum"
fi

log_line() {
  mkdir -p "$CACHE_DIR" 2>/dev/null || return 0
  printf '%s %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*" >> "$CACHE_DIR/log" 2>/dev/null || true
  if [ "$(wc -c < "$CACHE_DIR/log" 2>/dev/null || echo 0)" -gt 200000 ]; then
    tail -n 1000 "$CACHE_DIR/log" > "$CACHE_DIR/log.$$" 2>/dev/null && mv -f "$CACHE_DIR/log.$$" "$CACHE_DIR/log" 2>/dev/null
  fi
}

prune_build() { # build/ is pruned only where the analyzer excludes all of it
  grep -qE '^[[:space:]]*-[[:space:]]*["'"'"']?build/?(\*\*)?["'"'"']?[[:space:]]*$' analysis_options.yaml 2>/dev/null
}

list_inputs() { # find over the project, minus tool and VCS dirs; arguments = find predicates
  if prune_build; then
    find . \( -path ./.git -o -path ./.dart_tool -o -path ./.fvm -o -path ./build -o -name node_modules \) -prune -o "$@"
  else
    find . \( -path ./.git -o -path ./.dart_tool -o -path ./.fvm -o -name node_modules \) -prune -o "$@"
  fi
}

input_names() { list_inputs -type f \( -name '*.dart' -o -name '*.yaml' -o -name '*.yml' -o -name 'pubspec.lock' -o -name '*baseline*.json' \) "$@"; }

# $1 = analyzer binary. The version files next to the binary that runs must exist; the
# fvm pin files are added on top. Fails when the running SDK cannot be identified.
sdk_identity() {
  local found=0 f dir
  dir=$(dirname "$(command -v "$1" 2>/dev/null || echo /nonexistent/x)")
  for f in "$dir/cache/flutter.version.json" "$dir/cache/dart-sdk/version" "$dir/../version"; do
    [ -f "$f" ] && { printf 'sdk: %s\n' "$(cat "$f")"; found=1; }
  done
  [ "$found" = 1 ] || return 1
  for f in .fvmrc .fvm/fvm_config.json .fvm/flutter_sdk/bin/cache/flutter.version.json .fvm/flutter_sdk/bin/cache/dart-sdk/version; do
    [ -f "$f" ] && printf '%s: %s\n' "$f" "$(cat "$f")"
  done
  return 0
}

safe_rel_path() { # $1 = path; true for a plain relative path with no `..` in it
  case "$1" in ''|/*|[A-Za-z]:*|*..*|\[*|\{*|*\\*) return 1 ;; esac
  return 0
}

unquote() { local v="$1"; v="${v#[\"\']}"; v="${v%[\"\']}"; printf '%s' "$v"; }

# Every dependency of an in-project analyzer plugin must be one exact version: the analysis
# server resolves them itself, so a range would pull in new releases the fingerprint cannot see.
plugin_pinned() { # $1 = plugin dir
  [ -f "$1/pubspec.yaml" ] || return 1
  awk '
    /^(dependencies|dependency_overrides):/ { inb=1; v=$0; sub(/^[^:]*:[ \t]*/, "", v); sub(/[ \t]*#.*/, "", v); if (v != "" && v != "{}") { bad=1; exit } next }
    inb && /^[^ \t#]/ { inb=0 }
    inb && /^[ \t]*(#|$)/ { next }
    inb {
      line=$0; sub(/^[ \t]*/, "", line); sub(/[ \t]+#.*/, "", line)
      v=line; sub(/^[^:]*:[ \t]*/, "", v); gsub(/["\047]/, "", v)
      if (v !~ /^[0-9]+\.[0-9]+\.[0-9]+([-+][0-9A-Za-z.+-]+)?$/) { bad=1; exit }
    }
    END { exit bad }
  ' "$1/pubspec.yaml"
}

# Allow-list over analysis_options files: anything this does not recognise refuses the cache.
options_outside() { # $1 = options file; prints the reason when it reaches outside the fingerprint
  local file="$1" dir line v p
  dir=$(dirname "$file")
  while IFS= read -r line; do
    v="${line#*include:}"; v="${v%%#*}"; v="${v#"${v%%[![:space:]]*}"}"; v="${v%"${v##*[![:space:]]}"}"; v=$(unquote "$v")
    case "$v" in
      package:*) ;;
      *) safe_rel_path "$v" || { echo "$file: include not a package: or in-project path: '${v:-<list>}'"; return 0; } ;;
    esac
  done < <(grep -E '^[[:space:]]*include:' "$file")
  local plugins
  plugins=$(awk '
    /^plugins:/ { inb=1; v=$0; sub(/^plugins:[ \t]*/, "", v); sub(/[ \t]*#.*/, "", v); if (v != "") { print "BAD inline plugins map"; exit } next }
    inb && /^[^ \t#]/ { inb=0 }
    inb && /^[ \t]*(#|$)/ { next }
    inb {
      match($0, /^[ \t]*/); ind=RLENGTH
      line=$0; sub(/^[ \t]*/, "", line); sub(/[ \t]+#.*/, "", line)
      key=line; sub(/:.*/, "", key); v=line; sub(/^[^:]*:[ \t]*/, "", v)
      if (base == "") base=ind
      if (ind == base) {
        if (name != "" && path == "") { print "BAD plugin without path: " name; exit }
        name=key; path=""; sub_ind=""
        if (v != "") { print "BAD plugin by version: " name; exit }
        next
      }
      if (sub_ind == "") sub_ind=ind
      if (ind == sub_ind) {
        if (key == "path") path=v
        else if (key == "version") { print "BAD plugin by version: " name; exit }
        if (key == "path") print "PATH " v
      }
    }
    END { if (name != "" && path == "") print "BAD plugin without path: " name }
  ' "$file")
  while IFS= read -r line; do
    case "$line" in
      "BAD "*) echo "$file: ${line#BAD }"; return 0 ;;
      "PATH "*)
        p=$(unquote "${line#PATH }")
        safe_rel_path "$p" || { echo "$file: plugin path outside the project: $p"; return 0; }
        plugin_pinned "$dir/$p" || { echo "$file: plugin $p has a dependency that is not one exact version"; return 0; }
        ;;
    esac
  done <<< "$plugins"
  return 1
}

# Inputs the fingerprint cannot see make a cached result unprovable; prints the reason.
outside_input() {
  [ -f pubspec.lock ] || { echo "no local pubspec.lock"; return 0; }
  if [ -f .dart_tool/package_config.json ]; then
    local uri
    while IFS= read -r uri; do
      case "$uri" in
        file:*/Pub/Cache/*|file:*/.pub-cache/*|file:*/fvm/versions/*)
          case "$uri" in *"/../"*) echo "package outside the project: $uri"; return 0 ;; esac ;;
        ../) ;;
        ../*) safe_rel_path "${uri#../}" || { echo "package outside the project: $uri"; return 0; } ;;
        *) echo "package outside the project: $uri"; return 0 ;;
      esac
    done < <(grep -oE '"rootUri"[[:space:]]*:[[:space:]]*"[^"]*"' .dart_tool/package_config.json | sed -E 's/.*:[[:space:]]*"//; s/"$//')
  fi
  local opts reason
  while IFS= read -r opts; do
    [ -n "$opts" ] || continue
    reason=$(options_outside "$opts") && { echo "$reason"; return 0; }
  done < <(list_inputs -type f -name 'analysis_options*.yaml' -print 2>/dev/null)
  local link
  link=$(list_inputs -type l ! -path '*/.plugin_symlinks/*' -print 2>/dev/null | head -n 1)
  [ -n "$link" ] && { echo "symlink the fingerprint cannot follow: $link"; return 0; }
  return 1
}

# Prints the fingerprint, or nothing (with a log line) when it cannot be taken completely.
fingerprint() {
  [ -n "$HASHER" ] || { log_line "no cache: no sha1sum/shasum"; return 0; }
  local reason sdk listing paths content hook pkg=""
  reason=$(outside_input) && { log_line "no cache: $reason"; return 0; }
  sdk=$(sdk_identity "$1") || { log_line "no cache: SDK version unknown"; return 0; }
  listing=$(set -o pipefail; list_inputs -type f -print | LC_ALL=C sort) || { log_line "no cache: file listing failed"; return 0; }
  printf '%s\n' "$listing" | grep -qx './pubspec.yaml' || { log_line "no cache: file listing incomplete"; return 0; }
  paths=$(printf '%s\n' "$listing" | "$HASHER") || return 0
  content=$(set -o pipefail; input_names -print0 | LC_ALL=C sort -z | xargs -0 "$HASHER" | "$HASHER") || { log_line "no cache: hashing inputs failed"; return 0; }
  hook=$("$HASHER" "$HOOK_FILE") || return 0
  if [ -f .dart_tool/package_config.json ]; then pkg=$("$HASHER" .dart_tool/package_config.json) || return 0; fi
  printf 'command %s\n%s\n%s\n%s\n%s\n%s\n' "$*" "$sdk" "$paths" "$content" "$hook" "$pkg" | "$HASHER" | cut -d' ' -f1
}

write_state() { # $1 = file, $2 = value; atomic so a parallel session never reads half a file
  mkdir -p "$CACHE_DIR" 2>/dev/null || return 0
  printf '%s\n' "$2" > "$CACHE_DIR/$1.$$" 2>/dev/null && mv -f "$CACHE_DIR/$1.$$" "$CACHE_DIR/$1" 2>/dev/null
}

read_state() { cat "$CACHE_DIR/$1" 2>/dev/null; }

CACHE_ON=1
[ "${RUN_ANALYZE_NO_CACHE:-}" = 1 ] && CACHE_ON=0
[ -f "$DISABLED_FLAG" ] && CACHE_ON=0
# The fvm shim returns 0 whatever ran, so a crashed run would look clean.
case "$(basename "$1")" in fvm|fvm.bat) CACHE_ON=0 ;; esac

FP_BEFORE=""
AUDIT=0
MARKER=""
trap '[ -n "$MARKER" ] && rm -f "$MARKER"' EXIT
if [ "$CACHE_ON" = 1 ]; then
  # Made before the first fingerprint, so nothing written while it is taken can slip between.
  if mkdir -p "$CACHE_DIR" 2>/dev/null; then
    MARKER="$CACHE_DIR/run.$$"
    : > "$MARKER" 2>/dev/null || MARKER=""
  fi
  FP_BEFORE=$(fingerprint "$@")
  if [ -n "$FP_BEFORE" ] && [ "$FP_BEFORE" = "$(read_state clean)" ]; then
    SKIPS=$(read_state skips); case "$SKIPS" in ''|*[!0-9]*) SKIPS=0 ;; esac
    SKIPS=$((SKIPS + 1))
    if [ "$SKIPS" -lt "$AUDIT_EVERY" ]; then
      write_state skips "$SKIPS"
      log_line "skip fingerprint=$FP_BEFORE skips=$SKIPS"
      exit 0
    fi
    AUDIT=1
    write_state skips 0
    log_line "audit fingerprint=$FP_BEFORE (skip $SKIPS of $AUDIT_EVERY runs in full)"
  fi
fi

# True when the tree is provably the one the analyzer read: same fingerprint, no input
# written since the marker (an edit undone mid-run, e.g. stash + pop), and no folder that
# holds inputs changed (a file created and deleted again mid-run).
tree_unchanged() {
  [ -n "$FP_BEFORE" ] && [ -n "$MARKER" ] && [ -f "$MARKER" ] || return 1
  local newer d
  newer=$(input_names \( -newer "$MARKER" -o -cnewer "$MARKER" \) -print 2>/dev/null | head -n 1)
  [ -z "$newer" ] || return 1
  while IFS= read -r d; do
    [ -n "$d" ] && [ "$d" -nt "$MARKER" ] && return 1
  done < <(input_names -print 2>/dev/null | awk '{ n=split($0, a, "/"); p=a[1]; print p; for (i=2; i<n; i++) { p=p "/" a[i]; print p } }' | LC_ALL=C sort -u)
  [ "$(fingerprint "$@")" = "$FP_BEFORE" ]
}

forget_clean() { rm -f "$CACHE_DIR/clean" 2>/dev/null; write_state skips 0; }

# An audit that finds issues on an unchanged tree means the fingerprint missed an input.
audit_found_issues() {
  [ "$AUDIT" = 1 ] || return 0
  if tree_unchanged "$@"; then
    mkdir -p "$(dirname "$DISABLED_FLAG")" 2>/dev/null && : > "$DISABLED_FLAG"
    log_line "AUDIT MISMATCH: cached clean but the full run found issues; cache disabled"
    echo "run-analyze: the clean-result cache was wrong (an audit run found issues). Cache disabled; delete $DISABLED_FLAG after fixing the fingerprint." >&2
  else
    log_line "audit found issues, but the tree changed during the run; cache kept on"
  fi
}

remember_clean() {
  [ "$CACHE_ON" = 1 ] && [ -n "$FP_BEFORE" ] || return 0
  if tree_unchanged "$@"; then
    write_state clean "$FP_BEFORE"
    log_line "clean cached fingerprint=$FP_BEFORE"
  else
    forget_clean
    log_line "clean not cached: the tree changed while the analyzer ran"
  fi
}

OUTPUT=$(with_timeout "$ANALYZE_TIMEOUT" "$@" 2>&1)
CODE=$?

if [ "$CODE" -eq 124 ]; then
  forget_clean
  log_line "timeout after ${ANALYZE_TIMEOUT}s"
  echo "run-analyze: '$*' timed out after ${ANALYZE_TIMEOUT}s; not blocking." >&2
  exit 0
fi

FINDINGS=$(printf '%s\n' "$OUTPUT" | grep -E '^[[:space:]]*(error|warning)[[:space:]]+(•|-|·)[[:space:]]|(error|warning) - ' || true)

if [ -n "$FINDINGS" ]; then
  forget_clean
  audit_found_issues "$@"
  log_line "findings (exit $CODE)"
  cat >&2 <<EOF
run-analyze: '$*' reported errors or warnings. Fix them before finishing.
(exit code: $CODE)

$OUTPUT
EOF
  exit 2
fi

if [ "$CODE" -ne 0 ] && ! printf '%s\n' "$OUTPUT" | grep -qE '^[[:space:]]*info[[:space:]]+(•|-|·)[[:space:]]|info - '; then
  forget_clean
  log_line "tooling problem (exit $CODE)"
  echo "run-analyze: '$*' exited $CODE without a parseable finding; treating it as a tooling problem, not blocking." >&2
  printf '%s\n' "$OUTPUT" | tail -n 40 >&2
  exit 0
fi

# Only the analyzer's own summary proves the run finished; silence could be a crash.
PROVEN_CLEAN=0
printf '%s\n' "$OUTPUT" | grep -qE 'No issues found|[0-9]+ issues? found' && PROVEN_CLEAN=1

if [ -f "$CONVENTIONS_SCRIPT" ]; then
  DART_CMD=(dart)
  if [ -n "$PINNED_DART" ]; then DART_CMD=("$PINNED_DART")
  elif [ "$PINNED" = 1 ]; then
    if command -v fvm.bat >/dev/null 2>&1; then DART_CMD=(fvm.bat dart)
    elif command -v fvm >/dev/null 2>&1; then DART_CMD=(fvm dart)
    fi
  fi
  case "$(basename "${DART_CMD[0]}")" in fvm|fvm.bat) PROVEN_CLEAN=0 ;; esac
  CONV_OUTPUT=$(with_timeout "$ANALYZE_TIMEOUT" "${DART_CMD[@]}" run "$CONVENTIONS_SCRIPT" 2>&1)
  CONV_CODE=$?
  if [ "$CONV_CODE" -eq 1 ]; then
    forget_clean
    audit_found_issues "$@"
    log_line "convention violations"
    cat >&2 <<EOF
run-analyze: new project convention violations ($CONVENTIONS_SCRIPT). Fix them before finishing.

$CONV_OUTPUT
EOF
    exit 2
  fi
  if [ "$CONV_CODE" -ne 0 ]; then
    forget_clean
    log_line "convention checker tooling problem (exit $CONV_CODE)"
    exit 0
  fi
fi

if [ "$PROVEN_CLEAN" = 1 ]; then
  remember_clean "$@"
else
  forget_clean
  log_line "clean not cached: no analyzer summary in the output"
fi
exit 0
