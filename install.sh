#!/bin/bash
# Builds KeepAwake from source and installs it to /Applications, replacing any older version.
set -euo pipefail
cd "$(dirname "$0")"

xcode-select -p >/dev/null 2>&1 || { echo "Install Command Line Tools first: xcode-select --install"; exit 1; }

./build.sh
osascript -e 'quit app id "app.keepawake.KeepAwake"' >/dev/null 2>&1 || true
for _ in 1 2 3 4 5 6 7 8 9 10; do pgrep -x KeepAwake >/dev/null || break; sleep 0.5; done
rm -rf /Applications/KeepAwake.app
ditto build/KeepAwake.app /Applications/KeepAwake.app
open /Applications/KeepAwake.app
echo "✓ Installed to /Applications/KeepAwake.app"
