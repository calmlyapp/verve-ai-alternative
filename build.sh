#!/bin/sh
# Builds "Calmly Open.app" from source. Needs Xcode command line tools (xcode-select --install).
set -e
cd "$(dirname "$0")"
swift build -c release
APP="build/Calmly Open.app"
rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS"
cp .build/release/CalmlyOpen "$APP/Contents/MacOS/CalmlyOpen"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Calmly Open</string>
  <key>CFBundleIdentifier</key><string>website.calmly.open</string>
  <key>CFBundleExecutable</key><string>CalmlyOpen</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>NSSpeechRecognitionUsageDescription</key><string>Calmly turns the interviewer's voice into text on this Mac so it can answer.</string>
  <key>NSScreenCaptureUsageDescription</key><string>Calmly hears the call audio and can read your screen when you ask it to.</string>
</dict></plist>
PLIST
codesign --force --deep --sign - "$APP" >/dev/null 2>&1
echo "Built: $APP"
echo "Open it with: open \"$APP\""
