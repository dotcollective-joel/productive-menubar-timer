#!/usr/bin/env bash
# Builds ProductiveTimer via SwiftPM and wraps the executable into a .app bundle
# so that LSUIElement (menu-bar-only, no Dock icon) takes effect.
set -euo pipefail

CONFIG="${1:-release}"
APP_NAME="ProductiveTimer"
APP_BUNDLE="${APP_NAME}.app"
ROOT="$(cd "$(dirname "$0")" && pwd)"

cd "$ROOT"

echo "→ swift build -c $CONFIG"
swift build -c "$CONFIG"

BIN_PATH="$(swift build -c "$CONFIG" --show-bin-path)"
EXECUTABLE="$BIN_PATH/$APP_NAME"

if [[ ! -x "$EXECUTABLE" ]]; then
    echo "Executable not found at $EXECUTABLE" >&2
    exit 1
fi

echo "→ Assembling $APP_BUNDLE"
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

cp "$EXECUTABLE" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
cp Resources/Info.plist "$APP_BUNDLE/Contents/Info.plist"

# Ad-hoc sign so Gatekeeper allows local launch
codesign --force --sign - "$APP_BUNDLE" >/dev/null 2>&1 || true

echo "✓ $APP_BUNDLE"
echo "  open $APP_BUNDLE"
