# Rivals

What other dictation apps do, and ideas Vesper could take from them. A scheduled check runs once a month (on the 1st), adds a dated section at the top, and sends a short report with numbered ideas. Nothing gets built until ideas are picked.

Ideas only: Vesper never copies another app's code, name, wording or look.

## 1 Dec 2026: monthly check

The first full check, Wispr Flow first. A quiet month for dictation itself: most rivals spent it on meeting notes, new platforms and their own cloud models. No GitHub issues yet.

**What's new**

- **Wispr Flow.** Canto-2, a new cloud speech model (24 Nov): it says a third fewer errors across 14 languages, and its hardest dictionary words heard right 69% of the time, up from 41%. Its dictionary can pin important words and ranks them by use (cloud model only). On iPhone (27 Nov): start and stop sounds for keyboard dictation, and iOS Text Replacements now expand in its keyboard. Warns straight away when the microphone hears nothing (9 Oct), and offers to add a language you seem to speak. The rest was meeting notes (Notetaker free on iPhone, summaries in other languages), dark mode and team plans. No new coding, screen-reading, style or command features since the file tagging and variable names of 2025.
- **Superwhisper** 3.4 (19 Nov): double-tap shortcuts, a Shortcuts tab, a "Send" shortcut (paste then press Return) and a live English model. 3.5 (27 Nov): a new home screen. Now on Linux too.
- **Aqua Voice**: an Android app (October); select text, say a change, and it rewrites it in place.
- **Willow**: nothing new found since July (free unlimited dictation on iPhone, a faster cloud model).
- **Monologue**: a cancelled recording is now kept so it can be tried again; a guided Action Button set-up on iPhone; its keyboard gained word suggestions and Cancel and Stop keys.
- **VoiceInk** 2.20 (September, nothing newer found): learns dictionary words from corrections, quick history, start with a mouse button.
- **FluidVoice** 1.6.13: Qwen3-ASR as an on-device model, and Apple Intelligence for its Command Mode on macOS 27. Earlier 1.6 releases added meeting recording.
- **Handy**: nothing new found beyond 0.10.2 (see 30 Nov).
- **Apple's own dictation** (macOS 27): better punctuation and capitals from an on-device model, but only on M3 or later with 12 GB or more, English only, and still no editing commands on the Mac (iOS 27 got some).

**Vesper already has**

