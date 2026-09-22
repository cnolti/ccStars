#!/bin/zsh
# Baut ccStars.app neben dieser Datei (swiftc aus Xcode/CLT).
set -e
cd "$(dirname "$0")"
APP=ccStars.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>de.noltensmeier.ccStars</string>
  <key>CFBundleName</key><string>ccStars</string>
  <key>CFBundleDisplayName</key><string>ccStars</string>
  <key>CFBundleExecutable</key><string>ccStars</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
  <key>NSAppleEventsUsageDescription</key><string>ccStars steuert iTerm2, um Claude-Sessions zu oeffnen oder zu fokussieren.</string>
  <key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
swiftc -O -framework Cocoa -o "$APP/Contents/MacOS/ccStars" ccStars.swift
# Mit echter Identitaet signieren, sonst aendert sich der cdhash bei jedem Build und macOS
# fragt die Automation-Freigabe (iTerm steuern) nach jedem Neubau erneut ab.
IDENTITY=$(security find-identity -v -p codesigning 2>/dev/null | grep -o '"Apple Development: [^"]*"' | head -1 | tr -d '"')
if [ -n "$IDENTITY" ]; then
  codesign --force --sign "$IDENTITY" "$APP" && echo "signiert: $IDENTITY"
else
  codesign --force --sign - "$APP" && echo "ad-hoc signiert (TCC-Freigabe nach Neubau ggf. erneut)"
fi
echo "gebaut: $(pwd)/$APP"
