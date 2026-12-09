# Rivals

What other dictation apps do, and ideas Vesper could take from them. A scheduled check runs once a month (on the 1st), adds a dated section at the top, and sends a short report with numbered ideas. Nothing gets built until ideas are picked.

Ideas only: Vesper never copies another app's code, name, wording or look.

## 9 Dec 2026: on the iPhone App Store

The day Vesper's iPhone app came out: the dictation apps and keyboards on the App Store, from their own pages (US store; prices and ratings as shown that day).

**Paid cloud keyboards, the busiest part.** Wispr Flow (4.8 from 21,000 ratings), Willow, Monologue, Aqua Voice, Typeless and Superwhisper, mostly $12 to $15 a month with a free weekly allowance, and a long tail of smaller copies. Most send the voice to a server. From 19 to 22 Nov 2026, Wispr Flow, Aqua Voice, Superwhisper, Raycast and Granola began dictating inside the keyboard without a jump to their app, through an unofficial route that Apple could close.

**On the phone, like Vesper**

- **VivaDicta**: the closest. Free with no subscription, Whisper and Parakeet on the phone with Apple's on-device model, open source; also Apple Watch, Shortcuts and an optional cloud with your own keys.
- **Spokenly**: Parakeet and Whisper on the phone, free; its cloud models are paid.
- **OpenWhispr**: Parakeet through FluidAudio, as Vesper; free on the phone, cloud and meetings paid.
- **KeyVox**: Whisper and Parakeet on the phone, free with small one-off purchases; says it is open source.
- Also **Jot Transcribe**, **VoiceInk**, **Murmur Keyboard** (WhisperKit; the name Vesper had until 30 Nov 2026), **Paraspeech** (paid), **Google AI Edge Eloquent** (free and offline, no keyboard yet) and **Aiko** ($24, for recordings and files rather than typing).

**Built in.** Apple's dictation is free and on the phone. iOS 27's Advanced Dictation Preview drops some filler words, but only on iPhone 17 Pro and iPhone Air. Gboard is free and sends the voice to Google.

**Where Vesper stands.** Free, on the phone and open source together is no longer rare: VivaDicta has all three. Still Vesper's own: no cloud choice at all and nothing to buy, a free Mac app alongside, and tones, statistics and the dictionary in one app.

**Ideas worth a look**

1. Decide on dictating in the keyboard with no jump to the app (the test, SPEC.md 9.8), now that five rivals do it.
2. Say "nothing leaves your iPhone, nothing to buy" plainly at the top of the App Store text: the one thing the others can't say.
3. Shortcuts and Siri, later (VivaDicta).

