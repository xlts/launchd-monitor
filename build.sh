#!/bin/bash
set -e
cd "$(dirname "$0")"
xcrun --find swiftc >/dev/null 2>&1 || { echo "Swift compiler not found. Run: xcode-select --install" >&2; exit 1; }
app="$HOME/Applications/LaunchdMonitor.app"
mkdir -p "$app/Contents/MacOS"
# Some Command Line Tools installs keep a stale module.modulemap that breaks every build.
inc=/Library/Developer/CommandLineTools/usr/include/swift
flags=()
if [ "$(xcode-select -p)" = /Library/Developer/CommandLineTools ] && [ -f "$inc/module.modulemap" ] && [ -f "$inc/bridging.modulemap" ]; then
  tmp=$(mktemp -d)
  trap 'rm -rf "$tmp"' EXIT
  : > "$tmp/empty.modulemap"
  cat > "$tmp/overlay.yaml" <<YAML
{ "version": 0, "roots": [ { "type": "directory", "name": "$inc",
  "contents": [ { "type": "file", "name": "module.modulemap", "external-contents": "$tmp/empty.modulemap" } ] } ] }
YAML
  flags=(-vfsoverlay "$tmp/overlay.yaml" -Xcc -ivfsoverlay -Xcc "$tmp/overlay.yaml")
fi
swiftc -O -target "$(uname -m)-apple-macos13.0" ${flags[@]+"${flags[@]}"} main.swift -o "$app/Contents/MacOS/LaunchdMonitor"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
  <key>CFBundleExecutable</key><string>LaunchdMonitor</string>
  <key>CFBundleIdentifier</key><string>local.launchd-monitor</string>
  <key>CFBundleName</key><string>LaunchdMonitor</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$app"
echo "built $app"
