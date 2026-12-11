#!/bin/zsh
# Makes a download anyone can open (SPEC.md 10): Vesper.app signed with a Developer ID
# certificate and checked by Apple (notarised), in a disk image, put on GitHub as a release,
# with the appcast.xml that tells copies of Vesper about it (automatic updates, SPEC.md 10.1).
#
# Needs, once on this Mac (README, "Making a release"):
# - a "Developer ID Application" certificate in the keychain (Xcode, Settings, Accounts);
# - a way to sign in to Apple for its check: the App Store Connect API key in scripts/appstore-key
#   (scripts/apple-key.zsh, as for the iPhone), or a login saved in the keychain as "vesper-notary";
# - Vesper's update key in the keychain (made once with Sparkle's generate_keys; its public
#   half is SUPublicEDKey in Resources/Info.plist).
#
# Before a release: raise CFBundleShortVersionString in Resources/Info.plist, and in
# CHANGELOG.md move "Unreleased" under "## <version> (<date>)": that becomes the release notes.
#
#   ./scripts/release.sh           releases the version in Resources/Info.plist
#   ./scripts/release.sh --check   makes the disk image only, signed with whatever
#                                  certificate there is; nothing goes to Apple or GitHub
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/logged-in-session.zsh
in_logged_in_session "$PWD/scripts/release.sh" "$@"

CHECK=false
[[ "${1:-}" == "--check" ]] && CHECK=true
VERSION="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' Resources/Info.plist)"
TAG="v$VERSION"

if ! $CHECK; then
  if [[ -n "$(git status --porcelain)" ]]; then
    echo "Commit and push everything first, so the release matches the code on GitHub."
    exit 1
  fi
  git fetch -q origin main
  if [[ "$(git rev-parse HEAD)" != "$(git rev-parse origin/main)" ]]; then
    echo "Push to GitHub first (git push), and be on main, so the release matches the code there."
    exit 1
  fi
  if gh release view "$TAG" >/dev/null 2>&1; then
    echo "$TAG is already on GitHub. Raise CFBundleShortVersionString in Resources/Info.plist first."
    exit 1
  fi
  if ! grep -q "^## $VERSION " CHANGELOG.md; then
    echo "CHANGELOG.md has no \"## $VERSION (date)\" section. Move \"Unreleased\" under it first."
    exit 1
  fi
  UPDATE_KEY="$(/usr/libexec/PlistBuddy -c 'Print SUPublicEDKey' Resources/Info.plist 2>/dev/null || true)"
  if [[ -z "$UPDATE_KEY" ]]; then
    echo "No SUPublicEDKey in Resources/Info.plist, so copies of Vesper couldn't check this update."
    exit 1
  fi
  # The update key in this Mac's keychain must be the one copies of Vesper know, or none
  # would install this update. Checked now, before the build and Apple's check.
  SPARKLE=.build/artifacts/sparkle/Sparkle/bin
  [[ -x "$SPARKLE/generate_keys" ]] || swift package resolve
  if [[ "$("$SPARKLE/generate_keys" -p)" != "$UPDATE_KEY" ]]; then
    echo "The update key in this Mac's keychain doesn't match SUPublicEDKey in Resources/Info.plist."
    exit 1
  fi
  # Apple's check signs in with the App Store Connect API key, as the iPhone release does, or
  # else with the keychain's "vesper-notary" (which some Macs won't save from a script). Tried
  # now, before the build.
  NOTARY=(--keychain-profile vesper-notary)
  if [[ -f scripts/appstore-key ]]; then
    source scripts/appstore-key
    KEY_FILE="$HOME/.appstoreconnect/private_keys/AuthKey_${KEY_ID:-}.p8"
    if [[ -n "${KEY_ID:-}" && -n "${ISSUER_ID:-}" && -f "$KEY_FILE" ]]; then
      NOTARY=(--key "$KEY_FILE" --key-id "$KEY_ID" --issuer "$ISSUER_ID")
    else
      echo "scripts/appstore-key needs KEY_ID and ISSUER_ID lines and the key's .p8 file; trying \"vesper-notary\"."
    fi
  fi
  if ! xcrun notarytool history "${NOTARY[@]}" >/dev/null; then
    echo "Couldn't sign in to Apple for its check (README, Making a release)."
    exit 1
  fi
fi

IDENTITY="$(security find-identity -v -p codesigning | awk -F'"' '/Developer ID Application/ {print $2; exit}')"
if [[ -z "$IDENTITY" ]]; then
  if ! $CHECK; then
    echo "No Developer ID Application certificate in the keychain (README, Making a release)."
    exit 1
  fi
  IDENTITY="$(security find-identity -v -p codesigning | awk -F'"' '/Apple Development/ {print $2; exit}')"
  IDENTITY="${IDENTITY:--}"
