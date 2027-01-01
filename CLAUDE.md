# Vesper: Claude context

## What it is

A Mac menu bar app for dictation, free and open source (MIT): an alternative to Wispr Flow and to Apple's own dictation. Double-tap Fn to start listening, double-tap Fn again to stop, and the text appears wherever the cursor is, in any app. Speech turns into text on the Mac itself, with NVIDIA's Parakeet speech model (Parakeet Ultra to start with, or Bark 3.0 Clean, which drops "um", false starts and repeated words). Nothing leaves the Mac. There's also an iPhone app plus a keyboard (SPEC.md 9), going out through TestFlight and then the App Store.

Made by Jude Lewis with Claude Code. Free, never for sale. Mac downloads are GitHub releases; the iPhone app goes through TestFlight and the App Store (SPEC.md 10). The Mac App Store can't take it (its apps can't watch the Fn key or paste into other apps).

The app was called Murmur until 30 Nov 2026, and the code's names followed on 1 Dec 2026. Only hidden ids keep the old name, on purpose: the bundle ids (com.judelewis.murmur...), the iPhone's App Group and its Library/Murmur folder, the murmur://start link and the log subsystem. Changing them would reset permissions and make phones lose their settings. See docs/architecture.md, "Renamed from Murmur to Vesper".

A CLAUDE.local.md beside this file (not committed) may hold one person's own set-up and preferences; read it if it's there.

## Stack

