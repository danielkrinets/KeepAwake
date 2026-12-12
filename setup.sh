#!/bin/bash
# One command on your Mac: build the app, install it to /Applications,
# and publish this folder as a PRIVATE GitHub repo.
set -euo pipefail
cd "$(dirname "$0")"

xcode-select -p >/dev/null 2>&1 || { echo "Install Command Line Tools first: xcode-select --install"; exit 1; }

./build.sh
rm -rf /Applications/KeepAwake.app
cp -R build/KeepAwake.app /Applications/
echo "✓ Installed to /Applications/KeepAwake.app"

if ! command -v gh >/dev/null; then
  if command -v brew >/dev/null; then brew install gh; else echo "Install GitHub CLI: https://cli.github.com"; exit 1; fi
fi
gh auth status >/dev/null 2>&1 || gh auth login

if [ ! -d .git ]; then
  git init -q -b main
  git add -A
  git commit -q -m "KeepAwake 1.0.0"
fi
if ! git remote get-url origin >/dev/null 2>&1; then
  gh repo create KeepAwake --private --source=. --remote=origin --push \
    --description "Keep your Mac awake with the lid closed. Universal menu bar app."
else
  git push -u origin main
fi
echo "✓ Private repo: $(gh repo view --json url -q .url)"
open /Applications/KeepAwake.app
