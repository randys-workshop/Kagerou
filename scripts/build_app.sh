#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="$ROOT/build/Kagerou.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key>
  <string>Kagerou</string>
  <key>CFBundleIdentifier</key>
  <string>com.kagerou.localai</string>
  <key>CFBundleName</key>
  <string>Kagerou</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>1.9.1</string>
  <key>LSUIElement</key>
  <true/>
  <key>NSHighResolutionCapable</key>
  <true/>
</dict>
</plist>
PLIST

cp "$ROOT/app/Resources/Kagerou.png" "$APP/Contents/Resources/Kagerou.png"
cp "$ROOT/app/Resources/Menpo-HD.png" "$APP/Contents/Resources/Menpo-HD.png"
cp "$ROOT/app/Resources/ShadowWolf.png" "$APP/Contents/Resources/ShadowWolf.png"
cp "$ROOT/app/Resources/ShadowWolfEyes.png" "$APP/Contents/Resources/ShadowWolfEyes.png"
cp "$ROOT/recipes/recipes.json" "$APP/Contents/Resources/recipes.json"

swiftc -O -framework AppKit -framework Foundation \
  "$ROOT/app/main.swift" \
  -o "$APP/Contents/MacOS/Kagerou"

echo "Built $APP successfully."
