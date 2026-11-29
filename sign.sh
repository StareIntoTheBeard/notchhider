#!/bin/bash
# Signs, notarizes and zips NotchHider.app for distribution. Run build.sh first.
#
# One-time setup:
#   1. Install a "Developer ID Application" certificate in your login keychain
#      (Xcode > Settings > Accounts > Manage Certificates, or developer.apple.com).
#   2. Store notarization credentials (app-specific password from appleid.apple.com):
#        xcrun notarytool store-credentials notchhider-notary \
#          --apple-id you@example.com --team-id TEAMID --password xxxx-xxxx-xxxx-xxxx
#
# Usage:
#   IDENTITY="Developer ID Application: Your Name (TEAMID)" bash sign.sh
set -e
cd "$(dirname "$0")"
: "${IDENTITY:?Set IDENTITY to your Developer ID Application certificate name}"
PROFILE="${PROFILE:-notchhider-notary}"
APP=NotchHider.app
SHIM="$APP/Contents/Helpers/NotchShim.app"

[ -d "$APP" ] || { echo "Run build.sh first"; exit 1; }
pkill -x NotchHider 2>/dev/null || true
pkill -x NotchShim 2>/dev/null || true

# Sign inside-out: helper first, then the outer app, with hardened runtime + timestamp.
codesign --force --timestamp --options runtime --sign "$IDENTITY" "$SHIM"
codesign --force --timestamp --options runtime --sign "$IDENTITY" "$APP"
codesign --verify --deep --strict --verbose=2 "$APP"

# Notarize.
ditto -c -k --keepParent "$APP" NotchHider-notarize.zip
xcrun notarytool submit NotchHider-notarize.zip --keychain-profile "$PROFILE" --wait
rm NotchHider-notarize.zip

# Staple the ticket and make the distributable zip.
xcrun stapler staple "$APP"
xcrun stapler validate "$APP"
ditto -c -k --keepParent "$APP" NotchHider.zip
spctl --assess --type execute --verbose "$APP"
echo "Done: NotchHider.zip is ready to share."
