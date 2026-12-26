#!/bin/bash
# Builds KeepAwake.app as a universal binary (Apple Silicon + Intel).
# Needs only the Xcode Command Line Tools:  xcode-select --install
set -euo pipefail
cd "$(dirname "$0")"

APP="build/KeepAwake.app"
MIN_OS="13.0"
rm -rf build && mkdir -p build

echo "→ Compiling for Apple Silicon…"
xcrun swiftc -O -parse-as-library -target "arm64-apple-macos$MIN_OS" Sources/*.swift -o build/KeepAwake-arm64
echo "→ Compiling for Intel…"
xcrun swiftc -O -parse-as-library -target "x86_64-apple-macos$MIN_OS" Sources/*.swift -o build/KeepAwake-x86_64

echo "→ Assembling universal app…"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
lipo -create build/KeepAwake-arm64 build/KeepAwake-x86_64 -output "$APP/Contents/MacOS/KeepAwake"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
codesign --force --deep --sign - "$APP"

echo "→ Packaging…"
ditto -c -k --keepParent "$APP" build/KeepAwake.zip
python3 -m venv build/venv
build/venv/bin/pip install --quiet --disable-pip-version-check "dmgbuild==1.6.5"
build/venv/bin/dmgbuild -s installer/dmg_settings.py -D app="$APP" -D here="$PWD/installer" KeepAwake build/KeepAwake.dmg >/dev/null

lipo -info "$APP/Contents/MacOS/KeepAwake"
echo "✓ Done: $APP  (also build/KeepAwake.zip and build/KeepAwake.dmg)"