fi

./scripts/make-app.sh
APP="build/Vesper.app"
# Nothing about this Mac in the download: a folder would give away its user name.
if [[ "$(strings -a "$APP/Contents/MacOS/Vesper" | grep -c "/Users/" || true)" != 0 ]]; then
  echo "The app has this Mac's folder names in it. make-app.sh should take them out (strip)."
  exit 1
fi
# The hardened runtime is what Apple's check asks for; the entitlements let it use the microphone.
# Only copies signed with the same Developer ID can update each other.
source scripts/sign-app.zsh
sign_app "$IDENTITY" --timestamp
codesign --verify --strict --deep "$APP"

DMG="build/Vesper-$VERSION.dmg"
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
rm -f "$DMG"
hdiutil create -quiet -volname "Vesper" -srcfolder "$STAGE" -format UDZO "$DMG"
codesign --sign "$IDENTITY" --timestamp "$DMG"

if $CHECK; then
  echo "Made $DMG (signed with $IDENTITY; not sent to Apple or GitHub)."
  exit 0
fi

echo "Sending it to Apple to be checked (usually a few minutes)…"
xcrun notarytool submit "$DMG" "${NOTARY[@]}" --wait
xcrun stapler staple "$DMG"
spctl --assess --type open --context context:primary-signature "$DMG"

# Automatic updates (SPEC.md 10.1): every copy from 0.2 on reads appcast.xml from the latest
# release about once a day. The disk image is signed with Vesper's update key (checked above).
# sign_update reading the keychain itself waits on a hidden "allow" box, so generate_keys, which
# made the key and may read it, hands it over in a private folder, deleted straight after (and
# on any exit). A file, as generate_keys won't write to a pipe; it's there for under a second.
BUILD="$(/usr/libexec/PlistBuddy -c 'Print CFBundleVersion' "$APP/Contents/Info.plist")"
REPO="$(gh repo view --json nameWithOwner -q .nameWithOwner)"
MINIMUM="$(/usr/libexec/PlistBuddy -c 'Print LSMinimumSystemVersion' Resources/Info.plist)"
NOTES="$(./scripts/release-notes.sh "$VERSION")"
KEY_COPY="$(mktemp -d)"
trap 'rm -rf "$STAGE" "$KEY_COPY"' EXIT
"$SPARKLE/generate_keys" -x "$KEY_COPY/key" >/dev/null
SIGNATURE="$("$SPARKLE/sign_update" --ed-key-file "$KEY_COPY/key" "$DMG")"  # sparkle:edSignature="..." length="..."
cat >build/appcast.xml <<EOF
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <title>Vesper</title>
    <item>
      <title>Vesper $VERSION</title>
      <pubDate>$(LC_ALL=C date -u "+%a, %d %b %Y %H:%M:%S +0000")</pubDate>
      <sparkle:version>$BUILD</sparkle:version>
      <sparkle:shortVersionString>$VERSION</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>$MINIMUM</sparkle:minimumSystemVersion>
      <description><![CDATA[$NOTES]]></description>
      <enclosure url="https://github.com/$REPO/releases/download/$TAG/Vesper-$VERSION.dmg" type="application/octet-stream" $SIGNATURE/>
    </item>
  </channel>
</rss>
EOF
xmllint --noout build/appcast.xml
# From 0.3, copies only take a signed appcast (SURequireSignedFeed, docs/architecture.md), so it's
# signed with the same key; the signature goes in a comment at the end. Then the key copy goes.
"$SPARKLE/sign_update" --ed-key-file "$KEY_COPY/key" build/appcast.xml >/dev/null
"$SPARKLE/sign_update" --verify --ed-key-file "$KEY_COPY/key" build/appcast.xml
rm -rf "$KEY_COPY"
xmllint --noout build/appcast.xml

# Also as plain Vesper.dmg, so the README's link (releases/latest/download/Vesper.dmg) always gets the newest.
cp "$DMG" build/Vesper.dmg
gh release create "$TAG" "$DMG" build/Vesper.dmg build/appcast.xml --target "$(git rev-parse HEAD)" --title "Vesper $VERSION" --generate-notes --notes \
  "Download **Vesper.dmg** below, open it, and drag Vesper into Applications (if an older Vesper is running, choose Quit Vesper in its menu first). Then open Vesper from Applications: a set-up window walks you through the rest. Copies from 0.2 on update themselves.

Needs a Mac with Apple silicon (M1 or later) and macOS 15 or later. The AI tidy-up needs macOS 26 or later with Apple Intelligence on."
echo "Done. $TAG is on GitHub with $DMG and appcast.xml."