Double tap to start (Superwhisper's new shortcut), "press enter" at the end to send (Superwhisper's Send), rewriting selected text by voice (Command Mode, as Aqua's edit), learning word list fixes from corrections (VoiceInk, Wispr), Recent dictations, and Apple Intelligence for commands (FluidVoice). Pinning dictionary words needs a model that can be steered by the list; FluidAudio's version of that was tried on 17 Nov 2026 and dropped (docs/architecture.md).

**Ideas worth copying**

1. Say straight away when the microphone hears nothing, instead of "Didn't catch that" only after you stop (Wispr).
2. Keep a cancelled recording in memory so "Try the last recording again" can bring back an accidental Escape (Monologue).
3. Start and stop sounds on the iPhone keyboard, as the Mac has (Wispr).
4. Say in the README that Vesper works on any Apple silicon Mac and has spoken commands, where Apple's new dictation needs M3 or later and has none on the Mac.

Sources: [Wispr Flow, what's new](https://wisprflow.ai/whats-new), [9to5Mac on Canto-2](https://9to5mac.com/2026/11/25/wispr-flow-improves-dictation-accuracy-with-new-canto-2-speech-to-text-model/), [Superwhisper changelog](https://superwhisper.com/changelog), [Aqua Voice on Android](https://www.morningstar.com/news/business-wire/20261006971603/mailto:austin@aquavoice.com), [Willow on Digital Trends](https://www.digitaltrends.com/?p=5990344), [Monologue on the App Store](https://apps.apple.com/app/id6755956193), [VoiceInk on Releasebot](https://releasebot.io/updates/beingpax/voiceink), [FluidVoice 1.6.13](https://newreleases.io/project/github/altic-dev/FluidVoice/release/v1.6.13), [Apple: dictate on Mac](https://support.apple.com/guide/mac-help/mh40584), [MacStories macOS 27 review](https://www.macstories.net/stories/macos-27-the-macstories-review/8/), [TidBITS](https://tidbits.com/?p=75645).

## 30 Nov 2026: how Handy and FluidVoice work

How the open-source rivals are built, from reading both projects' code (nothing was built or run).

- **Handy** (github.com/cjpais/Handy; MIT; about 38,000 stars by a mirror's count; version 0.10.2). Mac, Windows and Linux, written in Rust with a web-style screen (Tauri). Dozens of speech models (Whisper, Parakeet v2, v3 and Ultra, Canary, Qwen3-ASR and more) all run through one library on the graphics chip (Metal), not the Neural Engine. Live text for models that can stream, otherwise in pieces or at the end; Silero voice detection. Hold or toggle a key; Fn works on Apple keyboards. Pastes with ⌘V or types; other paste keys for other systems. Tidy-up: fixed rules for fillers and stutters, fuzzy custom words, then an optional AI (OpenAI, Anthropic, Groq and others, or Apple's on-device model), and a hook for your own script. Nothing reads the screen or the text before the cursor; no snippets or spoken commands; no iPhone. Extras: history, sounds, mute while recording, AirPods and lid-shut microphone handling, command line and Raycast control.
- **FluidVoice** (github.com/altic-dev/FluidVoice; GPLv3; about 13,400 stars; v1.6.13, 13 Nov 2026). Mac only, Swift, on a fork of FluidAudio like Vesper; about 280,000 lines with tests (Vesper: about 11,000). Many models: its own "Fluid Speech", Parakeet v2 and v3, streaming models, Qwen3-ASR, Apple's own speech, Whisper for Intel Macs. Live preview by reading the recording again on a timer, as Type as I speak does. Hold or tap a hotkey; Fn works; "hold Space to mute" pauses inside a dictation. Pastes with ⌘V, restores the clipboard, checks the paste arrived and finds the V key on other keyboard layouts. AI tidy-up ("Fluid Intelligence") is its own on-device model but closed source, only in official builds; or your own cloud AI key. Reads the text before the cursor and, if turned on, the screen (Accessibility or reading the pixels). Learns word list entries from your corrections. Says it has an iPhone beta on TestFlight (closed source) and Windows and Linux betas. Anonymous usage counts on by default. Also meeting recording with speaker labels.
- **Only Vesper, as far as was found:** double tap Fn, spoken commands ("new line", "question mark"), snippets, British spelling, and everything on the device and open, the AI included.
- **Idea worth taking:** Handy puts the old clipboard back only once the app has actually taken the pasted text (a "promised" clipboard item). Vesper restores after a fixed 0.6 seconds (Paster.restore), so a slow app could paste the old clipboard instead.

## 30 Nov 2026: first look

A short look while deciding whether to release Vesper for other people. The first full check, Wispr Flow first, runs on 1 Dec 2026.

- **Free, open-source Mac dictation apps that also run Parakeet on the Mac already exist:** Handy (MIT; Mac, Windows and Linux), FluidVoice (GPLv3, Mac only, built on FluidAudio like Vesper), OpenWispr (MIT), FreeFlow, and smaller ones such as Parrotflow and sebsto/wispr. Star counts are in the section above.
- **What could set Vesper apart:** an open-source iPhone app and keyboard (FluidVoice's iPhone beta is closed source; Handy has none), and the AI tidy-up with Apple's own on-device model.
- **The Mac App Store is not an option.** Apple's sandbox blocks the Accessibility features Vesper uses to paste into other apps and read the text before the cursor, and App Review has rejected dictation apps for using them (guideline 2.4.5; WhisperPad, 2026). Wispr Flow and most rivals are downloads from their own websites instead.

Sources: [openalternative.co, Wispr Flow alternatives](https://openalternative.co/alternatives/wisprflow), [FluidVoice 1.6.1 write-up](https://explainx.ai/blog/fluidvoice-macos-open-source-dictation-fluid-intelligence-2026), [Apple forums: Accessibility in sandboxed apps](https://developer.apple.com/forums/thread/707680), [Apple forums: rejection under 2.4.5](https://developer.apple.com/forums/thread/820594), [Michael Tsai: WhisperPad rejected](https://mjtsai.com/blog/2026/06/03/whisperpad-rejected-from-the-mac-app-store/).
