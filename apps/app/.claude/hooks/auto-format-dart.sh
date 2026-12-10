#!/usr/bin/env bash
# PostToolUse (Edit|Write|MultiEdit): runs `dart format` on the edited .dart file.
# Page width comes from analysis_options.yaml (formatter: page_width). Skips
# generated and vendored code. Silent on success; a failure warns, never blocks.
set -u

FORMAT_TIMEOUT=60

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

FILE_PATH=$(json_get tool_input.file_path)
[ -z "$FILE_PATH" ] && FILE_PATH=$(json_get tool_input.path)
[ -z "$FILE_PATH" ] && exit 0
FILE_PATH="${FILE_PATH//\\//}"

case "$FILE_PATH" in
  *.dart) ;;
  *) exit 0 ;;
esac
case "$FILE_PATH" in
  *.g.dart|*.freezed.dart|*.mocks.dart|*.gr.dart|*/app_localizations*.dart) exit 0 ;;
  */third_party/*|third_party/*|*/.dart_tool/*|*/build/*) exit 0 ;;
esac
[ -f "$FILE_PATH" ] || exit 0

PKG_DIR=$(dirname "$FILE_PATH")
while [ ! -f "$PKG_DIR/pubspec.yaml" ]; do
  PARENT=$(dirname "$PKG_DIR")
  { [ "$PARENT" = "$PKG_DIR" ] || [ "$PARENT" = "." ]; } && { PKG_DIR=""; break; }
  PKG_DIR="$PARENT"
done

# The pinned SDK's own dart first: same SDK as `fvm dart`, without the wrapper's start-up and exit-code loss.
CMD=(dart)
PINNED=0
[ -n "$PKG_DIR" ] && { [ -f "$PKG_DIR/.fvmrc" ] || [ -f "$PKG_DIR/.fvm/fvm_config.json" ]; } && PINNED=1
PINNED_DART=""
for candidate in .fvm/flutter_sdk/bin/cache/dart-sdk/bin/dart.exe .fvm/flutter_sdk/bin/cache/dart-sdk/bin/dart; do
  if [ "$PINNED" = 1 ] && [ -x "$PKG_DIR/$candidate" ]; then PINNED_DART="$(cd "$PKG_DIR" && pwd)/$candidate"; break; fi
done
if [ -n "$PINNED_DART" ]; then
  CMD=("$PINNED_DART")
elif [ "$PINNED" = 1 ]; then
  if command -v fvm.bat >/dev/null 2>&1; then CMD=(fvm.bat dart)
  elif command -v fvm >/dev/null 2>&1; then CMD=(fvm dart)
  fi
fi
command -v "${CMD[0]}" >/dev/null 2>&1 || exit 0

[ -n "$PKG_DIR" ] && cd "$PKG_DIR"
if command -v timeout >/dev/null 2>&1; then
  OUT=$(timeout "$FORMAT_TIMEOUT" "${CMD[@]}" format "$FILE_PATH" 2>&1)
else
  OUT=$("${CMD[@]}" format "$FILE_PATH" 2>&1)
fi
if [ $? -ne 0 ]; then
  echo "auto-format-dart: dart format failed on $FILE_PATH" >&2
  printf '%s\n' "$OUT" | tail -n 20 >&2
fi
exit 0
