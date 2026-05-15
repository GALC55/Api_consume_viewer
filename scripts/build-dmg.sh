#!/usr/bin/env bash
# Build ClaudeUsageBar.dmg from the .app bundle.
# Usage: ./scripts/build-dmg.sh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

# Ensure the .app is built and fresh.
./scripts/build-app.sh Release

APP="$ROOT/build/ClaudeUsageBar.app"
DMG="$ROOT/build/ClaudeUsageBar.dmg"
STAGE="$ROOT/build/dmg-stage"

rm -rf "$STAGE" "$DMG"
mkdir -p "$STAGE"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"

VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Contents/Info.plist" 2>/dev/null || echo '0.1.0')"

hdiutil create \
    -volname "Claude Usage" \
    -srcfolder "$STAGE" \
    -ov \
    -format UDZO \
    "$DMG" >/dev/null

rm -rf "$STAGE"

echo "✓ Built $DMG (v$VERSION)"
echo "  Open with:  open '$DMG'"
