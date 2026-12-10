#!/bin/bash
# Builds build/BetterSystemSettings.app from the Swift package.
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release
APP="build/BetterSystemSettings.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$(swift build -c release --show-bin-path)/BetterSystemSettings" "$APP/Contents/MacOS/"
cp Support/Info.plist "$APP/Contents/"
cp Support/AppIcon.icns "$APP/Contents/Resources/"
cp -R Support/Localization/*.lproj "$APP/Contents/Resources/"
# Signs for distribution when CODESIGN_IDENTITY names a certificate; otherwise signs for local use only.
if [ -n "${CODESIGN_IDENTITY:-}" ]; then
  codesign --force --options runtime --timestamp --sign "$CODESIGN_IDENTITY" "$APP"
else
  codesign --force --sign - "$APP"
fi
echo "Built $APP"