- Swift 6.2 and Swift Package Manager for the Mac app, with no Xcode project. Everything is plain text files.
- Apple's FoundationModels (Apple Intelligence, on the Mac, free and offline) for the AI tidy-up, Command Mode and fixing self-corrections.
- AppKit for the menu bar, the event tap and the floating pill; SwiftUI inside the pill and the word list window.
- iPhone: an app and a keyboard extension in SwiftUI and UIKit, built from iPhone/Vesper.xcodeproj (written by hand; its folders App, Keyboard, Shared, Island and Activity are picked up automatically, so new files need no project edits). It uses VesperCore and VesperSpeech from the Swift package.
- FluidAudio (github.com/FluidInference/FluidAudio) for speech to text, with `traits: []` so only its speech-to-text part is built.
- WhisperKit (github.com/argmaxinc/WhisperKit, 1.2.0) for Hebrew only, with ivrit.ai's Hebrew Whisper, which Vesper downloads itself (HebrewModel).
- Sparkle (pinned to 2.10.1) for the Mac app's automatic updates; make-app.sh puts it in Contents/Frameworks, and its tools are in .build/artifacts/sparkle/Sparkle/bin.
- Swift Testing for unit tests (`import Testing`, `@Test`, `#expect`).
- Signed with the Developer ID certificate for everyday installs and releases alike (Apple Development where there's no Developer ID), so macOS permissions survive rebuilds and carry between a download and an install; releases are also checked by Apple (notarisation).

## Commands

| What | Command |
| --- | --- |
| build | `swift build` |
| unit tests | `swift test` |
| check the speech model end to end | `./scripts/check-speech.sh` (makes speech with `say`, transcribes it, prints OK or NOT OK) |
| try any recording | `.build/debug/Vesper --transcribe file.wav [--exact] [--whisper] [--ignore-quieter] [--listen-for "Siobhan,Vesper"] [--language en,fr,he]` (with more than one language, says which each part was found to be in) |
| is it a whisper? | `.build/debug/Vesper --whispering file.wav` (each half second: speech heard, how much of it hums like a voice, and whether it's a whisper) |
| try Type as I speak on a recording | `.build/debug/Vesper --live file.wav` (what would be on screen each second, how much was corrected, then the finished text and the all-at-once text) |
| check the AI tidy-up end to end | `./scripts/check-tidy.sh` (made-up dictations through Apple's model, prints OK or NOT OK; run after a macOS update) |
| try the AI tidy-up on any text | `.build/debug/Vesper --tidy "so i was thinking we could go to the park what do you think"` or `--tidy-file lines.txt` (each line as if the speech model wrote it, with timings; `--replies` shows what Apple's model wrote when the final check changed or refused it) |
| see the set-up window without a screen | `.build/debug/Vesper --set-up-pictures folder` (a picture of each state, light and dark) |
| see what Vesper reads before the cursor | `.build/debug/Vesper --before` (click into a text box within 2 seconds; prints the app, the text and whether it's mid-sentence) |
| measure the iPhone keyboard | `./scripts/keyboard-bench.sh` (pretend typists on 2,000 real sentences, and 5,427 real swipes; downloads 330 MB to a temporary folder) |
| try the faster finish on a recording | `.build/debug/Vesper --ahead file.wav [--exact or --ultra]` (plays it at its own speed, reading along as the iPhone does, then times the wait at the end both ways) |
| download a speech model as the iPhone does | `.build/debug/Vesper --fetch folder [--ultra or --exact] [file.wav]` (only the files, into a folder of its own, then loads it and writes the recording; delete the folder after) |
| try a dictation finished before the model is ready | `.build/debug/Vesper --straight-away file.wav [--exact or --ultra]` (loads both copies as the iPhone does, asks for the text at once, and says which copy wrote it and when) |
| try spoken edits on any text | `.build/debug/Vesper --edit "Hi Sam, lunch on Monday? No, start again. Hi Sam, lunch on Friday?"` or `--edit-file lines.txt` (what Vesper would ask, and the text after a yes) |
| try the on-device AI | `.build/debug/Vesper --rewrite "make this friendlier" "Send me the report."` or `--fix "Monday, no wait, I mean Tuesday."` |
| install and run | `./scripts/install.sh` (build, wrap as Vesper.app, sign, put in /Applications and open; or on another Mac named in scripts/install-target) |
| install on an iPhone | `./scripts/install-phone.sh` (build, sign, install, open; the phone's id in scripts/phone-target; phone unlocked, plugged in or on the same Wi-Fi); `--test` first for the build whose keyboard listens by itself (SPEC.md 9.8) |
| make a release | `./scripts/release.sh` (Developer ID, notarised disk image, GitHub release); `--check` makes the disk image only |
| send the iPhone app to Apple | `./scripts/release-phone.sh` (signed for the App Store, uploaded for TestFlight); `--check` signs without uploading |
| make the App Store pictures | `./scripts/app-store-pictures.sh` (in the iPhone simulator: the app's screens and the keyboard dictating into Messages; into build/app-store-pictures) |
| read the app's log | `/usr/bin/log show --last 10m --predicate 'subsystem == "com.judelewis.murmur"' --style compact` |

The pre-commit hook (.githooks/pre-commit) runs `swift build` and `swift test`, and builds the iPhone app when anything it uses has changed. A fresh clone needs `git config core.hooksPath .githooks` once.

## Folder map

```
Sources/VesperCore/        Plain logic, no AppKit or audio; all of it tested
  DoubleTap.swift          When Fn presses and releases make a double tap
  FnWatcher.swift          Raw key events to "double tap" or "Escape"
  DictationFlow.swift      The on/off switch: idle, recording, transcribing
  Tidy.swift               Model text to pasted text; the recent list
  BritishSpelling.swift    American to British spelling, from a fixed word list
  English.swift            UK or US English: which a new copy starts on
  DictationLanguage.swift  Each language Vesper hears: English, or one of 25 others, and which Apple's model knows
  LanguageMix.swift        The languages you speak (SpokenLanguages); each sentence's language; Hebrew spotted among others
  LanguageWords.swift      Each AI language's own fillers, small words, "no wait" cues, examples, greetings and sign-offs
  MixedDictation.swift     A dictation in more than one language: English parts the English way, the others their own
  HebrewModel.swift        Hebrew's own speech model: its files, their fingerprints, how much has downloaded, and when the iPhone loads it beside the main one
  WordList.swift           The user's own word list (words.txt), and writing it back
  WordFix.swift            Spotting word list fixes in a corrected dictation
  CorrectionWatch.swift    Mac: when to look at a corrected dictation again, and which words to learn; Fix last dictation's rules
  SoundAlike.swift         How alike two words sound: a mishearing, or a change of mind
  ListenFor.swift          Word list words to listen for by their sound, and the check on what was heard
  Repeats.swift            Words said twice by accident, taken out ("to this, to this version")
  Snippets.swift           Say a phrase, get saved text
  Clipboard.swift          When to put the old clipboard back after a paste
  SpokenCommands.swift     "new line", "new paragraph", "press enter"; Tidy.dictation, the whole order
  SpokenPunctuation.swift  "question mark" and friends become symbols; full stops that can't be real go
  SpokenSymbols.swift      Brackets, quotes and slashes said out loud; letters said one by one; doubled marks
  Ducking.swift            Turning music down while listening (Mac)
  OnDeviceAIPrompts.swift  Command Mode and self-correction prompts and checks; Whisper mode's boost; ⌃⌘V; microphone choice
  Whispering.swift         Whisper mode: Automatic, Always or Off, and hearing a whisper as you talk (a voice hums, a whisper doesn't)
  AITidy.swift             AI tidy-up: the instructions for Apple's model and the check that it only tidied
  TidyAhead.swift          A faster finish: the AI tidy-up in pieces, most of them asked about while you talk
  WrittenNumbers.swift     Numbers as digits by fixed rules: money, percentages, years, times, over ten
  SpokenEdits.swift        "Delete all that, start again" in a dictation: spotting it, the question, and the change
  SpokenExtras.swift       "Literal" before a command, emoji by name, lists from "one ... two ..."
  EmojiNames.swift         Every emoji's Unicode name, for emoji by name (made by scripts/make-emoji-names.py)
  Styles.swift             Tones: names, symbols and lines shared by Mac and iPhone; for each app on the Mac
  LiveTyping.swift         Type as I speak: which words to show, corrections, and what to delete and type
  Context.swift            Emails laid out as emails, "scratch that", and quieter voices left out
  Stats.swift              Words dictated, words a minute and days in a row: only numbers
  SetUp.swift              The Mac's set-up window: each step's state and button, and when it opens
  FirstRun.swift           iPhone: the first run's screens, and which comes next
  MilkyWay.swift           iPhone: the stars in the app's skies, which move with your voice
  VoiceBars.swift          iPhone: the keyboard's bars, and how loud your voice is from moment to moment
  HomePage.swift           iPhone: the app's greeting, its one-word status and the newest words
  AppleIntelligence.swift  iPhone: whether Apple Intelligence can be used, and what Home and Settings say if not
  Listening.swift          iPhone: the keyboard's listening view and sounds, and what the Dynamic Island shows
  PhoneLink.swift          iPhone: what the keyboard shows, sends and types; the letters page's shift and capitals; the 10 minute session
  KeyboardLayout.swift     iPhone keyboard: where each key is, and what fingers on them press
  SmartKeys.swift          iPhone keyboard: which letter a touch meant, by what's likely next
  TouchHabit.swift         iPhone keyboard: where this person's fingers land, learnt from words typed right
  Autocorrect.swift        iPhone keyboard: the word most likely meant by a mistyped one
  TypingWords.swift        iPhone keyboard: reading and searching its word list
  NextWords.swift          iPhone keyboard: the words likeliest to come next
  WordsAfter.swift         iPhone keyboard: which words follow the one or two before, for the keys and autocorrect
  Twins.swift              iPhone keyboard: "ill" or I'll, "its" or it's, from the words either side
  Emoji.swift              iPhone keyboard: the emoji page's list, and the ones used lately
  DictionaryOffer.swift    iPhone keyboard: learning words from corrections, or asking about them
  SwipeTyping.swift        iPhone keyboard: the word most likely meant by a swipe across the letters
  KeyboardEar.swift        iPhone, a test: the keyboard listening by itself, its crash guard and its settings
  KeyTyping.swift          iPhone keyboard: what each key, or a swipe, deletes and types; suggestions
  CursorMoves.swift        iPhone keyboard: where the cursor goes as held space moves
  Feedback.swift           Send feedback, Mac and iPhone: the form's link, and the Mac's details for it
  LinkStore.swift          iPhone: the files the app and keyboard share, and their trace
  ModelFiles.swift         How much of the speech model has downloaded, what a stopped download leaves, and how it's loaded (ModelLoad)
  PreparedCopies.swift     iPhone: the old copies of the speech model iOS leaves behind at each update, and clearing them
  QuickCopy.swift          iPhone: whether the main processor's quick copy of the speech model is worth trying, and why it failed
  ReadyWait.swift          iPhone: the card while the voice model downloads and tunes in: its bar, steps and time left
  Unsent.swift             iPhone: Try again, a dictation that didn't come through kept for a day
Sources/VesperSpeech/      Shared by Mac and iPhone: needs FluidAudio, WhisperKit, the microphone or Apple Intelligence
  Transcriber.swift        Loading the Parakeet model and transcribing
  HebrewTranscriber.swift  Hebrew: downloading ivrit.ai's Whisper (carrying on after a stop) and transcribing with WhisperKit
  SpeechModel.swift        Ultra (Parakeet Ultra), tidy (Bark 3.0 Clean) or exact (Bark 3.0)
  ReadAhead.swift          A faster finish: reads a recording while it's being made, for TidyAhead
  MonoMix.swift            One microphone buffer to mono samples and a loudness level
  OnDeviceAI.swift         Apple's on-device AI model (FoundationModels): tidy-up, Command Mode, self-corrections, time limits
Sources/VesperUI/          SwiftUI for the dictionary: the Mac's window (WordsView), the forms and WordsModel, shared with the iPhone
Sources/Vesper/            The app: wires the logic to the Mac
  main.swift               Starts the app; also the --transcribe and other test modes
  AppDelegate.swift        Menu bar, and each dictation from microphone to paste
  FnKeyMonitor.swift       Event tap that spots Fn (double tap and hold) and Escape
  Recorder.swift           Microphone into memory
  Paster.swift             Clipboard (as a promise) and Command-V, then restores the clipboard
  Pill.swift               The black pill at the bottom of the screen
  Permissions.swift        Microphone, Accessibility, and the Fn key setting
  SetUpWindow.swift        The set-up window (SwiftUI), and its pictures for --set-up-pictures
  Updates.swift            Automatic updates with Sparkle; a found update waits in the menu
  Settings.swift           Menu choices, and where the word list and snippets live
  SystemVolume.swift       The Mac's output volume, for turning music down
  Selection.swift          The selected text in the app in front, for Command Mode
  FixWindow.swift          Fix last dictation (⌃⌘E): the small window to put the last dictation right
  LiveTyper.swift          Type as I speak: reads the whole recording again each second, types and corrects
  Microphones.swift        The Mac's microphones (Core Audio) and whether the lid is shut
  Log.swift                The app's log: Fn timings and what Vesper did, never words or typed keys
iPhone/                    The iPhone app and keyboard
  Vesper.xcodeproj         VesperPhone (the app), VesperKeyboard and VesperIsland (the Dynamic Island); VesperPhoneTest and VesperKeyboardTest are the same with KEYBOARD_MIC (SPEC.md 9.8)
  App/                     PhoneVesper (model, sessions, answering the keyboard), SessionMic, the four pages (ContentView, HomeView, DictionaryView, ToneView, SettingsView) and their look (Look), LanguagesSheet (the languages you speak), AIDifferenceSheet (what works without Apple Intelligence), the first run (FirstRunModel, FirstRunView), Island (tells the Dynamic Island)
  Keyboard/                KeyboardViewController, KeyboardView, KeyTouchArea (the keys, in UIKit), SuggestionBar, EmojiPage and ListeningView; KeyboardEar (the test only); KeyClicks (the click on each key); words.txt, next-words.txt, words-after.txt, twins.txt, pairs.txt and emoji.txt, its lists (made by scripts/make-word-list.py, make-next-words.py, make-words-after.py, make-twins.py, make-pairs.py and make-emoji.py)
  Shared/                  The shared folder, Bell (nudges between app and keyboard), MilkyWayView (the stars, and the dusk colours) and Sounds
  Activity/, Island/       The Dynamic Island and Lock Screen: what's shared by app and widget, and the widget
  Config/                  Info.plist and entitlements for each target
  Screenshots/             The App Store pictures, as a UI test (VesperScreenshots); run by app-store-pictures.sh
Tests/VesperCoreTests/     Unit tests, named by SPEC.md section; RulesTests checks project rules; KeyboardBench measures taps and swipes on real sentences and swipes (only when given them)
Resources/Info.plist       Name Vesper, bundle id com.judelewis.murmur; menu bar only; microphone reason
Resources/Vesper.entitlements  Microphone and Contacts under the hardened runtime, for releases
Resources/Logo/vesper.svg  The logo (starlings at dusk); scripts/make-icons.sh turns it into both app icons
scripts/                   make-app.sh, sign-app.zsh, install.sh, install-phone.sh, release.sh, release-notes.sh, release-phone.sh, app-store-pictures.sh, check-speech.sh, check-tidy.sh, make-icons.sh, make-sounds.py, make-word-list.py, make-next-words.py, make-words-after.py, make-twins.py, make-pairs.py, make-emoji.py, make-emoji-names.py, keyboard-bench.sh and make-bench-data.py; logged-in-session.zsh (signing over SSH); apple-key.zsh (signing in to Apple)
docs/architecture.md       How a dictation works step by step, where things live, and why
docs/rivals.md             What other dictation apps do; a monthly check adds to it
docs/app-store.md          The iPhone app's App Store and TestFlight text, and the notes for Apple's review
PRIVACY.md, SECURITY.md, CONTRIBUTING.md, CHANGELOG.md   The usual public pages; CHANGELOG gets each release
BRAND_GUIDE.md             Vesper's voice, names and colours: check new wording against it
.github/ISSUE_TEMPLATE/    The form for reporting a problem
archive/                   Finished TODO items
```

## Rules

- Plan first. For anything beyond a trivial change, show the plan and wait for the go-ahead.
- The order of work: plan, build with tests, /code-review and fix what it finds, `./scripts/install.sh`, commit and push once the pre-commit check passes, then try it by dictating into real apps.
- Keep the docs current: in the same change as any behaviour change or decision, update SPEC.md, docs/architecture.md and TODO.md (finished items to archive/).
- Logic goes in `VesperCore` as plain functions with tests. The `Vesper` target only connects AppKit, audio and FluidAudio. If something is hard to test, the logic is in the wrong place.
- Add or update tests in the same change as any feature. Each test suite's name starts with the SPEC.md section it proves, such as "2.1 Double tap Fn"; RulesTests checks those sections still exist.
- A repeated mistake becomes a test in RulesTests, not another line of prose.
- After changing the app, run `./scripts/install.sh` so the copy in Applications is the new one.
- After upgrading FluidAudio, run `./scripts/check-speech.sh`.
- British English in all user-facing text (the app can write US English for the user; its own wording stays British). No em dashes anywhere, in text or comments (RulesTests checks). Menu and pill wording must make sense to someone who doesn't code.
- The repo is public (github.com/JudeLewis/vesper). Keep secrets and personal details (device ids, addresses, home set-ups) out of committed files; they go in CLAUDE.local.md or the gitignored scripts/install-target, scripts/phone-target and scripts/appstore-key. Never commit or push over failing checks.
- Public wording reads like a professional project: notes say what was decided and why, never who asked, and nothing about the people testing it. Personal try-it lists go in CLAUDE.local.md, not TODO.md. RulesTests checks for device ids, personal email and family mentions.
- Each change people would notice goes under "Unreleased" in CHANGELOG.md; a release moves it under its version.
- Never commit anything from `.env` files.

## Gotchas

Format: **Rule**: why it matters.

- **In Claude's sandbox, fetch packages with `--disable-dependency-cache`**: `swift package resolve` failed on 2 Nov 2026 because the shared cache in ~/Library/Caches is out of bounds. `swift build` and `swift test` work once packages are fetched.
- **The 🌐 key sends its own key press (code 179) as well as Fn (63)**: it counted as "another key" and the double tap never fired on a MacBook Air (2 Nov 2026). FnWatcher ignores Fn's own codes. Enforced by the "2.1 Double tap Fn: keyboard events" tests.
- **Use `/usr/bin/log`, not `log`**: in zsh `log` is a built-in command, so `log show` fails with "too many arguments" (2 Nov 2026).
- **Don't use `CGEvent.timestamp` for timing**: on Apple silicon it counts clock ticks, not nanoseconds. FnKeyMonitor uses `ProcessInfo.systemUptime` (2 Nov 2026).
- **The Mac only sees Library/ inside an iPhone App Group folder**: `devicectl` listed nothing and couldn't copy files at the top of group.com.judelewis.murmur, though the app had written them (2 Nov 2026). The shared files live in Library/Murmur.
- **Open a newly installed iPhone app by hand the first time**: `devicectl` refused to launch it ("invalid code signature, inadequate entitlements") until the icon was tapped once; after that it launched fine (2 Nov 2026).
- **Every iPhone install makes the model get ready again, for minutes**: iOS drops the copy prepared for the iPhone's chip when the app is reinstalled. On 2 Nov 2026 it took 75 seconds to 5.5 minutes per install. Keeping the same build number doesn't help (tested: still 75 seconds). Later opens of the same install take 0.4 seconds. The app shows a "Getting Vesper ready" card with a timer and keeps the screen awake; install-phone.sh keeps trying to open the app until the phone is unlocked. Bundle phone changes into few installs.
- **Type as I speak must read the whole recording, not short pieces**: reading the last few seconds gave stray full stops and doubled words that reading it all at once didn't (8 Nov 2026). Check with `Vesper --live`: "Finished" should match "All at once".
- **The first load of each speech model takes about a minute**: macOS prepares the model for the Neural Engine once; later loads take under a second (seen 2 Nov 2026). Not a hang. After a macOS update it happens again: 2.5 minutes after the macOS 27 update (17 Nov 2026).
- **After a macOS update, Apple's AI model isn't there for a while**: on 17 Nov 2026, just after the macOS 27 update, FoundationModels said "model not ready" for about 20 minutes while the new model downloaded (and again later from low disk space, below). The AI tidy-up, Command Mode and the "no wait" fix all skip quietly until then. Check with `./scripts/check-tidy.sh`.
- **Keep well over 10 GB free**: on 17 Nov 2026 10 GB of test models took free space down to 12 GB, and macOS removed Apple Intelligence's model to make room (FoundationModels: "model not ready" for over an hour), so the AI tidy-up stopped. Put big test downloads in the scratchpad and delete them as soon as the test is done; check with `df -h /`. Each install of the iPhone app in a simulator also leaves over 1 GB of prepared model in the app's Library/Caches there (13 GB by 7 Dec 2026); app-store-pictures.sh clears it.
- **Ask the app in front for its focused text box, not the system-wide element**: on macOS 27 the system-wide "focused element" failed every time (-25204, 18 Nov 2026), so the text before the cursor was never read and dictations mid-sentence still got a capital. Selection.focusedElement asks the app by its process id first. Check with `.build/debug/Vesper --before`.
- **Over SSH a Mac can't sign**: codesign gave errSecInternalComponent on 29 Nov 2026, even after unlocking the keychain in another SSH session. install.sh, install-phone.sh and release.sh therefore run themselves again through tmux (scripts/logged-in-session.zsh), in the Mac's logged-in session where the keychain is open. If tmux isn't running (after a restart, before login), log in on that Mac first. Builds that don't sign (the pre-commit hook, `swift build`) are fine over SSH.
- **If Xcode won't make the Developer ID certificate, make it on developer.apple.com**: on 1 Dec 2026 Xcode said "only the account holder" can, though the Apple ID was the Account Holder (Xcode showed it as Admin). A certificate request uploaded at developer.apple.com worked; then allow codesign to use the key once (Always Allow), or release.sh waits on a hidden box. Signing that waits minutes for that box fails with "timestamps differ"; just run it again.
- **A keyboard has no width the first time it's drawn**: working key sizes out from it crashed the iPhone keyboard every time it opened (8 Dec 2026). KeyboardLayout takes any width under 200 as 200. Enforced by the 9.2 tests.
- **Never load a speech model in the keyboard while the app is using one**: iOS closed the iPhone keyboard twice on 8 Dec 2026, as a keyboard may use little memory. The test keyboard waits until the app has got the model ready and has no session, keeps the model once loaded, and checks the free memory first (docs/architecture.md).
- **Try a rule that changes words on lots of ordinary sentences first**: the first version of Repeats passed its tests but wrongly changed 174 of two million sentences from Tatoeba, and FluidAudio's word listening, unchecked, harmed other words (8 Dec 2026).
- **Load the main processor's copy of the speech model before the Neural Engine's, never alongside**: Core ML loads one model at a time in an app, so the quick copy waited for the slow one, even when started first, and the iPhone's "ready straight away" wasn't (31 Dec 2026). Transcriber's `standInFirst`; check with `Vesper --straight-away`.
- **Wake Apple's model before asking it**: cold, the first answer after a pause took over the 2.5 second limit and the dictation wasn't tidied (17 Nov 2026). OnDeviceAI.warmUpTidy runs when listening starts.
- **A copy built from main can't check for updates by hand until 0.3 is released**: since 11 Dec 2026 Vesper only takes a signed appcast.xml (SURequireSignedFeed), and 0.2's isn't signed, so "Check for updates…" shows an error on installed test builds. Not a bug: release.sh signs every appcast from 0.3 on, and 0.2 itself still updates as before.
- **Give the keyboard's key view a background, never `.clear`**: on iOS 26 touches where nothing was drawn passed it by, so taps between keys (a third of the keyboard) typed nothing and fast typing lost letters (17 Dec 2026). RulesTests checks it.
- **Fetch packages before committing in a new git worktree**: the pre-commit hook's `swift build` failed with "Couldn't check out revision" on 1 Jan 2027, as git's own settings inside a hook reached the package checkouts. Run `swift package resolve` and `xcodebuild -resolvePackageDependencies` there first.
- **Judge a sentence by its loudest word when leaving out quieter voices**: averaging a whole sentence cut off the trailing-off end of the user's own dictation (30 Nov 2026). QuietVoices keeps a sentence if its loudest word is at least a quarter of the voice's usual loudness, and cuts nothing if more than half would go. Enforced by the "4.10" tests.

## Sources of truth

- SPEC.md: what Vesper does. Wins on behaviour.
- docs/architecture.md: how it works and why it is built this way.
- TODO.md: what to do next.
- docs/rivals.md: what rival apps do; a scheduled Claude session adds to it on the 1st of each month.
- FUTURE_TEST.md: what is not tested automatically, and why.
- README.md: the front page for people who download it.
