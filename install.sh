#!/bin/sh
# Installs build/Clockinium.saver for the current user, in place of the previous version.
set -eu
cd "$(dirname "$0")"
DIR="$HOME/Library/Screen Savers"
[ -d build/Clockinium.saver ] || ./build.sh
mkdir -p "$DIR"
# Complete copy first, so a failure never leaves the Mac without its screen saver
rm -rf "$DIR/.Clockinium.new"
ditto build/Clockinium.saver "$DIR/.Clockinium.new"
rm -rf "$DIR/Clockinium.saver"
mv "$DIR/.Clockinium.new" "$DIR/Clockinium.saver"
# macOS keeps the old version and its thumbnail in memory
killall legacyScreenSaver WallpaperLegacyExtension 2>/dev/null || true
echo "Installed Clockinium $(plutil -extract CFBundleShortVersionString raw "$DIR/Clockinium.saver/Contents/Info.plist")"
