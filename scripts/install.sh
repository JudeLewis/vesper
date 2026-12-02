#!/bin/zsh
# Builds Vesper, wraps it as Vesper.app, signs it, puts it in Applications and opens it.
# (Vesper was called Murmur until 30 Nov 2026; an old Murmur.app is taken away.)
# Run from anywhere: ./scripts/install.sh
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/logged-in-session.zsh
in_logged_in_session "$PWD/scripts/install.sh" "$@"

./scripts/make-app.sh "$@"
APP="build/Vesper.app"

# macOS ties the Microphone and Accessibility permissions to the signature: with
# a real certificate they survive rebuilds; with ad hoc signing ("-") they must be
# allowed again after every install. A Developer ID certificate comes first, so
# everyday installs and downloaded releases (release.sh) share their permissions;
# then Apple Development. Signed like a release too (hardened runtime and
# entitlements), so everyday use tries what people download.
IDENTITY="$(security find-identity -v -p codesigning | awk -F'"' '/Developer ID Application/ {print $2; exit}')"
[[ -z "$IDENTITY" ]] && IDENTITY="$(security find-identity -v -p codesigning | awk -F'"' '/Apple Development/ {print $2; exit}')"
if [[ -z "$IDENTITY" ]]; then
  echo "No Developer ID or Apple Development certificate found; signing ad hoc."
  IDENTITY="-"
fi
source scripts/sign-app.zsh
sign_app "$IDENTITY" --timestamp=none

# To build on one Mac and dictate on another: put the other Mac's ssh address
# (such as user@other-mac) in scripts/install-target (not committed), and the app
# is sent there. Without that file, Vesper is installed on this Mac.
TARGET_FILE="scripts/install-target"
if [[ -f "$TARGET_FILE" ]]; then
  TARGET="$(<"$TARGET_FILE")"
  if ! ssh -o ConnectTimeout=15 -o BatchMode=yes "$TARGET" true; then
    echo "Couldn't reach $TARGET. Is it awake and on the network? The new app is in $APP."
    exit 1
  fi
  echo "Sending Vesper to $TARGET…"
  # Unpack beside the old app first, so a failed copy leaves the old one in place.
  if ! tar -C build -cf - Vesper.app | ssh -o ConnectTimeout=15 -o BatchMode=yes "$TARGET" '
      set -e
      NEW=/Applications/.Vesper-new OLD=/Applications/.Vesper-old
      trap "rm -rf $NEW" EXIT
      rm -rf "$NEW" "$OLD"; mkdir "$NEW"
      tar -C "$NEW" -xf -
      { pkill -x Vesper || pkill -x Murmur; } && sleep 1 || true
      [ -e /Applications/Vesper.app ] && mv /Applications/Vesper.app "$OLD"
      if ! mv "$NEW/Vesper.app" /Applications/Vesper.app; then
        [ -e "$OLD" ] && mv "$OLD" /Applications/Vesper.app
        open /Applications/Vesper.app 2>/dev/null || open /Applications/Murmur.app || true
        exit 1
      fi
      rm -rf "$OLD" /Applications/Murmur.app
      open /Applications/Vesper.app'; then
    echo "Installing on $TARGET failed (the reason is above). The old app is kept; the new one is in $APP."
    exit 1
  fi
  echo "Done. Vesper is in Applications on $TARGET and running: look for the wave icon in the menu bar."
  exit 0
fi

{ pkill -x Vesper || pkill -x Murmur; } 2>/dev/null && sleep 1 || true
rm -rf /Applications/Vesper.app /Applications/Murmur.app
cp -R "$APP" /Applications/
open /Applications/Vesper.app
echo "Done. Vesper is in Applications and running: look for the wave icon in the menu bar."