Sources: App Store pages for [Wispr Flow](https://apps.apple.com/us/app/id6497229487), [Willow](https://apps.apple.com/us/app/id6753057525), [Monologue](https://apps.apple.com/us/app/id6755956193), [Superwhisper](https://apps.apple.com/us/app/superwhisper/id6471464415), [Aqua Voice](https://apps.apple.com/us/app/id6759074969), [Typeless](https://apps.apple.com/us/app/id6749257650), [Spokenly](https://apps.apple.com/us/app/id6740315592), [VoiceInk](https://apps.apple.com/us/app/id6751431158), [VivaDicta](https://apps.apple.com/us/app/id6758147238), [KeyVox](https://apps.apple.com/us/app/id6760396964), [Jot Transcribe](https://apps.apple.com/us/app/id6766447330), [Murmur Keyboard](https://apps.apple.com/app/id6761157714), [Paraspeech](https://apps.apple.com/us/app/id6760249414), [Google AI Edge Eloquent](https://apps.apple.com/us/app/id6756505519), [Aiko](https://apps.apple.com/us/app/aiko/id1672085276), [Gboard](https://apps.apple.com/us/app/gboard-the-google-keyboard/id1091700242); [OpenWhispr for iPhone](https://openwhispr.com/use-cases/iphone), [Spokenly for iPhone](https://spokenly.app/iphone), [Cult of Mac on dictating in the keyboard](https://www.cultofmac.com/?p=943373), [Wispr Flow on iOS 26.4](https://docs.wisprflow.ai/articles/6269634092-adapting-to-ios-26-4), [9to5Mac on iOS 27's dictation](https://9to5mac.com/2026/06/12/ai-advanced-dictation-preview-ios-27-beta/), [Digital Trends on Willow](https://www.digitaltrends.com/phones/you-no-longer-need-willows-pro-plan-for-unlimited-ai-dictation-on-your-iphone/).

## 7 Dec 2026: what makes Wispr Flow's iPhone app feel smooth

A map of Wispr Flow on iPhone (2.0.8), from its own guides, App Store page and public write-ups, beside timings from Vesper's trace on an iPhone 16. Flow itself was not timed.

**Three things make the difference**

1. **It stays in the app you're writing in.** Flow's guides now say its keyboard "records in place" and that the Flow app doesn't need to be open. Vesper's first dictation opens the Vesper app, then you go back and tap the microphone again: about 2.5 to 8 seconds before you can speak. After that, listening starts in under 0.1 seconds.
2. **The text comes quickly.** Wispr says under 0.7 seconds after you stop. Vesper takes 0.2 to 0.8 seconds after up to 4 seconds of speech, about 1 after 7 to 9, and 1.5 to 3 after 11 or more. Reading the speech is quick; the AI tidy-up is the wait. Of 19 dictations it changed 9, left 7 as they were and failed on 3, and six of the seven longest waits got nothing from it.
3. **The first few minutes teach by doing.** One thing on each screen, a progress line, short looping demos, and steps that notice when they're done. Then real practice: a message, an email (seen laid out as one) and something whispered. Wispr's growth lead says three real uses replaced one made-up box. Vesper's iPhone app opens on its settings, with the keyboard steps as text at the bottom.

**How a keyboard can listen**

Apple's documentation doesn't list the microphone among the things a keyboard with Full Access may use. Raycast got round that on 19 Nov 2026 with a small hidden web view inside the keyboard, and KeyboardKit 11.3 has the same as an experiment. That Flow does it this way is a guess. KeyboardKit expects Apple may turn it off or start refusing apps; no refusal was found, and nothing from Apple either way.

Speech could still be read on the phone: a developer reported (FluidAudio issue 1179) a small Parakeet model running inside a keyboard on an iPhone 16 in 23 to 25 MB, against a limit of about 177 MB, reading 10 seconds of speech in 0.23 seconds. On a Mac, Vesper's own models peak at about 65 MB. Not yet known: whether they fit in an iPhone keyboard, and whether Apple's AI model answers there.

**Also worth noting**

- While listening, Flow's whole keyboard becomes a large moving waveform with a cancel and a tick. Vesper shows small bars above the letters.
- It starts from the Action Button, Back Tap, Control Centre, the Lock Screen and Shortcuts, with a timer in the Dynamic Island, and has start and stop sounds.
- It shows how many words you've dictated, your average words a minute and how many days in a row you've used it.
- Vesper already has: no account, no word limit, works offline, 15 minutes at a time (Flow stops at 5), typing by swiping.

**Ideas worth taking**

1. A faster finish: tidy each sentence while the person is still talking, run the "no wait" fix and the tidy-up together, and skip the AI when there's nothing to fix. Aim: under a second.
2. Listening in the keyboard, as a test first, with today's way kept for when it doesn't work.
3. A proper first run: one thing on each screen, steps that notice when they're done, the speech model getting ready meanwhile, then practising a message, an email and a whisper.
4. A full-size listening view with live words, sounds and taps you can feel, and the Dynamic Island.
5. Statistics: words dictated, average words a minute and days in a row. Only the numbers are kept, on the device, never the words.

Left out on purpose: accounts, a paid plan, features locked until you've dictated enough, meeting notes, and anything that sends speech away.

Sources: [Flow on recording in place](https://docs.wisprflow.ai/articles/6269634092-adapting-to-ios-26-4), [Flow keyboard set-up](https://docs.wisprflow.ai/articles/7453988911-set-up-the-flow-keyboard-on-iphone), [Flow set-up guide](https://docs.wisprflow.ai/articles/3152211871-setup-guide), [Try Flow in your apps](https://docs.wisprflow.ai/articles/7523910584-try-flow-in-your-apps-ios-post-onboarding-experience), [Flow shortcuts](https://docs.wisprflow.ai/articles/1986921789-how-to-set-up-flow-shortcuts-for-iphone), [Wispr on speed](https://wisprflow.ai/research/technical-challenges), [Attio interview](https://atlas.attio.com/replace-the-workflow), [KeyboardKit on Raycast](https://keyboardkit.com/blog/2026/11/20/raycast-has-solved-keyboard-dictation-without-main-app-round-trip), [KeyboardKit 11.3](https://keyboardkit.com/blog/2026/11/21/keyboardkit-11-3-improved-dictation-system-shortcuts-and-more), [Raycast for iOS changelog](https://www.raycast.com/changelog/ios), [FluidAudio issue 1179](https://github.com/FluidInference/FluidAudio/issues/1179), [Apple on keyboards and Full Access](https://developer.apple.com/documentation/uikit/configuring-open-access-for-a-custom-keyboard).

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
