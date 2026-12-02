#!/bin/bash
# Builds and signs UsageGauge.app with a Developer ID Application certificate
# (direct distribution outside the Mac App Store, hardened runtime, no sandbox).
#
# Usage:
#   bash build-devid.sh "Developer ID Application: Your Name (TEAMID)"
#
# One-time notarization profile setup:
#   xcrun notarytool store-credentials "UG" \
#     --apple-id "you@example.com" --team-id "TEAMID" --password "app-specific-password"
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
APP="$DIR/UsageGauge.app"
SIGN_ID="${1:?Provide your 'Developer ID Application: ...' signing identity}"

echo "==> Compiling and bundling UsageGauge.app..."
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
swiftc -O -o "$APP/Contents/MacOS/UsageGauge" "$DIR/UsageGauge.swift" \
  -framework AppKit -framework Foundation -framework UniformTypeIdentifiers

cp "$DIR/Info.plist" "$APP/Contents/Info.plist"
cp "$DIR/usage_statusline.py" "$APP/Contents/Resources/usage_statusline.py"
chmod +x "$APP/Contents/Resources/usage_statusline.py"

echo "==> Signing with Developer ID + hardened runtime (non-sandboxed)..."
codesign --force --options runtime --timestamp --sign "$SIGN_ID" "$APP"
codesign --verify --strict --verbose=2 "$APP"

echo "==> Creating archive for notarization..."
ZIP="$DIR/UsageGauge.zip"
rm -f "$ZIP"
ditto -c -k --keepParent "$APP" "$ZIP"

cat <<'EOF'

==> Next step — notarize and staple (assuming keychain profile "UG"):
    xcrun notarytool submit UsageGauge.zip --keychain-profile "UG" --wait
    xcrun stapler staple UsageGauge.app
    spctl -a -vv UsageGauge.app    # should report: accepted, source=Notarized Developer ID
EOF
