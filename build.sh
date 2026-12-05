#!/bin/sh
# Builds Ear.app (menu-bar icon) with ear.sh inside it, into $APP_DIR (default ~/Applications).
set -eu
cd "$(dirname "$0")"
APP=${APP_DIR:-$HOME/Applications}/Ear.app
rm -rf "$APP" && mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
swiftc -O -o "$APP/Contents/MacOS/Ear" EarBar.swift
cp ear.sh "$APP/Contents/Resources/ear.sh"
cat >"$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.github.snehankekre.ear</string>
<key>CFBundleName</key><string>Ear</string>
<key>CFBundleExecutable</key><string>Ear</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSUIElement</key><true/>
<key>NSMicrophoneUsageDescription</key><string>Ear keeps a 3-hour rolling recording and transcribes only what you ask for.</string>
</dict></plist>
PLIST
codesign --force --sign - "$APP"
echo "built $APP"
