#!/bin/zsh
# Builds Vesper in release mode and wraps it as build/Vesper.app, not yet signed
# (scripts/sign-app.zsh signs it). Used by install.sh and release.sh. (Its ids keep the old name: com.judelewis.murmur.)
set -euo pipefail
cd "$(dirname "$0")/.."

echo "Building (the first time takes a few minutes)…"
swift build -c release --product Vesper "$@"
BIN="$(swift build -c release --show-bin-path)"

APP="build/Vesper.app"
rm -rf "$APP" build/Murmur.app
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN/Vesper" "$APP/Contents/MacOS/Vesper"
cp Resources/Info.plist "$APP/Contents/Info.plist"
if [[ -f Resources/AppIcon.icns ]]; then cp Resources/AppIcon.icns "$APP/Contents/Resources/"; fi
# How common words are, to tell a misheard word from a change of mind (SPEC.md 4.2).
cp iPhone/Keyboard/words.txt iPhone/Keyboard/words-licence.txt "$APP/Contents/Resources/"

# Sparkle, for automatic updates (SPEC.md 10.1), goes in Contents/Frameworks, where the app looks for it.
mkdir -p "$APP/Contents/Frameworks"
ditto "$BIN/Sparkle.framework" "$APP/Contents/Frameworks/Sparkle.framework"
install_name_tool -add_rpath @executable_path/../Frameworks "$APP/Contents/MacOS/Vesper"

# Only names for debugging, which include this Mac's folders, so its user name.
strip -S "$APP/Contents/MacOS/Vesper"

# The build number (CFBundleVersion) is the date and time of the build, such as 202612011530:
# it only goes up, which Sparkle and macOS need to tell a newer copy from an older one.
/usr/libexec/PlistBuddy -c "Set CFBundleVersion $(date +%Y%m%d%H%M)" "$APP/Contents/Info.plist"
