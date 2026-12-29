#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
APP=build/Eksen.app
rm -rf build
mkdir -p "$APP/Contents/MacOS"
swiftc -swift-version 5 Sources/Song.swift Checks/main.swift -o build/checks
build/checks
for arch in arm64 x86_64; do
  swiftc -swift-version 5 -O -parse-as-library -target "$arch-apple-macos14" Sources/*.swift -o "build/Eksen-$arch"
done
lipo -create build/Eksen-arm64 build/Eksen-x86_64 -output "$APP/Contents/MacOS/Eksen"
cat > "$APP/Contents/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>Eksen</string>
<key>CFBundleIdentifier</key><string>local.eksen-player</string>
<key>CFBundleName</key><string>Eksen</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
P
if [ -s .client-id ]; then
  plutil -insert SpotifyClientID -string "$(tr -d '[:space:]' < .client-id)" "$APP/Contents/Info.plist"
fi
codesign --force -s - "$APP"
echo "Hazır: $PWD/$APP"
