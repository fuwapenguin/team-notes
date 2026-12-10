#!/usr/bin/env bash
# Exercises auto-format-ts.sh with real PostToolUse JSON and stubbed local
# prettier/eslint binaries in node_modules/.bin.
# Run: bash .claude/hooks/tests/auto-format-ts.test.sh   (exit 1 if any case fails)
set -u

HOOK_SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/auto-format-ts.sh"
WORK=$(mktemp -d "${HOOK_TEST_TMP:-${TMPDIR:-/tmp}}/auto-format-ts.XXXXXX")
trap 'rm -rf "$WORK"' EXIT
NODE_DIR=$(dirname "$(command -v node 2>/dev/null || echo /nonexistent/node)")
P="$WORK/p"
FN="$P/functions"
FAILED=0

# Built in two parts so an installer filling placeholders leaves it unfilled.
UNFILLED='{''{BACKEND_DIR}''}'

reset() { # $1 = value for BACKEND_DIR ("" sets it to the unfilled placeholder)
  rm -rf "$P"; mkdir -p "$P/.claude/hooks" "$FN/src" "$FN/lib" "$FN/node_modules/.bin" "$P/web"
  sed "s|^BACKEND_DIR=.*|BACKEND_DIR=\"${1:-$UNFILLED}\"|" "$HOOK_SRC" > "$P/.claude/hooks/auto-format-ts.sh"
  grep -q "^BACKEND_DIR=\"${1:-$UNFILLED}\"\$" "$P/.claude/hooks/auto-format-ts.sh" ||
    { echo "  FAIL could not set BACKEND_DIR in $HOOK_SRC"; exit 1; }
  printf '{"name":"fn","scripts":{"lint":"eslint ."}}\n' > "$FN/package.json"
  printf '{"name":"web"}\n' > "$P/web/package.json"
  for f in functions/src/index.ts functions/src/types.d.ts functions/lib/index.js functions/src/util.mjs web/app.js functions/src/readme.md; do
    printf 'export const a = 1\n' > "$P/$f"
  done
  for b in prettier eslint; do
    cat > "$FN/node_modules/.bin/$b" <<EOF
#!/bin/sh
echo "$b \$*" >> "$WORK/calls"
mode=\$(cat "$WORK/eslint_mode" 2>/dev/null)
[ "$b" = prettier ] && exit 0
case "\$mode" in
  remain) case "\$*" in *--fix*) exit 1 ;; esac; echo "src/index.ts  3:1  error  Missing JSDoc comment  require-jsdoc"; exit 1 ;;
  crash) echo "Oops! Something went wrong" >&2; exit 2 ;;
  *) exit 0 ;;
esac
EOF
    chmod +x "$FN/node_modules/.bin/$b"
  done
  echo clean > "$WORK/eslint_mode"
}

payload() {
  node -e 'console.log(JSON.stringify({session_id:"abc",hook_event_name:"PostToolUse",tool_name:"Write",tool_input:{file_path:process.argv[1],content:"x"},tool_response:{success:true}}))' "$1"
}

check() { # expected-exit label json formatted(yes|no) [quiet|loud|-] [path]
  local path="${6:-/usr/bin:/bin:$NODE_DIR}" rc ok=1
  : > "$WORK/calls"
  (cd "$P" && printf '%s' "$3" | PATH="$path" "$BASH" .claude/hooks/auto-format-ts.sh >"$WORK/out" 2>"$WORK/err")
  rc=$?
  [ "$rc" = "$1" ] || ok=0
  if [ "$4" = yes ]; then grep -q '^prettier --write' "$WORK/calls" && grep -q '^eslint --fix' "$WORK/calls" || ok=0
  else [ -s "$WORK/calls" ] && ok=0; fi
  [ "${5:--}" = quiet ] && [ -s "$WORK/err" ] && ok=0
  [ "${5:--}" = loud ] && [ ! -s "$WORK/err" ] && ok=0
  if [ $ok = 1 ]; then echo "  ok   ($rc) $2"; else echo "  FAIL (got $rc; calls: $(tr '\n' ';' < "$WORK/calls")) $2"; sed 's/^/       | /' "$WORK/err" | head -5; FAILED=1; fi
}

echo "auto-format-ts:"
reset
check 0 "clean .ts: prettier + eslint --fix, silent" "$(payload "$FN/src/index.ts")" yes quiet
grep -q '^eslint --rule {"linebreak-style":"off"}' "$WORK/calls" && echo "  ok   second eslint pass runs without --fix" || { echo "  FAIL second pass missing"; FAILED=1; }
check 0 "Windows backslash path" "$(payload "$(cygpath -w "$FN/src/index.ts" 2>/dev/null || echo "$FN/src/index.ts")")" yes quiet
check 0 ".mjs is formatted too" "$(payload "$FN/src/util.mjs")" yes quiet
check 0 "skips .d.ts" "$(payload "$FN/src/types.d.ts")" no quiet
check 0 "skips compiled lib/*.js" "$(payload "$FN/lib/index.js")" no quiet
check 0 "skips non-JS/TS files" "$(payload "$FN/src/readme.md")" no quiet
check 0 "skips a file that does not exist" "$(payload "$FN/src/missing.ts")" no quiet
check 0 "package without local binaries: nothing runs" "$(payload "$P/web/app.js")" no quiet
check 0 "malformed JSON" '{"tool_input":' no quiet

echo remain > "$WORK/eslint_mode"
check 2 "unfixable eslint errors are fed back (exit 2)" "$(payload "$FN/src/index.ts")" yes loud
grep -q 'require-jsdoc' "$WORK/err" && echo "  ok   remaining problems are listed" || { echo "  FAIL output missing"; FAILED=1; }

echo crash > "$WORK/eslint_mode"
check 0 "eslint config crash warns, does not block" "$(payload "$FN/src/index.ts")" yes loud

reset "functions/"
check 0 "BACKEND_DIR filled: file inside is formatted" "$(payload "$FN/src/index.ts")" yes quiet
mkdir -p "$P/tools/node_modules/.bin"; cp "$FN/node_modules/.bin/"* "$P/tools/node_modules/.bin/"
printf '{}\n' > "$P/tools/package.json"; printf 'x\n' > "$P/tools/a.ts"
check 0 "BACKEND_DIR filled: file outside is skipped" "$(payload "$P/tools/a.ts")" no quiet

reset
check 0 "no-node sed fallback still formats" "{\"tool_input\":{\"file_path\":\"$FN/src/index.ts\"}}" yes quiet "/usr/bin:/bin"

exit $FAILED
