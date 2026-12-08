#!/bin/zsh
# Builds Vesper for your iPhone, installs it and opens it. The phone must be
# unlocked and plugged in, or on the same Wi-Fi as the Mac. Your iPhone's id goes
# in scripts/phone-target (not committed); `xcrun devicectl list devices` shows it.
# For another iPhone, give its id instead:
# ./scripts/install-phone.sh <id>. Its first install registers it with your team.
# With --test first (./scripts/install-phone.sh --test), it's the test build, whose keyboard
# listens by itself (SPEC.md 9.8). It goes over the usual one, and back again without --test.
# Your own Apple team goes in iPhone/Vesper.xcodeproj (Signing in Xcode).
# Run from anywhere: ./scripts/install-phone.sh
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/logged-in-session.zsh
in_logged_in_session "$PWD/scripts/install-phone.sh" "$@"

SCHEME=VesperPhone
if [[ "${1:-}" == "--test" ]]; then
  SCHEME=VesperPhoneTest
  shift
fi
if [[ -n "${1:-}" ]]; then
  PHONE="$1"
elif [[ -f scripts/phone-target ]]; then
  PHONE="$(<scripts/phone-target)"
else
  echo "Put your iPhone's id in scripts/phone-target first, or give it: ./scripts/install-phone.sh <id>. To find it: xcrun devicectl list devices"
  exit 1
fi
source scripts/apple-key.zsh
# A fresh build number each time, or iOS can keep showing the old keyboard.
BUILD_NUMBER="$(date +%Y%m%d%H%M)"
APP=iPhone/build/DerivedData/Build/Products/Release-iphoneos/$SCHEME.app

echo "Building for the iPhone (the first time takes a few minutes)…"
xcodebuild -project iPhone/Vesper.xcodeproj -scheme "$SCHEME" -configuration Release \
  -destination "id=$PHONE" -derivedDataPath iPhone/build/DerivedData \
  -allowProvisioningUpdates -allowProvisioningDeviceRegistration "${AUTH[@]}" \
  CURRENT_PROJECT_VERSION="$BUILD_NUMBER" -quiet build

echo "Installing on the iPhone…"
# Straight after a build the link to a newly paired phone can drop ("Failed to
# allocate RSD device", 1 Dec 2026); the same install worked a moment later.
for attempt in 1 2 3; do
  xcrun devicectl device install app --device "$PHONE" "$APP" >/dev/null && break
  [[ $attempt == 3 ]] && { echo "Couldn't install on the iPhone (the reason is above). Is it unlocked and plugged in?"; exit 1; }
  echo "Trying again…"
  sleep 5
done
# Open it straight away, so the speech model starts getting ready (minutes after
# every update). A locked phone refuses, so keep trying for two minutes.
for attempt in {1..24}; do
  if xcrun devicectl device process launch --device "$PHONE" com.judelewis.murmur.iphone >/dev/null 2>&1; then
    echo "Done. Vesper is open on the iPhone. Leave it on screen until it says Ready."
    exit 0
  fi
  [[ $attempt == 1 ]] && echo "Unlock the iPhone to finish…"
  sleep 5
done
echo "Done. Vesper is on the iPhone. Unlock it, tap the Vesper icon, and leave it on screen until it says Ready."
