#!/bin/zsh
# Sends the iPhone app and keyboard to Apple (App Store Connect), for TestFlight and the
# App Store (SPEC.md 10.2). Signed for the App Store automatically, with the Apple team
# set in iPhone/Vesper.xcodeproj.
#
# Needs, once (README, "Sending the iPhone app to Apple"):
# - the app made in App Store Connect, with the bundle id com.judelewis.murmur.iphone;
# - an App Store Connect API key: its .p8 file in ~/.appstoreconnect/private_keys/, and its
#   ids in scripts/appstore-key (not committed), as two lines: KEY_ID=... and ISSUER_ID=...
#   Without that file, the Apple account signed in to Xcode is used.
#
#   ./scripts/release-phone.sh           builds, signs and uploads; TestFlight has it minutes later
#   ./scripts/release-phone.sh --check   builds and signs for the App Store, uploads nothing
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/logged-in-session.zsh
in_logged_in_session "$PWD/scripts/release-phone.sh" "$@"

CHECK=false
[[ "${1:-}" == "--check" ]] && CHECK=true

if ! $CHECK; then
  if [[ -n "$(git status --porcelain)" ]]; then
    echo "Commit and push everything first, so the upload matches the code on GitHub."
    exit 1
  fi
  git fetch -q origin iphone-1.2.2
  if [[ "$(git rev-parse HEAD)" != "$(git rev-parse origin/iphone-1.2.2)" ]]; then
    echo "Push to GitHub first (git push), and be on iphone-1.2.2, so the upload matches the code there."
    exit 1
  fi
fi

source scripts/apple-key.zsh

# Every upload needs a higher build number than the last; the time does that.
BUILD_NUMBER="$(date +%Y%m%d%H%M)"
TEAM="$(awk -F' = |;' '/DEVELOPMENT_TEAM/ {print $2; exit}' iPhone/Vesper.xcodeproj/project.pbxproj)"
ARCHIVE=iPhone/build/Vesper.xcarchive
EXPORT=iPhone/build/AppStore
rm -rf "$ARCHIVE" "$EXPORT"

echo "Building for the App Store (a few minutes)…"
xcodebuild -project iPhone/Vesper.xcodeproj -scheme VesperPhone -configuration Release \
  -destination 'generic/platform=iOS' -archivePath "$ARCHIVE" -derivedDataPath iPhone/build/DerivedData \
  -allowProvisioningUpdates "${AUTH[@]}" CURRENT_PROJECT_VERSION="$BUILD_NUMBER" -quiet archive

# Nothing about this Mac in the upload: a folder would give away its user name.
find "$ARCHIVE/Products/Applications" -type f -perm -u+x | while IFS= read -r binary; do
  file -b "$binary" | grep -q Mach-O || continue
  if [[ "$(strings -a "$binary" | grep -c "/Users/" || true)" != 0 ]]; then
    echo "${binary:t} has this Mac's folder names in it, so it isn't sent."
    exit 1
  fi
done

OPTIONS="$(mktemp -d)/ExportOptions.plist"
trap 'rm -rf "$(dirname "$OPTIONS")"' EXIT
cat >"$OPTIONS" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>method</key>
	<string>app-store-connect</string>
	<key>destination</key>
	<string>$($CHECK && echo export || echo upload)</string>
	<key>teamID</key>
	<string>$TEAM</string>
	<key>signingStyle</key>
	<string>automatic</string>
	<key>manageAppVersionAndBuildNumber</key>
	<false/>
</dict>
</plist>
EOF

if $CHECK; then
  xcodebuild -exportArchive -archivePath "$ARCHIVE" -exportPath "$EXPORT" -exportOptionsPlist "$OPTIONS" \
    -allowProvisioningUpdates "${AUTH[@]}" -quiet
  echo "Made $EXPORT/VesperPhone.ipa, signed for the App Store (build $BUILD_NUMBER; nothing uploaded)."
  exit 0
fi

echo "Sending it to App Store Connect…"
xcodebuild -exportArchive -archivePath "$ARCHIVE" -exportPath "$EXPORT" -exportOptionsPlist "$OPTIONS" \
  -allowProvisioningUpdates "${AUTH[@]}" -quiet
echo "Done. Build $BUILD_NUMBER is with Apple. It shows in TestFlight once Apple has processed it (usually 5 to 15 minutes)."
