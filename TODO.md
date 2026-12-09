# TODO

Live work only. Finished items move to archive/.

## Now

- [ ] A run-through from scratch before the releases (decided 9 Dec 2026): the App Store build on an iPhone without Vesper, from the first run, and the Mac's download and set-up window where Vesper has never been allowed. On the way, check the Mac's new Dictionary window and "Add to your dictionary" from the menu, and that the keyboard's bars show every time (archive/2026-12-09-dictionary-and-bars.md). Then iPhone 1.0, Mac 0.2 and Part 2 of the open-source release, below.
- [ ] Before the releases, check every screen's words against BRAND_GUIDE.md with the brand review (decided 9 Dec 2026, when the wording was rewritten on both apps).
- [ ] Mac 0.2 (decided 1 Dec 2026): the set-up window (SPEC.md 7.5) and automatic updates (10.1) are built. Vesper's update key was made on 2 Dec 2026 (SUPublicEDKey is in Resources/Info.plist, so installed copies now check for updates). Left: try the set-up window on a Mac user account that has never allowed Vesper; then 0.2 in Info.plist and CHANGELOG.md, and `./scripts/release.sh`. With the release, the README's Download steps become "open Vesper and follow the set-up window", and its Privacy list gains the update check. Add spoken edits (SPEC.md 4.13) to the README's list at the same time, and make "A style for each app, such as casual in Messages" "A tone for each app, such as relaxed in Messages", as the download doesn't have them until then.
- [ ] iPhone on TestFlight, then the App Store (decided 1 Dec 2026, SPEC.md 10.2). Done: privacy policy, privacy manifests, the encryption answer, the listing and review notes (docs/app-store.md), `scripts/release-phone.sh`, the app in App Store Connect (Vesper Dictation) and its first upload (7 Dec 2026), the TestFlight page (description, feedback email, what to test), and Apple's approval for both TestFlight and the App Store (8 Dec 2026). Decided 8 Dec 2026: 1.0 waits, unreleased, for the smoother iPhone version below, so that's what people first see; TestFlight's public link stays off, as the App Store is simpler. Left: try the smoother version on a real iPhone, send it to Apple as 1.0 in place of the approved build (with `--check` first, as `release-phone.sh` hasn't yet signed the Dynamic Island's part, and the new listing text and pictures), release it, and an iPhone link in the README.
- [ ] Open-source release as Vesper (decided 30 Nov 2026: MIT, the maker's story on the front page, not the Mac App Store). Part 1 was done on 30 Nov 2026 (archive/2026-11-30-vesper.md) and the first download, 0.1, on 1 Dec 2026 (archive/2026-12-01-first-release.md). The README clip was added the same day. Part 2 (FluidAudio's showcase list, awesome lists, AlternativeTo, OpenAlternative, r/macapps, Show HN; Homebrew later) waits until the README and the download have had a final check.
- [ ] iPhone: five ideas from the Wispr Flow study (docs/rivals.md), all picked on 7 Dec 2026, in this order:
  - [ ] A faster finish (archive/2026-12-07-iphone-smoother.md): check the times on a real iPhone.
  - [ ] Listening in the keyboard, with no jump to the app: the test is built (SPEC.md 9.8), kept out of the App Store version. On 8 Dec 2026 iOS closed the keyboard twice for using too much memory; that's dealt with (docs/architecture.md). Left: try it again on a real iPhone, and decide.
  - [ ] A full-size listening view, with sounds and a Dynamic Island (archive/2026-12-07-iphone-smoother.md): try the sounds and the island on a real iPhone.
- [ ] iPhone: the new look (archive/2026-12-08-new-look.md): try the keyboard, next words, the bars, the tones, learning from corrections, listening for dictionary words and the app's four pages on a real iPhone.
- [ ] Fewer mistakes (archive/2026-12-08-fewer-mistakes.md): check listening for word list words, and words said twice, on recordings of real voices (`./scripts/check-recordings.sh`), as they've only been measured with computer voices.
- [ ] The Qwen backup (idea 8): only if Apple's model keeps dropping out.
- [ ] Watch Apple's model: it was "not ready" twice on 17 Nov 2026, first while it downloaded after the macOS 27 update, then because test downloads filled the disk (fixed). The menu now says when it's missing. If it keeps dropping out, build the Qwen 3.5 4B backup.

## Ideas, not started

- [ ] Vesper for Windows laptops, after the iPhone app is out on the App Store (decided 9 Dec 2026), then Android. Parakeet runs on Windows, so the speech part carries over; the Fn watching, pasting, the pill and the AI tidy-up (Apple's model is Mac only) need Windows versions.
- [ ] Spoken edits on iPhone (SPEC.md 4.13), once the Mac's have been used for a while: the keyboard needs somewhere to ask the question.
- [ ] iPhone: keep a recording that failed to turn into text, and offer "Try again" in the app, as the Mac does (found in review, 2 Nov 2026).
- [ ] One microphone class for Mac and iPhone (Recorder and SessionMic are near copies; found in review, 2 Nov 2026). Left for now so the Mac app stays unchanged while the iPhone is new.
