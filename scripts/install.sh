#!/bin/bash
# Builds Release from the current commit and installs it as /Applications/Lanebar.app.
set -euo pipefail

BUNDLE_ID="io.github.jinyoo1021.Lanebar"
APP="/Applications/Lanebar.app"
# The app's former name. Its app is removed once Lanebar is in place; its data folder is never touched.
OLD_BUNDLE_ID="io.github.jinyoo1021.todoBar"
OLD_APP="/Applications/todoBar.app"
REPO="$(cd "$(dirname "$0")/.." && pwd)"
BUILT_APP="$REPO/build/DerivedData/Build/Products/Release/Lanebar.app"

die() { echo "install.sh: $*" >&2; exit 1; }
bundle_id() { defaults read "$1/Contents/Info" CFBundleIdentifier; }
is_running() { [ "$(osascript -e "application id \"$1\" is running" 2>/dev/null)" = "true" ]; }

quit_app() {
  is_running "$1" || return 0
  echo "Quitting $1..."
  osascript -e "tell application id \"$1\" to quit"
  for _ in $(seq 50); do
    is_running "$1" || return 0
    sleep 0.2
  done
  die "$1 did not quit; nothing in /Applications was replaced."
}

cd "$REPO"
[ -z "$(git status --porcelain)" ] || die "working tree has uncommitted changes; commit or stash them first."
COMMIT="$(git rev-parse --short HEAD)"

echo "Building Release at $COMMIT..."
xcodebuild -scheme todoBar -configuration Release -derivedDataPath "$REPO/build/DerivedData" clean build -quiet \
  || die "build failed; nothing in /Applications was touched."
[ -d "$BUILT_APP" ] || die "build produced no app at $BUILT_APP; nothing in /Applications was touched."
[ "$(bundle_id "$BUILT_APP")" = "$BUNDLE_ID" ] \
  || die "built app is not $BUNDLE_ID; nothing in /Applications was touched."

# Stage the copy first so a failed copy never leaves /Applications without an app.
rm -rf "$APP.new"
ditto "$BUILT_APP" "$APP.new"

# The old app must be gone before Lanebar first opens, so its last change is saved and imported.
quit_app "$OLD_BUNDLE_ID"
quit_app "$BUNDLE_ID"

rm -rf "$APP"
mv "$APP.new" "$APP"
if [ -d "$OLD_APP" ] && [ "$(bundle_id "$OLD_APP")" = "$OLD_BUNDLE_ID" ]; then
  rm -rf "$OLD_APP"
  echo "Removed $OLD_APP (its data folder is kept)."
fi
open "$APP"

VERSION="$(defaults read "$APP/Contents/Info" CFBundleShortVersionString)"
echo "Installed Lanebar $VERSION ($COMMIT) to $APP"
