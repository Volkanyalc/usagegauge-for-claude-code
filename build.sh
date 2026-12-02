#!/bin/bash
# Builds UsageGauge.app and signs it (ad-hoc by default for local use).
# For Developer ID distribution see DISTRIBUTION.md; for Mac App Store see SUBMISSION.md.
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
APP="$DIR/UsageGauge.app"
SIGN_ID="${1:--}"   # defaults to ad-hoc (-); pass a signing identity for distribution

echo "==> Compiling UsageGauge.swift (swiftc)..."
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
swiftc -O -o "$APP/Contents/MacOS/UsageGauge" "$DIR/UsageGauge.swift" \
  -framework AppKit -framework Foundation -framework UniformTypeIdentifiers

cp "$DIR/Info.plist" "$APP/Contents/Info.plist"
cp "$DIR/usage_statusline.py" "$APP/Contents/Resources/usage_statusline.py"
chmod +x "$APP/Contents/Resources/usage_statusline.py"

echo "==> Signing bundle (with App Sandbox entitlements): $SIGN_ID"
codesign --force --options runtime --entitlements "$DIR/UsageGauge.entitlements" \
  --sign "$SIGN_ID" "$APP"
codesign --verify --verbose "$APP"

echo "==> Done: $APP"
echo "    Run locally:   open \"$APP\""
echo "    Distribution:  see DISTRIBUTION.md or SUBMISSION.md"
