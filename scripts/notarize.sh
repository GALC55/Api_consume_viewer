#!/usr/bin/env bash
# Notarize ClaudeUsageBar.dmg with Apple's notary service.
#
# Prerequisites:
#   - Apple Developer Program membership ($99/yr)
#   - "Developer ID Application" cert installed in keychain
#   - App-specific password for your Apple ID (https://appleid.apple.com)
#   - One-time keychain profile:
#       xcrun notarytool store-credentials notary-profile \
#         --apple-id "you@example.com" \
#         --team-id "ABCD123XYZ" \
#         --password "xxxx-xxxx-xxxx-xxxx"
#
# Usage:  NOTARY_PROFILE=notary-profile ./scripts/notarize.sh
set -euo pipefail

PROFILE="${NOTARY_PROFILE:-notary-profile}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DMG="$ROOT/build/ClaudeUsageBar.dmg"
APP="$ROOT/build/ClaudeUsageBar.app"

if [ ! -f "$DMG" ]; then
    echo "Build the DMG first:  ./scripts/build-dmg.sh" >&2
    exit 1
fi

# Sanity check: app must be signed with "Developer ID Application" for notarization to succeed.
ID="$(codesign -dvv "$APP" 2>&1 | awk -F'=' '/Authority/{print $2; exit}')"
case "$ID" in
    "Developer ID Application"*) ;;
    *) echo "App is signed with '$ID' but notarization requires 'Developer ID Application'." >&2
       echo "Re-sign by exporting CODESIGN_IDENTITY before building, e.g.:" >&2
       echo "  CODESIGN_IDENTITY='Developer ID Application: Your Name (TEAMID)' ./scripts/build-dmg.sh" >&2
       exit 2 ;;
esac

echo "→ Submitting $DMG to Apple notary"
xcrun notarytool submit "$DMG" \
    --keychain-profile "$PROFILE" \
    --wait

echo "→ Stapling ticket to DMG"
xcrun stapler staple "$DMG"

echo "→ Stapling ticket to .app and re-packaging DMG"
xcrun stapler staple "$APP"
./scripts/build-dmg.sh >/dev/null

echo "✓ Notarized: $DMG"
echo "  Verify:  spctl -a -t open --context context:primary-signature -v '$DMG'"
