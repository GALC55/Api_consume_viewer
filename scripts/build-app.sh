#!/usr/bin/env bash
# Build ClaudeUsageBar.app from the SPM executable.
# Usage: ./scripts/build-app.sh [Debug|Release]
#
# Signing identity resolution order:
#   1. CODESIGN_IDENTITY env var (you set it explicitly)
#   2. First "Developer ID Application" identity in the keychain (best — notarizable)
#   3. First "Apple Development" identity in the keychain (good for own Mac)
#   4. Ad-hoc (works locally only, triggers Gatekeeper warnings elsewhere)
set -euo pipefail

CONFIG="${1:-Release}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

echo "→ swift build ($CONFIG)"
swift build -c "$(echo "$CONFIG" | tr '[:upper:]' '[:lower:]')"

BIN_DIR=".build/$(echo "$CONFIG" | tr '[:upper:]' '[:lower:]')"
BIN="$BIN_DIR/ClaudeUsageBar"
if [ ! -x "$BIN" ]; then
  echo "Binary not found at $BIN" >&2
  exit 1
fi

APP_DIR="$ROOT/build/ClaudeUsageBar.app"
rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS"
mkdir -p "$APP_DIR/Contents/Resources"

cp "$BIN" "$APP_DIR/Contents/MacOS/ClaudeUsageBar"
cp "$ROOT/scripts/usage-statusline.sh" "$APP_DIR/Contents/Resources/usage-statusline.sh"
chmod +x "$APP_DIR/Contents/Resources/usage-statusline.sh"

cat > "$APP_DIR/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>ClaudeUsageBar</string>
    <key>CFBundleDisplayName</key><string>Claude Usage</string>
    <key>CFBundleIdentifier</key><string>local.claude.usagebar</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>CFBundleShortVersionString</key><string>0.1.0</string>
    <key>CFBundleExecutable</key><string>ClaudeUsageBar</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>LSMinimumSystemVersion</key><string>13.0</string>
    <key>LSUIElement</key><true/>
    <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

# Resolve signing identity.
if [ -n "${CODESIGN_IDENTITY:-}" ]; then
    IDENTITY="$CODESIGN_IDENTITY"
elif IDENTITY="$(security find-identity -v -p codesigning | awk -F'"' '/Developer ID Application/{print $2; exit}')" && [ -n "$IDENTITY" ]; then
    :
elif IDENTITY="$(security find-identity -v -p codesigning | awk -F'"' '/Apple Development/{print $2; exit}')" && [ -n "$IDENTITY" ]; then
    :
else
    IDENTITY="-"
fi

ENT="$ROOT/ClaudeUsageBar.entitlements"

echo "→ codesign with: $IDENTITY"
if [ "$IDENTITY" = "-" ]; then
    codesign --force --sign - --timestamp=none "$APP_DIR" >/dev/null
else
    codesign --force --deep --options runtime --timestamp \
        --entitlements "$ENT" \
        --sign "$IDENTITY" "$APP_DIR"
fi

echo "✓ Built $APP_DIR"
echo "  Identity: $IDENTITY"
echo "  Launch with:  open '$APP_DIR'"
