#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

CONFIG="${CONFIG:-release}"
APP="build/Stint.app"

swift build -c "$CONFIG" --product Stint
BIN_DIR="$(swift build -c "$CONFIG" --show-bin-path)"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/Stint" "$APP/Contents/MacOS/Stint"
cp Support/Info.plist "$APP/Contents/Info.plist"
find Support/Resources -type f ! -name .gitkeep -exec cp {} "$APP/Contents/Resources/" \;

detect_identity() {
  security find-identity -v -p codesigning 2>/dev/null | awk -F'"' '/Apple Development|Developer ID Application/ { print $2; exit }'
}

sign_with() {
  codesign --force --sign "$1" "$APP" &
  local pid=$!
  local waited=0
  while kill -0 "$pid" 2>/dev/null; do
    if [ "$waited" -ge 30 ]; then
      kill "$pid" 2>/dev/null || true
      return 1
    fi
    sleep 1
    waited=$((waited + 1))
  done
  wait "$pid"
}

IDENTITY="${STINT_SIGN_IDENTITY:-$(detect_identity)}"
if [ -n "$IDENTITY" ] && sign_with "$IDENTITY"; then
  echo "Signed with: $IDENTITY"
else
  codesign --force --sign - "$APP"
  echo "Signed ad hoc"
fi

codesign --verify --strict "$APP"
echo "Built $APP"
