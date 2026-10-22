#!/bin/bash
# Builds Release from the current commit and installs it as /Applications/todoBar.app.
set -euo pipefail

BUNDLE_ID="io.github.jinyoo1021.todoBar"
REPO="$(cd "$(dirname "$0")/.." && pwd)"
BUILT_APP="$REPO/build/DerivedData/Build/Products/Release/todoBar.app"

die() { echo "install.sh: $*" >&2; exit 1; }

cd "$REPO"
[ -z "$(git status --porcelain)" ] || die "working tree has uncommitted changes; commit or stash them first."
COMMIT="$(git rev-parse --short HEAD)"

echo "Building Release at $COMMIT..."
xcodebuild -scheme todoBar -configuration Release -derivedDataPath "$REPO/build/DerivedData" clean build -quiet \
  || die "build failed; /Applications/todoBar.app was not touched."
[ -d "$BUILT_APP" ] || die "build produced no app at $BUILT_APP; /Applications/todoBar.app was not touched."
[ "$(defaults read "$BUILT_APP/Contents/Info" CFBundleIdentifier)" = "$BUNDLE_ID" ] \
  || die "built app is not $BUNDLE_ID; /Applications/todoBar.app was not touched."

# Stage the copy first so a failed copy never leaves /Applications without an app.
rm -rf "/Applications/todoBar.app.new"
ditto "$BUILT_APP" "/Applications/todoBar.app.new"

if [ "$(osascript -e "application id \"$BUNDLE_ID\" is running")" = "true" ]; then
  echo "Quitting running todoBar..."
  osascript -e "tell application id \"$BUNDLE_ID\" to quit"
  for _ in $(seq 50); do
    [ "$(osascript -e "application id \"$BUNDLE_ID\" is running")" = "false" ] && break
    sleep 0.2
  done
  [ "$(osascript -e "application id \"$BUNDLE_ID\" is running")" = "false" ] \
    || die "todoBar did not quit; /Applications/todoBar.app was not replaced."
fi

rm -rf "/Applications/todoBar.app"
mv "/Applications/todoBar.app.new" "/Applications/todoBar.app"
open "/Applications/todoBar.app"

VERSION="$(defaults read "/Applications/todoBar.app/Contents/Info" CFBundleShortVersionString)"
echo "Installed todoBar $VERSION ($COMMIT) to /Applications/todoBar.app"
