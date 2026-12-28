#!/bin/bash
# Usage: ./build.sh [--install | --zip]
#   (none)     build build/BothDocks.app
#   --install  also copy it to /Applications and launch it
#   --zip      also package it as build/BothDocks.zip
#
# The app is signed with the first code-signing identity in the keychain, or ad hoc when there is none.
set -euo pipefail
cd "$(dirname "$0")"

mode="${1:-}"
case "$mode" in
  ""|--install|--zip) ;;
  *) echo "Usage: ./build.sh [--install | --zip]" >&2; exit 1 ;;
esac

version=$(cat VERSION)
swift build -c release --product BothDocks
app=build/BothDocks.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
cp "$(swift build -c release --show-bin-path)/BothDocks" "$app/Contents/MacOS/"
cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>BothDocks</string>
  <key>CFBundleExecutable</key><string>BothDocks</string>
  <key>CFBundleIdentifier</key><string>io.github.probablyian.both-docks</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$version</string>
  <key>CFBundleVersion</key><string>$version</string>
  <key>LSMinimumSystemVersion</key><string>26.0</string>
  <key>LSUIElement</key><true/>
</dict></plist>
PLIST

identity=$(security find-identity -v -p codesigning | awk '/^ *1\)/ {print $2}')
codesign --force --sign "${identity:--}" "$app"
echo "Built $app"

if [[ "$mode" == "--install" ]]; then
  pkill -x BothDocks || true
  rm -rf /Applications/BothDocks.app
  cp -R "$app" /Applications/
  open /Applications/BothDocks.app
fi

if [[ "$mode" == "--zip" ]]; then
  rm -f build/BothDocks.zip
  ditto -c -k --keepParent "$app" build/BothDocks.zip
  echo "Built build/BothDocks.zip"
fi
