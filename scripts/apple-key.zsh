# For release-phone.sh and install-phone.sh: signs in to Apple with an App Store Connect API
# key, so a build can register a new part of the app (such as the Dynamic Island's) by itself.
# The key's .p8 file is in ~/.appstoreconnect/private_keys/, and its ids are in
# scripts/appstore-key (not committed), as two lines: KEY_ID=... and ISSUER_ID=...
# Without that file, the Apple account signed in to Xcode is used.
# Run from the project's folder: source scripts/apple-key.zsh, then "${AUTH[@]}" for xcodebuild.
AUTH=()
if [[ -f scripts/appstore-key ]]; then
  source scripts/appstore-key
  KEY_FILE="$HOME/.appstoreconnect/private_keys/AuthKey_$KEY_ID.p8"
  if [[ ! -f "$KEY_FILE" ]]; then
    echo "scripts/appstore-key names key $KEY_ID, but $KEY_FILE isn't there."
    exit 1
  fi
  AUTH=(-authenticationKeyPath "$KEY_FILE" -authenticationKeyID "$KEY_ID" -authenticationKeyIssuerID "$ISSUER_ID")
fi
