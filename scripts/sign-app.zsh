# Signs build/Vesper.app as Apple's check (notarisation) wants: first the code inside Sparkle
# (automatic updates, SPEC.md 10.1), then Sparkle, then the app with its entitlements, each
# with the hardened runtime. Used by install.sh and release.sh, after make-app.sh.
#
#   source scripts/sign-app.zsh
#   sign_app <identity> --timestamp        (a release)
#   sign_app <identity> --timestamp=none   (an everyday install)
#
# Signed ad hoc (identity "-", no certificate), the hardened runtime is left off: it only
# loads frameworks signed by the same team, and an ad hoc signature has no team, so the app
# couldn't load Sparkle and wouldn't open.
sign_app() {
  local identity="$1" timestamp="$2" app="build/Vesper.app"
  local sparkle="$app/Contents/Frameworks/Sparkle.framework"
  local inside="$sparkle/Versions/B"
  local sign=(codesign --force "$timestamp" --sign "$identity")
  [[ "$identity" != "-" ]] && sign+=(--options runtime)
  if [[ -d "$sparkle" ]]; then
    "${sign[@]}" "$inside/XPCServices/Installer.xpc"
    "${sign[@]}" --preserve-metadata=entitlements "$inside/XPCServices/Downloader.xpc"
    "${sign[@]}" "$inside/Autoupdate"
    "${sign[@]}" "$inside/Updater.app"
    "${sign[@]}" "$sparkle"
  fi
  "${sign[@]}" --entitlements Resources/Vesper.entitlements "$app"
}
