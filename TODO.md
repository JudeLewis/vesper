# TODO

Live work only. Finished items move to archive/.

## Now

- [ ] iPhone 1.2.1 (decided 19 Dec 2026): only the "Downloading the voice model" fix (SPEC.md 9.1, "Downloaded once") on top of 1.2, sent to Apple once 1.2 is out. Built 19 Dec 2026. Left: try it on a real iPhone, and read the trace for "checking the model's files" or "model didn't get ready" to confirm the cause.
- [ ] Open-source release as Vesper (decided 30 Nov 2026: MIT, the maker's story on the front page, not the Mac App Store). Part 1 was done on 30 Nov 2026 (archive/2026-11-30-vesper.md) and the first download, 0.1, on 1 Dec 2026 (archive/2026-12-01-first-release.md). The README clip was added the same day. Part 2 (FluidAudio's showcase list, awesome lists, AlternativeTo, OpenAlternative, r/macapps, Show HN; Homebrew later) waits until the README and the download have had a final check.
- [ ] iPhone: five ideas from the Wispr Flow study (docs/rivals.md), all picked on 7 Dec 2026, in this order:
  - [ ] A faster finish (archive/2026-12-07-iphone-smoother.md): check the times on a real iPhone.
  - [ ] Listening in the keyboard, with no jump to the app: the test is built (SPEC.md 9.8), kept out of the App Store version. On 8 Dec 2026 iOS closed the keyboard twice for using too much memory; that's dealt with (docs/architecture.md). Left: try it again on a real iPhone, and decide.
  - [ ] A full-size listening view, with sounds and a Dynamic Island (archive/2026-12-07-iphone-smoother.md): try the sounds and the island on a real iPhone.
- [ ] iPhone: the new look (archive/2026-12-08-new-look.md): try the keyboard, next words, the bars, the tones, learning from corrections, listening for dictionary words and the app's four pages on a real iPhone.
- [ ] Fewer mistakes (archive/2026-12-08-fewer-mistakes.md): check listening for word list words, and words said twice, on recordings of real voices (`./scripts/check-recordings.sh`), as they've only been measured with computer voices.
- [ ] iPhone 1.2, the keyboard (11 Dec 2026): iOS's own second mic hidden, no taps you feel on the keys unless turned on, a quick tap's roll no longer types the next key, and the keys learn where fingers land; holding space moves the cursor, and Send feedback (with the Mac's menu item). Left: try it on a real iPhone (that the mic below the keyboard has gone, typing feels better, and the cursor moves the right amount past emoji in Messages and Notes), then send 1.2 to Apple, and release the Mac's Send feedback with the next Mac version. Swiping was measured and left as it is (docs/architecture.md); ask for words that swipe wrongly.
- [ ] iPhone keyboard closer to Apple's (17 Dec 2026, docs/architecture.md): contractions from the words around them ("ill be" to "I'll be"), two words run together ("thisis"), "ot" to "to", corrections no longer skipped when typing fast ("cant"), the bar laid out as Apple's, and a click on each key; the Whisper button on the keyboard while talking; fast typing no longer dropping letters (quick taps count where they landed); smart keys and autocorrect weighing the words before (words-after.txt). Left: try them on a real iPhone, then send them to Apple with 1.2. The download's progress, its retries and the main processor meanwhile (17 Dec 2026, docs/architecture.md) answer "Tuning in" taking ages: check on a real iPhone, from its trace, that the main processor is quick enough ("read in … on the main processor"). Later, perhaps: test autocorrect on real typing mistakes from the ITE typing data (7.3 GB).
- [ ] Send feedback's form (17 Dec 2026): a Google Form replaces the email; the form is made and its link is in Feedback.form. Left: release it with iPhone 1.2 and the next Mac version.
- [ ] The Qwen backup (idea 8): only if Apple's model keeps dropping out.
- [ ] Watch Apple's model: it was "not ready" twice on 17 Nov 2026, first while it downloaded after the macOS 27 update, then because test downloads filled the disk (fixed). The menu now says when it's missing. If it keeps dropping out, build the Qwen 3.5 4B backup.

## Ideas, not started

- [ ] Vesper for Windows laptops, after the iPhone app is out on the App Store (decided 9 Dec 2026), then Android. Parakeet runs on Windows, so the speech part carries over; the Fn watching, pasting, the pill and the AI tidy-up (Apple's model is Mac only) need Windows versions.
- [ ] Other languages besides English (idea, 17 Dec 2026). Needs a speech model that hears them (NVIDIA's Parakeet v3 covers 25 European languages; check what Ultra and Bark 3.0 cover), and Vesper's own rules (punctuation said aloud, numbers, the keyboard's word lists) are English only, so each language needs its own.
- [ ] Spoken edits on iPhone (SPEC.md 4.13), once the Mac's have been used for a while: the keyboard needs somewhere to ask the question.
- [ ] iPhone: keep a recording that failed to turn into text, and offer "Try again" in the app, as the Mac does (found in review, 2 Nov 2026).
- [ ] One microphone class for Mac and iPhone (Recorder and SessionMic are near copies; found in review, 2 Nov 2026). Left for now so the Mac app stays unchanged while the iPhone is new.
