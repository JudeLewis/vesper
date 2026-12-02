# TODO

Live work only. Finished items move to archive/.

## Now

- [ ] Mac 0.2 (decided 1 Dec 2026): the set-up window (SPEC.md 7.5) and automatic updates (10.1) are built. Vesper's update key was made on 2 Dec 2026 (SUPublicEDKey is in Resources/Info.plist, so installed copies now check for updates). Left: try the set-up window on a Mac user account that has never allowed Vesper; then 0.2 in Info.plist and CHANGELOG.md, and `./scripts/release.sh`. With the release, the README's Download steps become "open Vesper and follow the set-up window", and its Privacy list gains the update check.
- [ ] iPhone on TestFlight, then the App Store (decided 1 Dec 2026, SPEC.md 10.2). Done: privacy policy, privacy manifests, the encryption answer, the listing and review notes (docs/app-store.md), and `scripts/release-phone.sh` (it builds; signing for the App Store needs the account steps). Left: make the app in App Store Connect (bundle id com.judelewis.murmur.iphone), an App Store Connect API key for release-phone.sh (scripts/appstore-key), the TestFlight feedback email, then the first upload (the screenshots come from `./scripts/app-store-pictures.sh`), a public TestFlight link, and an iPhone link in the README.
- [ ] Open-source release as Vesper (decided 30 Nov 2026: MIT, the maker's story on the front page, not the Mac App Store). Part 1 was done on 30 Nov 2026 (archive/2026-11-30-vesper.md) and the first download, 0.1, on 1 Dec 2026 (archive/2026-12-01-first-release.md). The README clip was added the same day. Part 2 (FluidAudio's showcase list, awesome lists, AlternativeTo, OpenAlternative, r/macapps, Show HN; Homebrew later) waits until the README and the download have had a final check.
- [ ] The Qwen backup (idea 8): only if Apple's model keeps dropping out.
- [ ] Watch Apple's model: it was "not ready" twice on 17 Nov 2026, first while it downloaded after the macOS 27 update, then because test downloads filled the disk (fixed). The menu now says when it's missing. If it keeps dropping out, build the Qwen 3.5 4B backup.

## Ideas, not started

- [ ] iPhone: keep a recording that failed to turn into text, and offer "Try again" in the app, as the Mac does (found in review, 2 Nov 2026).
- [ ] One microphone class for Mac and iPhone (Recorder and SessionMic are near copies; found in review, 2 Nov 2026). Left for now so the Mac app stays unchanged while the iPhone is new.
