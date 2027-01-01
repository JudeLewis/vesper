# TODO

Live work only. Finished items move to archive/.

## Now

- [ ] Confirm the "Downloaded once" fix (SPEC.md 9.1; on the App Store in iPhone 1.2.1 since 20 Dec 2026): on a real iPhone, read the trace for "checking the model's files" or "model didn't get ready", to see that a failed load was the cause.
- [ ] Talk while the voice model gets ready (SPEC.md 9.1): built 31 Dec 2026. Left: try it on a real iPhone, then read Copy timings (9.6) for why the model prepared for the chip isn't there at some opens ("model ready on the Neural Engine in", "app opened, … free", "memory warning").
- [ ] The three faults in a real iPhone's trace (1 Jan 2027, docs/architecture.md, "After that trace"): built 1 Jan 2027, Hebrew's endless restarts stopped, the stand-in's failure recorded and the stand-in left out after two. Left: on a real iPhone, read Copy timings for "quick copy failed after" (why, then mend it), "made just now" (whether the Neural Engine's copy is prepared again at every open, 18 to 36 seconds each) and "Hebrew model ready".
- [ ] iPhone 1.2.2: 1.2.1 with only the storage fix (SPEC.md 9.1, "Old copies cleared"), from the iphone-1.2.2 branch (build 202701010005). Sent for review and taken back on 1 Jan 2027, as the fix isn't proven on a real iPhone yet. 1.2.1 stays on the App Store. Left: prove it, then send it again or let 1.3 carry it.
- [ ] Next version (iPhone 1.3, Mac 0.4), picked on 18 Dec 2026, in this order:
  - [ ] The waiting card on the iPhone (SPEC.md 9.1): built 21 Dec 2026, with the download fetching only files (no getting each part ready on the way). Left: try it on a real iPhone, after an install (Tune in) and, if the model is ever missing, the download.
  - [ ] Try again on the iPhone (SPEC.md 9.1): built 18 Dec 2026. Left: try it on a real iPhone.
  - [ ] Spoken edits on the iPhone (SPEC.md 4.13): built 18 Dec 2026. Left: try it on a real iPhone, from the keyboard and from Talk, and see how long writing it both ways takes (the trace's "asking about a spoken edit").
  - [ ] Other languages, dictation only (SPEC.md 4.14), in two parts. Measured on 18 Dec 2026 (docs/architecture.md, "Other languages"): Ultra is best or joint best at English and the nine European languages tried, so no second model for them.
    - [ ] Part 1, Ultra's 24 other languages: built 18 Dec 2026, Mac and iPhone. Left: try it by dictating in French or Spanish on the Mac; the iPhone with the next phone build. The README's feature list gets it with the release.
    - [ ] Part 2, Hebrew: built 18 Dec 2026, Mac and iPhone (SPEC.md 4.14). Apple's own dictation was tried first and got a third of words wrong, so it's ivrit.ai's Hebrew Whisper (900 MB, downloaded only when Hebrew is chosen, through WhisperKit). Left: try it by dictating in Hebrew on the Mac; on the iPhone with the next phone build, timing a sentence and watching the trace for memory trouble (the app is closed by iOS, or the model fails to load).
    - [ ] Part 3, the languages you speak (SPEC.md 4.14): built 21 Dec 2026, Mac and iPhone. Ticks in Settings, each sentence's language found on the device, English extras for English sentences, Apple Intelligence in eight more languages, emails and tones in any language, Hebrew among others heard again by Hebrew's model. Left: try it by dictating English, French and Hebrew in one go on the Mac and the iPhone; on the iPhone, watch the trace for "heard 1 part again in Hebrew" and how long it takes, and for "memory warning". Spoken commands stay English ("nouvelle ligne" isn't one): add them per language if asked for.
- [ ] Open-source release as Vesper (decided 30 Nov 2026: MIT, the maker's story on the front page, not the Mac App Store). Part 1 was done on 30 Nov 2026 (archive/2026-11-30-vesper.md) and the first download, 0.1, on 1 Dec 2026 (archive/2026-12-01-first-release.md). The README clip was added the same day. Part 2 (FluidAudio's showcase list, awesome lists, AlternativeTo, OpenAlternative, r/macapps, Show HN; Homebrew later) waits until the README and the download have had a final check.
- [ ] iPhone: five ideas from the Wispr Flow study (docs/rivals.md), all picked on 7 Dec 2026, in this order:
  - [ ] A faster finish (archive/2026-12-07-iphone-smoother.md): check the times on a real iPhone.
  - [ ] A full-size listening view, with sounds and a Dynamic Island (archive/2026-12-07-iphone-smoother.md): try the sounds and the island on a real iPhone.
- [ ] iPhone: the new look (archive/2026-12-08-new-look.md): try the keyboard, next words, the bars, the tones, learning from corrections, listening for dictionary words and the app's four pages on a real iPhone.
- [ ] Fewer mistakes (archive/2026-12-08-fewer-mistakes.md): check listening for word list words, and words said twice, on recordings of real voices (`./scripts/check-recordings.sh`), as they've only been measured with computer voices.
- [ ] The iPhone's getting ready after an update (17 Dec 2026, in 1.2): check from a real iPhone's trace that the main processor is quick enough meanwhile ("read in … on the main processor"). Later, perhaps: test autocorrect on real typing mistakes from the ITE typing data (7.3 GB).
- [ ] The Qwen backup (idea 8): only if Apple's model keeps dropping out.
- [ ] Watch Apple's model: it was "not ready" twice on 17 Nov 2026, first while it downloaded after the macOS 27 update, then because test downloads filled the disk (fixed). The menu now says when it's missing. If it keeps dropping out, build the Qwen 3.5 4B backup.

## Ideas, not started

- [ ] Vesper for Windows laptops, after the iPhone app is out on the App Store (decided 9 Dec 2026), then Android. Parakeet runs on Windows, so the speech part carries over; the Fn watching, pasting, the pill and the AI tidy-up (Apple's model is Mac only) need Windows versions. On 18 Dec 2026: waits until there's a Windows PC to try it on; signing it (so Windows doesn't warn on download) will cost money.
- [ ] One microphone class for Mac and iPhone (Recorder and SessionMic are near copies; found in review, 2 Nov 2026). Left for now so the Mac app stays unchanged while the iPhone is new.
