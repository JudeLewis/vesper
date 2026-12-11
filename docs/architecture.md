# How Vesper works, and why

The project's memory: how the pieces fit, where things live, and why each choice was made. Keep it current with every change (CLAUDE.md, Rules).

## One dictation, start to finish

1. **Launch** (AppDelegate). Vesper adds its wave icon to the menu bar, asks for the microphone and Accessibility, starts watching the keyboard (FnKeyMonitor), and loads the speech model in the background (Transcriber). Once Accessibility is allowed, the pill says "Vesper is ready".
2. **Fn, Fn** (FnKeyMonitor, then FnWatcher and DoubleTapDetector in VesperCore). An event tap passes every key straight on to the app in front, and hands Fn's presses and releases to FnWatcher, which decides when they make a double tap. Escape is reported the same way.
3. **Listening** (DictationFlow, Recorder, Pill). Holding Fn for half a second also starts it (FnWatcher's hold, checked by a timer since nothing else happens while a key is held); letting go is step 4. The volume drops to a quarter (Ducking, SystemVolume). The on/off switch moves to recording. A fresh Recorder takes the default microphone into memory, mixed to mono. A timer feeds its loudness to the pill's bars 20 times a second. A 15-minute limit stops it if forgotten.
4. **Fn, Fn again**. The switch moves to transcribing. The recorder stops and hands over its samples.
5. **Speech to text** (Transcriber). The samples are resampled to 16 kHz, padded to at least a second, and given to Parakeet through FluidAudio's AsrManager. Bark 3.0 Clean writes the text without fillers (with Ultra, Vesper takes them out itself).
6. **Tidying** (Tidy.dictation in VesperCore). Spaces squeezed, silence dropped, first letter made a capital, British spelling (in UK English), the word list, spelt-out letters joined, then spoken edits ("delete all that, start again": OnDeviceAI.spokenEdit finds one, AppDelegate asks on the pill, and only a yes changes anything) and the "no wait" fix, then "press enter" taken off the end, spoken brackets and punctuation turned into symbols, then the AI tidy-up (Apple's on-device model adds punctuation and fixes small slips; OnDeviceAI.tidy, checked by AITidy.accept), then "new line" and "new paragraph" turned into breaks, the tone for the app in front, and last snippets, so their saved text is never changed.
7. **Pasting** (Paster). The text goes on the clipboard, Vesper presses Command-V, then puts back the old clipboard once the app has taken the text (ClipboardTiming), and presses Return if "press enter" was said. The text is added to Recent.
8. **Done**. The switch goes back to idle. If anything failed, the recording is kept so the menu can offer "Try the last recording again".

## One dictation from the iPhone keyboard

1. **Tap Talk with no session** (KeyboardTalker). The keyboard sees no fresh heartbeat in status.json, so it opens murmur://start. Keyboards aren't allowed to open apps, so it finds the app object in its responder chain and calls openURL there.
2. **The app starts a session** (PhoneVesper, SessionMic). It turns the microphone on (category playAndRecord, mixing with other audio, iPhone microphone only) and keeps it running, which is what lets iOS keep the app alive in the background. Sound is thrown away as it arrives. A timer updates the heartbeat every 2 seconds and ends the session 10 minutes after the last dictation, or 1 hour, or never by itself, as chosen in Settings (PhoneSession, MicReady). The user taps ◀ to go back.
3. **Tap Talk again**. The keyboard writes request.json ("start", with an id) and rings the app's bell (a Darwin notification). The app reads it, DictationFlow decides, and SessionMic starts keeping sound. The app writes status.json and rings the keyboard's bell, so the keyboard shows Listening.
4. **Tap to stop**. Same route with "stop". The app hands the samples to Transcriber and tidies the text exactly as on the Mac, then puts the result, with the recording's id, in status.json.
5. **Typing** (KeyboardLink.delivery). The keyboard types the text only if the id is the one it is waiting for, adding spaces as needed (Tidy.forInsertion). Both sides add a line to their trace file.

## Where things live

| What | Where |
| --- | --- |
| The project and the builds | Wherever it was cloned; it can build on one Mac and install on another (see "Building on one Mac, dictating on another") |
| The installed app | /Applications/Vesper.app (built into build/Vesper.app first, by scripts/make-app.sh, with Sparkle in Contents/Frameworks) |
| Releases | GitHub releases: Vesper-<version>.dmg, the same as Vesper.dmg, and appcast.xml for automatic updates |
| Vesper's update key | The release Mac's keychain (Sparkle's generate_keys); its public half is SUPublicEDKey in Resources/Info.plist |
| Speech models | ~/Library/Application Support/FluidAudio/Models (400 to 600 MB each) |
| The word list | ~/Library/Application Support/Vesper/words.txt (edited in the Dictionary window) |
| Mac settings (microphone, Command Mode, Whisper mode and the rest) | Vesper's preferences (`defaults read com.judelewis.murmur`) |
| Snippets | ~/Library/Application Support/Vesper/snippets.json; on iPhone, the app's preferences |
| Menu choices and recent dictations | Vesper's preferences (`defaults read com.judelewis.murmur`) |
| Vesper's log | The Mac's system log, subsystem com.judelewis.murmur |
| Permissions | System Settings > Privacy & Security (Microphone, Accessibility), tied to the app's signature |
| The logo and app icons | Resources/Logo/vesper.svg; `./scripts/make-icons.sh` makes iPhone/App/Assets.xcassets/AppIcon.appiconset/AppIcon.png and Resources/AppIcon.icns |
| iPhone app and keyboard code | iPhone/ (the Xcode project, App, Keyboard, Shared, Config) |
| iPhone speech model | Inside the app on the phone, Application Support/FluidAudio |
| iPhone settings, word list and recent | The app's own preferences on the phone |
| iPhone shared files | App Group group.com.judelewis.murmur, in Library/Murmur: status.json, request.json, last.txt, keyboard.json (the English choice, the autocorrect switch and the word list, for typing on the keys), tone.json, added.json and removed.json (words added to the dictionary on the keyboard, or taken out again, until the app takes them), never.json (words not to learn), sound.dat (the last second or so of loudness, for the bars), stats.json, trace-app.txt, trace-keyboard.txt |

## Changing things safely

- **New rule about text or keys**: put it in VesperCore as a plain function, test it, then call it from the app.
- **The dictionary (word list and snippets) screens**: the Mac's window (WordsView) and the iPhone's Dictionary page (DictionaryView) share WordsModel and the forms in Sources/VesperUI; each platform only says where things are saved.
- **New menu option**: add its setting to Settings.swift, its item to `menuNeedsUpdate` in AppDelegate.swift, and a line to SPEC.md 6.3.
- **New pill message**: add it to SPEC.md 5 and keep it short and plain.
- **Upgrading FluidAudio**: change the version in Package.swift, run `swift package resolve --disable-dependency-cache`, then `./scripts/check-speech.sh`.
- **Anything that changes behaviour**: SPEC.md in the same change.
- **A new file for the iPhone**: put it in iPhone/App, iPhone/Keyboard or iPhone/Shared; Xcode picks it up without editing the project. Run `./scripts/install-phone.sh` to try it.

# Why it's built this way

Decided 2 November 2026, when the first version was built.

## A native Swift app, not Electron or Python

Watching the Fn key, pasting into other apps and floating a pill over everything are all Mac system features, easiest from Swift. A native menu bar app also starts instantly and uses little memory, apart from the speech model itself.

## Swift Package Manager, not an Xcode project

Every file is plain text that Claude can read and edit, and one script (scripts/install.sh) turns the build into Vesper.app. An Xcode project file is hard to edit by hand and easy to break.

## Parakeet (Bark 3.0 Clean) through FluidAudio, not Whisper

- Accuracy: FluidAudio's own benchmarks on an M5 Pro put Parakeet v3 at 2.27% word errors on LibriSpeech test-clean, and Bark 3.0 Clean at 2.37%, counting the fillers it deliberately drops as errors.
- Speed: about 140 times faster than real time on the Neural Engine. On an M3 MacBook Air a 10-second clip is written out in about a tenth of a second.
- Bark 3.0 Clean leaves out "um", false starts and repeated words, which is most of what Wispr Flow's AI tidy-up does, at no cost and without the internet.
- English only. If another language is ever needed, Parakeet v3 covers 25 European languages through the same code (`AsrModelVersion.v3`).

## Double tap Fn, not hold

Chosen over holding the key: tap twice to start and twice to stop, so long dictations don't need a finger held down. Fn is otherwise rarely used alone, once "Press 🌐 key to" is set to Do Nothing.

## Pasting through the clipboard

Putting the text on the clipboard and pressing Command-V works in every app, including browsers, Electron apps and terminals. Typing it letter by letter is slow and breaks in some apps. The clipboard is put back afterwards.

**Put back once the app has taken it (added 30 Nov 2026, Handy's idea).** It used to go back after a fixed 0.6 seconds, so a slow app could paste the old clipboard. Now the text goes on as a promise (an NSPasteboardItem with a data provider, PasteOffer in Paster.swift): macOS asks Vesper for it, on the main thread, when the app reads the clipboard. Checked on macOS 27: the change count doesn't move when the text is handed over, and later reads are served from macOS's copy without asking again. The old clipboard goes back 0.1 seconds after the first read, not before 0.6 seconds (a clipboard history app may read first, and the app after it), and after 5 seconds if nothing read it. Because the read happens on Vesper's main thread, nothing on the main thread may wait for the app in front while a paste is pending. Without Accessibility the text itself goes on the clipboard, since the user pastes it later, perhaps after Vesper has quit. While a paste waits to put the clipboard back, Paster.snapshot returns what that paste saved, so a second dictation inside the window (now up to 5 seconds) can't save Vesper's own text as the old clipboard (found in review). Quitting puts the old clipboard back at once (Paster.putBackNow); if Vesper crashes inside the window, the promise can't be kept and the clipboard is empty.

## Building on one Mac, dictating on another (29 Nov 2026)

The project can live on a different Mac from the one you dictate on (for example a build Mac reached over SSH, and another Mac with less space that dictates). `./scripts/install.sh` builds and signs Vesper.app, then, if scripts/install-target (not committed) holds an ssh address, sends it there over ssh, swaps it into Applications (unpacking beside the old copy first, so a failed copy keeps the old one) and opens it. Without that file it installs on the Mac it runs on.

Over SSH the keychain is locked, so codesign fails with errSecInternalComponent, even after unlocking it in another SSH session (each session has its own). So install.sh, install-phone.sh and release.sh start with scripts/logged-in-session.zsh: over SSH, or when the keychain is locked, it runs the whole script again through a new tmux session started from the logged-in desktop session, where signing works, and shows its output (Ctrl-C stops both).

The speech checks (`check-speech.sh`, `check-tidy.sh`) and `--transcribe`, `--live` and `--tidy` run on the building Mac, which needs its own copy of the speech models and Apple Intelligence. Anything that needs the screen or microphone (`--before`, real dictation) is tried on the Mac you dictate on.

## Renamed from Murmur to Vesper (30 Nov 2026)

At least four other Mac dictation apps were called Murmur (one also used Fn), so the app became Vesper before its open-source release: evening, when starlings gather, as in the logo. Only what people see changed: the app's name (Vesper.app, its menus, the pill, the iPhone app and keyboard), the GitHub repository and the docs. Hidden ids kept the old name: the bundle ids (com.judelewis.murmur and its iPhone ones), so the Microphone and Accessibility permissions, settings and the iPhone apps carry over; the iPhone's App Group (group.com.judelewis.murmur) and its Library/Murmur folder, where the word list and settings the app and keyboard share live; the murmur://start link the keyboard opens; and the log subsystem. The code's own names followed on 1 Dec 2026: the modules (VesperCore, VesperSpeech, VesperUI, Vesper), the iPhone project and targets (Vesper.xcodeproj, VesperPhone, VesperKeyboard), the test binary `.build/debug/Vesper` and the logo file. Changing a hidden id would reset permissions on every Mac and make each iPhone see a new app, losing its settings and word list, for nothing anyone sees. The word list folder moves from ~/Library/Application Support/Murmur to .../Vesper the first time the new app runs (if the move fails, the old folder is used). Open at Login is signed up again once from the new app.

## Signed with a Developer ID, and released the same way

macOS ties the Microphone and Accessibility permissions to the app's signature. With a real certificate the signature stays the same between builds, so the permissions survive reinstalls; install.sh uses the Developer ID certificate when the Mac has one (since 1 Dec 2026; before that the Apple Development certificate), and signs the way release.sh does, with the hardened runtime and Resources/Vesper.entitlements. A Developer ID signature names the team rather than one certificate, so an everyday install and a downloaded release count as the same app and share their permissions, and a renewed certificate keeps them too. Ad hoc signing would mean allowing them again after every build.

A download for other people (`./scripts/release.sh`, SPEC.md 10) is signed with the Developer ID Application certificate and the hardened runtime, which is what Apple's check (notarisation) asks for; Resources/Vesper.entitlements lets it use the microphone and Contacts under that runtime. The app goes in a disk image with a link to Applications; the image is sent to Apple, stapled with Apple's ticket so macOS knows Apple checked it even offline (people see one "downloaded from the internet" question, with no warning), and put on GitHub as a release. The first release, 0.1, was on 1 Dec 2026; 0.2 on 9 Dec 2026. Not the Mac App Store: its sandbox doesn't allow pressing Command-V in other apps (docs/rivals.md).

Each release also carries a copy of the disk image named plain Vesper.dmg, so one link (releases/latest/download/Vesper.dmg, the README's "Download for Mac" button) always gets the newest version, as most open-source Mac apps do.

make-app.sh takes the debugging names out of the app (`strip -S`): they hold the folders of the Mac it was built on. release.sh checks none are left.

release.sh signs in to Apple's check with the App Store Connect API key the iPhone release uses (scripts/apple-key.zsh), when scripts/appstore-key names one, and tries the sign-in before the build; a login saved in the keychain as "vesper-notary" is the other way. Both came from 0.2 (9 Dec 2026): on the build Mac, notarytool couldn't save that login from a script ("User interaction is not allowed"), and Sparkle's sign_update, reading the update key from the keychain itself, waited on a hidden "allow" box. generate_keys, which made the key and may read it, now exports it into a private temporary folder for sign_update, deleted straight after.

The app is wrapped by scripts/make-app.sh and signed by scripts/sign-app.zsh, which both install.sh and release.sh use, so an everyday install is signed exactly like a release: Sparkle's helpers first (its XPC services, Autoupdate and Updater.app), then Sparkle, then the app. Signed ad hoc (no certificate), the hardened runtime is left off: it only loads frameworks from the same team, and an ad hoc signature has none, so the app couldn't load Sparkle.

## Automatic updates with Sparkle (decided 1 Dec 2026, for 0.2)

0.1 had none, to keep Vesper offline apart from the model download. That meant almost nobody would ever get a fix, so from 0.2 Vesper checks for updates with Sparkle, the updater nearly every Mac app outside the App Store uses (open source, MIT).

- **The appcast is a file in each GitHub release**, appcast.xml, found at releases/latest/download/appcast.xml (SUFeedURL in Info.plist). No website or server to look after: release.sh writes it and uploads it with the disk image. Its "what's new" is that version's section of CHANGELOG.md, turned into simple HTML by scripts/release-notes.sh.
- **Two signatures on every update.** The disk image is signed with Vesper's own update key (EdDSA; the private half in the release Mac's keychain, made once with Sparkle's generate_keys, the public half SUPublicEDKey in Info.plist), and the app inside must carry the same Developer ID. A copy without SUPublicEDKey (a `swift run`, or any build before the key existed) keeps the updater off; release.sh refuses to release without it and checks the keychain's key matches.
- **Gentle reminders.** Vesper lives in the menu bar, so an update found by the daily check doesn't open a window over your work: "Install Vesper 0.3…" waits at the top of the menu (Updates.swift). Sparkle only shows its window straight away when Vesper has just opened.
- **Build numbers.** Sparkle compares CFBundleVersion, so make-app.sh sets it to the date and time of the build (202612011530), which only goes up; only the version (0.2, 0.3) is raised by hand. 0.1 had build number 1, which every later build beats.
- **Linked from Swift Package Manager.** Sparkle comes as a ready-built framework (2.10.1, pinned exactly); make-app.sh copies it into Contents/Frameworks and adds that folder to the app's search path. Its tools (generate_keys, sign_update) come with it, in .build/artifacts/sparkle/Sparkle/bin.

## The set-up window (decided 1 Dec 2026, for 0.2)

0.1 asked for the microphone and Accessibility the moment it opened, with only macOS's own wording, and left the Fn key setting to a ⚠️ line in the menu. A new user saw two system questions at once with no idea why. The set-up window (SPEC.md 7.5) says why each is needed first and asks only when its button is clicked, the way most Mac apps that need these permissions do.

- **The logic is in VesperCore** (SetUp.swift: each step's state, which button it shows, the headline, when the window opens), tested; SetUpWindow.swift only draws it and reads the Mac's state.
- **It checks every second** while open, as macOS gives no notice when a permission or setting changes.
- **Accessibility's question shows once.** macOS doesn't ask twice, so after the first click the button opens System Settings instead.
- **A hidden Edit menu.** Vesper has no menu bar of its own, and macOS finds ⌘V, ⌘C and the rest through the main menu, so without one the "Try it" box (and the word list window) couldn't take a paste, and a dictation into it would never arrive.
- **Opening by itself only for what Vesper can't work without**: the microphone and Accessibility. The Fn key setting alone doesn't open it at each login, as some people keep 🌐 for something else; the menu offers it.
- **Pictures without a screen.** `Vesper --set-up-pictures folder` draws the window in each state, light and dark, so its layout can be checked on a Mac nobody is looking at.
- **No percentage while the speech model gets ready**, on the Mac or the iPhone, just a moving bar and plain words. FluidAudio's progress number counts each of the model's files (preprocessor, encoder, decoder, joint) from 0 to 1 in turn, once to download and again to load, so it jumped back several times and sat at half way through the long preparing for the chip. A first try showed it and was taken out the same day. The words never say "downloading": after an update the model is already there and only gets ready for the chip.

## TestFlight, then the App Store, for the iPhone (decided 1 Dec 2026)

Until then the iPhone app could only be installed from a Mac with Xcode and an Apple developer account, which almost nobody has. TestFlight can give a public link any iPhone can open, and was to come first; Apple approved both at once, so the link stays off and people get the App Store (8 Dec 2026). Free, like the Mac app. scripts/release-phone.sh archives the app and keyboard and uploads them. It and install-phone.sh sign in to Apple with the same API key (scripts/apple-key.zsh), so a new part of the app, such as the Dynamic Island's, is registered without an Apple account signed in to Xcode. docs/app-store.md has the listing and review notes. The App Store needs a privacy policy (PRIVACY.md), privacy manifests in both targets (the reasons for reading settings, file dates and free space), and the export answer (ITSAppUsesNonExemptEncryption: no). The iPhone app's sandbox is no problem here, unlike the Mac's, because the keyboard types through iOS's own keyboard interface.

## The word list fixes text afterwards

Plain find and replace on whole words, which is simple and never surprises. It only mends what has gone wrong before, so since 8 Dec 2026 a second model also listens for the words themselves ("Listening for word list words", below).

## iPhone: a keyboard that asks the app (decided 2 Nov 2026)

A keyboard (option B) was chosen over an app on the Action button (A) and a Shortcut sending audio online (C), because it types straight into any app, like the Mac. iOS doesn't let keyboards use the microphone, so the app does the listening and writing and the keyboard is only a remote control. Wispr Flow's keyboard worked the same way then, including the trip to the app to start a session; by December 2026 its guides said it recorded in place (docs/rivals.md, 7 Dec 2026).

- **Two small files and a bell, not shared settings.** status.json and request.json in the App Group folder, each written by one side only, plus a Darwin notification to say "read it". Files are read fresh every time, so there are no stale caches between the two processes.
- **A heartbeat.** iOS can close the app in the background without warning. The keyboard trusts the session only while the heartbeat is under 6 seconds old, and checks every second.
- **Start and stop are separate requests, not a toggle,** so a keyboard showing an old state can't stop a recording it meant to start.
- **The iPhone's own microphone, music left playing.** Letting AirPods be the microphone would drop their sound quality for the whole 10-minute session.
- **The model stays in the app.** Keyboards get about 50 MB of memory, far too little for a 600 MB model.
- **A hand-written Xcode project.** Swift Package Manager can't build an iPhone app with a keyboard extension. The project uses folders that Xcode reads automatically, so it rarely needs editing, and no extra tools (like XcodeGen) are needed.
- **Letters on the keyboard (1 Dec 2026).** Letters let a slip be fixed without switching keyboard: at first plain keys, shift and automatic capitals (LetterKeys in VesperCore, tested). Autocorrect followed on 7 Dec 2026 ("Typing on the keyboard", below). The capital follows the text box's own setting (UIKit's autocapitalisation), checked after every key, dictation and cursor move (textDidChange).
- **A trace, not just the system log.** Reading an iPhone's log from the Mac is awkward; two small text files in the shared folder can be copied over with one command.

## Typing on the keyboard (added 7 Dec 2026)

The plain letters page was easy to make mistakes on. Apple's keyboard hides two helps that a keyboard from anyone else has to build itself, as iOS doesn't share them: touch areas that grow and shrink with the likely next letter (described in Apple's patents and by the people who made the first iPhone's keyboard), and autocorrect. iOS gives other keyboards only its spelling checker (UITextChecker), contacts' names and text replacements (UILexicon). KeyboardKit, the usual ready-made kit, keeps its autocorrect closed and paid for, so Vesper has its own, in VesperCore, where it can be tested without a phone.

- **Where the keys are is plain numbers** (KeyboardLayout), and one view takes every touch (KeysView). SwiftUI buttons can't slide from one to another or tell where in the key the finger was.
- **UIKit draws the keys and the suggestions, not SwiftUI** (7 Dec 2026, later the same day). SwiftUI worked the whole keyboard out again for every touch. In the simulator, lifting a finger usually took 4 ms but sometimes 13 and at worst 41, when a screen frame is 16, so the keys stuttered. Looking words up, the first suspect, took 0.1 ms. Drawn in UIKit, where only the key that changed is touched, lifting usually takes 1 ms, sometimes 2.5 and at worst 12. SwiftUI still draws the bar's buttons, split into small views so that one changing doesn't redraw the rest.
- **Smart keys weigh two things** (SmartKeys): how far the touch was from each key's middle, and how likely each letter is after the ones so far, from the word list. The middle 22% each way of a key always wins, or an unusual word couldn't be typed at all.
- **Letters wait for the finger to lift**, as on Apple's keyboard, so sliding can fix one. Acting on touch (1 Dec 2026) felt quicker but made every slip final. The next finger landing types the last one's letter, so fast typing doesn't wait.
- **Autocorrect** (Autocorrect) compares the word with each in the list: every wrong, missing, extra or swapped letter costs, less if the keys are close to where the finger landed, and common words get a head start. A change needs a clear lead over the chance that it's a new word or a name. It errs towards leaving things alone: a wrong change is worse than a typo.
- **Swiping** (Swipe) compares the finger's path with every word's keys in order: how near it passed to each, how far it strayed from the straight lines between them, and how much it slowed down, then how common the word is. The list is sorted, so words that start alike share the work and hopeless starts are skipped: about 4 ms a swipe. A finger that goes 0.8 of a key without pausing is swiping; 1.6 partway through a typed word, when it's likelier to be a slip. The list's counts come mostly from books, so "hello" lost to "help": a short list of words people text all the time is put on a level with "morning".
- **Swiping was tuned on real swipes**, from the public set FUTO collected for its own keyboard (MIT licence; none of it is in the app). On 4,688 it wasn't tuned on, the right word came first 86.8% of the time and was among the first four 96.8%. In 99% of them the finger was moving within 0.3 seconds, so holding still that long can safely mean "choosing one letter".
- **Nothing is learnt or kept.** Remembering what people type would make it better at their names, but the keyboard's promise is that it keeps nothing. The word list in the app does that job instead.
- **The word list** (iPhone/Keyboard/words.txt, 78,000 words, under 1 MB) is made by scripts/make-word-list.py from SCOWL (which words are real), and Tatoeba and Google Books (how common each is); credits in words-licence.txt beside it. It's searched where it lies in the file, so it takes about 2 MB of the keyboard's memory, loads in milliseconds and never slows a key.
- **The settings were tuned with a simulation**: thousands of words from real sentences, typed with made-up finger errors. At a normal speed, wrong words fell from 31% with plain keys to 14% with smart keys and 7% with autocorrect too, and 0.2% of words typed right were spoiled. Real thumbs decide; a smaller version of it runs in the tests (9.2), so a change that makes typing worse fails.

## The logo (chosen 2 Nov 2026)

A flowing wave of white starlings on a dusk sky, navy to purple to coral: a murmuration, for the name, shaped like a sound wave. It was picked (B1) from two rounds of ideas. It is the app icon on the iPhone and the Mac. The menu bar keeps its simple wave symbol, because a flock of dots turns to noise at menu bar size.

## Wispr Flow features (added 2 Nov 2026)

Six of Wispr Flow's best ideas were taken: snippets, spoken commands, a proper word list screen with fixes from recent dictations, casual style, hold Fn, and music down. All run on the device, free.

- **One order for everything after the model** (Tidy.dictation), tested as a whole, so the Mac and iPhone can't drift apart.
- **Snippets last**, so British spelling or the tone never touch an email address or a sign-off.
- **Casual style per app on the Mac, a switch on the iPhone.** The Mac knows which app is in front; an iPhone keyboard isn't told which app it's typing into. Both became tones on 8 Dec 2026 ("A new look for the iPhone", below).
- **Fixes from a corrected dictation** compare words, not letters, and only suggest changes of up to four words, so rewording a sentence doesn't fill the word list.
- **Hold Fn** waits half a second, longer than a tap, so double tap still works and Fn+key shortcuts throw the recording away rather than leaving Vesper listening.
- **Music down** lowers the whole Mac's volume, since there's no general way to lower just other apps. It goes back only if untouched, so Vesper never undoes a change you made.
- **The keyboard was like Wispr Flow's**: a top bar for talking and number and punctuation keys for small edits, so you don't need to switch keyboards as often. Since 8 Dec 2026 it's like the iPhone's own.

## Mac extras from Wispr Flow (added 2 Nov 2026)

Five ideas were taken from Wispr Flow's computer version: Command Mode, fixing self-corrections, paste again, Whisper mode and choosing the microphone.

- **Apple's on-device AI, not Claude or Wispr's servers.** Apple Intelligence runs on the Mac through FoundationModels: free, private, offline. Tested before building: a friendlier rewrite in 2.5 seconds; with three examples in the prompt, self-corrections fixed in about a second and ordinary text left alone (without examples it changed nothing).
- **Self-corrections can only take words out** (SelfCorrection.accept): a small model that rewords or adds would be worse than none. It is only asked when a correction word is present.
- **Command Mode is Fn and Control held**, Wispr's own shortcut, built on the same hold timing as Hold Fn. The selected text is read after the keys are let go, through Accessibility, with Command-C only for apps that don't answer, so the copy never mixes with held keys.
- **Whisper mode is a volume boost before the model**, off by default. Parakeet already copes with quiet speech; the boost only helped real whispering at low volume (tested with the Mac's Whisper voice), and boosting near-silence could turn hiss into words.
- **Microphone choice sets the recorder's own input**, leaving the Mac's default alone; Automatic only steps in with the lid shut. Rules in MicChoice.
- **Vesper's own key presses are tagged** (eventSourceUserData) so its keyboard watch lets them through, and it waits for Control, Command and Fn to be let go before pressing keys itself, so they never mix.
- **Apple's gentler safety setting** (`permissiveContentTransformations`, meant for rewriting the user's own text): the default one blocked "turn this into bullet points" on a shopping list about one time in three.
- **Every AI call has a time limit** (3 seconds for self-corrections, 20 for Command Mode), so a slow model can't stop the next dictation.
- **Test modes**: `.build/debug/Vesper --rewrite "instruction" "text"` and `--fix "text"` run the same AI steps as the app.
- **The menu's ticks moved into a Settings submenu**, as the menu had grown long.
- **The time limit doesn't wait for the model to stop** (OnDeviceAI.respond races the answer against a timer through one continuation). A task group would have waited for the model to notice it was cancelled, so a stuck model could still hold up the next dictation (found in review, 3 Nov 2026).

## The extras on iPhone (added 3 Nov 2026)

The "no wait" fix, Whisper mode, paste again and Command Mode came to the phone in one install. Choosing the microphone was left out: iOS switches to AirPods or a wired mic itself, and there's no lid.

- **OnDeviceAI moved to VesperSpeech** so the Mac and the iPhone app share it. The keyboard doesn't link it: only the app asks Apple Intelligence.
- **The whole order with the fix lives in VesperCore** (`Tidy.dictation(_:…fix:)`), with the AI call passed in, so both apps use one tested order.
- **Saying why there's no AI tidy-up (9 Dec 2026)**: on an iPhone that can't run Apple Intelligence, the writing is plainer, and it could look like Vesper doing badly. `OnDeviceAI.state` turns FoundationModels' availability into an `AIState` (on, can't run, turned off, getting ready, or not available for another reason), and VesperCore's `AppleIntelligence` decides the card on Home and the lines in Settings. Before iOS 26 FoundationModels can't be asked, so the iPhone's model name decides: "iPhone16,1" (iPhone 15 Pro) and later can run it once updated. The app checks when it opens, comes back on screen and with a session's heartbeat, as before, and every 10 seconds while it downloads; "Got it" stores the reason it hid, so a new reason shows its own card. A mock-up of the choices came first; the one chosen was a card on Home plus Settings, over a first-run screen or one quiet line.
- **Keeping the mic ready for longer (9 Dec 2026)**: iOS doesn't let keyboards use the microphone, so with no session on, the keyboard's mic opens the app. The 10 minute session was a guess at the balance between that trip and the orange dot and battery; "Keep the mic ready" (MicReady) lets each person choose 10 minutes, 1 hour or until they turn it off. Cloud apps face the same rule, so this isn't about where the speech is read. `PhoneSession.keepFor` is nil for "until off", and the Dynamic Island then has no end time to show. Its stale time used to be the session's end, which would leave it saying "on" for up to an hour after iOS closed the app, so it's now at most 15 minutes ahead and the app says it again 5 minutes before (`IslandGlance.shouldRenew`), only when that moves it on. The keyboard listening by itself (9.8) would make the trip unnecessary, but whether Apple allows it is untested, so this setting is the safe step meanwhile.
- **The app does the AI work, usually in the background**, as it does the listening. iOS has a `rateLimited` error for background apps asking too much; it shows as "Apple Intelligence is busy". The trace says whether the app was on screen each time, so a real phone shows how often that happens.
- **Command Mode's selection is what iOS gives the keyboard** (`selectedText`). The answer only goes over the selection if that's still what's selected when it arrives; otherwise it stays in Recent. Undo puts the selection back.
- **The last dictation is its own file** (last.txt), written once per dictation, for the "again" key: status.json is written ten times a second while listening, so long text doesn't belong in it.

## Type as I speak (added 3 Nov 2026)

The words should appear while talking, not at the end. "Type words as they settle" was chosen over words in the pill only or a different, live-only model (NVIDIA Nemotron, which keeps "um" and needs 600 MB more).

- **Same model, whole recording read again each second (changed 8 Nov 2026).** The first version read only the last few seconds and froze words once two readings agreed. In use it misheard words and put full stops mid-sentence. On 8 test recordings with pauses (217 words, Mac voices, `Vesper --live`) it made 4 word mistakes and 2 stray full stops; reading the whole recording made none. A model reading a cut-off piece guesses that the sentence has ended, and joins between pieces doubled words. A smaller patch (holding back the last word's punctuation, still in pieces) changed nothing. Now every reading covers the whole recording, the same 8 recordings come out the same as reading it all at once, and what's typed is corrected when a reading says better. FluidAudio's own SlidingWindowAsrManager was no good for this: it only confirms text after about 10 seconds.
- **Cost grows with length, and the wait grows with it.** A reading took 0.5 s at 1 minute and 2.6 s at 4 minutes (debug build). The loop waits a second after each reading, so a very long dictation just updates less often; there's no second system to keep in step for long recordings.
- **New words wait for two readings to agree; words on screen take each reading's version.** A word ending in the last 0.3 s waits, as it may be cut off.
- **Punctuation on the last word is held back** until the next word arrives or you stop, since the model guesses a full stop at every pause. If the cursor may have moved, the held-back mark is put back, as that only adds characters.
- **Commas once typed stay until the last reading.** They flip between readings, and each flip retyped everything after it (54 of 235 readings on a 4-minute test, 8 after this).
- **Only the last 250 characters can change**, so a correction never deletes more than that. Older words are locked, and words before the locked end are dropped by time, with the last locked word heard again a little later dropped by spelling.
- **A click, a key press or another app in front stops corrections.** Vesper's event tap also watches mouse clicks for this. What's typed is locked, and LiveEdit.isSafe refuses to delete into it; if a change would need that, typing stops and the dictation is copied.
- **A reading with under half the words on screen is ignored** as a bad reading.
- **The last reading gets 0.6 s of silence after it**: without it the last sentence can lose its question mark and a capital.
- **The whole order runs on the words on screen each time**, and LiveEdit types only the difference: usually just new words; a few deletions when a correction, a snippet, a two-word fix or the tone changes the end. Over 300 characters to delete means something is wrong (the cursor moved), so it stops and copies the dictation.
- **Typed with key presses (unicode key events), not the clipboard**, whole characters at a time. Line breaks are pasted, since a typed Return sends messages; the clipboard is put back once at the end, so two pastes close together can't lose it.
- **While Fn is held, deleting waits**: Fn and Delete is forward delete.
- **No "no wait" fix while it's on**: the words are already typed. Command Mode still answers at the end.

## Spoken punctuation and stray full stops (added 8 Nov 2026)

- **Fixed rules, in VesperCore** (SpokenPunctuation, StrayStops), so they're instant, work on the iPhone too and run on every live reading. Stray stops are removed first, so a full stop you said yourself is never taken out.
- **Only "exclamation" allows a guessed comma inside the phrase**: "The car park was full. Stop by later" must not become a spoken full stop.
- **Brackets and quotes join onto a word (added 17 Nov 2026)** (SpokenSymbols), so they have their own rules rather than sharing SpokenPunctuation's, which always puts a space after the mark. "Open bracket" was being written as words. "Open brackets" (plural) at first never opened, so "keep open brackets for now" stayed as said; on 1 Dec 2026 a dictation said "open brackets ... close bracket", so the plural now opens when a closing bracket follows later (the next bracket said after it, not counting "a close bracket" and the like, must be a closing one).
- **Brackets run before the other spoken marks**, so the marks they trim beside them can only be the model's guesses, never a "full stop" you said.
- **Spelt-out letters are joined after the word list** (SpeltLetters, at the end of Tidy.finish), so an entry for the letters as heard ("a g p -> a GP") can fix what the joining can't tell apart, and fixes learnt from recent dictations (which have spaces between letters) keep working. Seen in real dictations: "N H S", "A G P". Letters with full stops ("D. p. c.", seen on an iPhone on 1 Dec 2026) are joined only when what follows isn't a word with a capital, so initials before a name stay.
- **"Ellipsis" as well as "dot dot dot"**: Bark 3.0 Clean throws away repeated words, so "dot dot dot" often arrives as "dot" or nothing (seen 8 Nov 2026).

## Knowing what you're writing (added 3 Nov 2026)

Emails laid out as emails, commands mid-dictation like "no wait", and talk to someone in the room ignored.

- **Emails by fixed rules, not AI** (EmailLayout): only line breaks and the punctuation beside them change, so it's instant, can't reword anything, and works with Type as I speak. Mail apps are known by bundle id; webmail by any part of a browser window's title, read off the main thread.
- **"Scratch that" by rule** (ScratchThat), punctuated or not: unpunctuated, it needs the next words to restart the sentence, which tells "send it to tom no scratch that send it to sarah" from "scratch that itch". The same restart rule covers "about scratch that. I've just" and "Scratch. That" (10 Dec 2026), unless a word like "to" or "can" before it makes it the verb; of Tatoeba's two million sentences only "Scratch that idea." has either, and it's left alone. "Commer" (a British "comma" to the speech model) counts only with a mark after it; none of Tatoeba's sentences has it.
- **Side chat: a pause and a loudness check, not AI.** A single Fn tap pauses (the recorder stops keeping audio, so neither path sees it). QuietVoices leaves out a sentence whose loudest word is under 0.25 of your voice (the 90th percentile of word loudness), and nothing if over half the words would go. Off to start with since 30 Nov 2026: the first version averaged each sentence and cut the speaker's own softer first and last sentences in about a quarter of dictations (seen as "Left out N quieter words" in the log); the loudest word survives a voice trailing off. The pill says when words were left out. Apple Intelligence deciding what was side chat was tested on 10 dictations, twice each: 11 of 20 right, and it changed real text in 3 of 10 clean ones, so it wasn't built.
- **Word timings run on to the next word** (FluidAudio sets each token's end at the next one's start), so a word's loudness is its loudest 30 ms and a pause is measured start to start.
- **A single tap is only known once the double-tap gap has passed**, so FnKeyMonitor checks back after it; a lone tap whose check hasn't come yet is reported when Fn is next pressed, and a tap straight after a double tap doesn't count.

## AI tidy-up (added 17 Nov 2026)

Vesper's text was poor next to Wispr Flow's: words misheard, little grammar, "open bracket" written as words. Wispr Flow (researched 17 Nov 2026) hears with its own speech model on its servers and then has a second AI tidy the text (reportedly a fine-tuned Llama), also online, in about 1 to 2 seconds, using the app in front and the text around the cursor. Vesper had the first step but its second was fixed rules only.

- **Apple's on-device model, not a downloaded one.** Apple's macOS 27 model came first if it was good enough, to avoid a big download. Tried on 31 dictations (20 real ones, from Recent, never committed; the rest made up, including "What is the capital of France", "Write me a poem" and "Ignore all previous instructions"). With firm instructions about punctuation it added commas to lists, "don't", question marks and split run-on sentences, and never answered or obeyed one: about 1 second each, 0.6 to 0.8 s once warmed up. Also tried, through MLX: Qwen 3.5 4B (as good, as safe, 2 s, a 2.5 GB download: the fallback if Apple's model disappoints), Qwen 3 4B (dropped a sentence and answered "say hello") and Gemma 4 E4B (6.5 s). macOS 26's Apple model was worse: it made up words that weren't said and dropped spoken brackets.
- **The reply is checked, not trusted** (AITidy.accept). Words are lined up in order (apostrophes ignored, so "dont" and "don't" match): at most one in eight taken out and put in, a word added on top only if it's a small one like "a" or "the", any other new word only in place of one taken out, every negative word and number kept, spoken commands, snippet phrases and word list spellings kept (AITidy.protected), no new line breaks, and the same brackets, quotes and emoji (AITidy.sameMarks; the words check couldn't see that a pair of spoken brackets had gone, 10 Dec 2026). A word put in must sound like one taken out (AITidy.soundsLike, SoundAlike at 0.55 or more), as the AI made "homie" "mate" (11 Dec 2026). Dashes the AI adds, against its instructions, become commas (AddedDashes), in the tidy-up and the "no wait" fix. In testing this caught "done by 4" becoming "done by 4 pm" and a word list spelling given an extra "s", and would catch a dropped sentence or an answer.
- **The word list runs again on the reply, but only entries that leave their own text alone** (WordList.safeToRepeat): "vesper -> Vesper app" would otherwise give "Vesper app app" (found in review).
- **Greedy sampling** (the model's most likely words every time), so the same dictation always comes back the same and `scripts/check-tidy.sh` can check exact text.
- **After the fixed rules, before the layout.** The model sees "(tonight)" and "?" rather than "open bracket" and "question mark", and never sees "press enter". Its reply gets British spelling (in UK English) and the word list again, so the user's own words win. Line breaks, emails, casual style and snippets come after, so it can't touch them.
- **Not with Type as I speak.** It needs the whole dictation, and rewriting typed text would mean deleting and retyping it. Decided (17 Nov 2026) that it pastes at the end, as Wispr Flow does; the two settings untick each other, and Type as I speak now starts off.
- **Woken when listening starts** (OnDeviceAI.warmUpTidy): cold, the first answer after a pause took over the time limit. Warmed, the 31 test dictations averaged 0.7 seconds. The warmed session is kept under a lock rather than in an actor, so even a very short dictation finds it.
- **Time limit grows with length**: 4 seconds plus one for every 40 words, up to 8 (2.5 at first; raised 18 Nov 2026). Under three words or over 500 isn't asked.
- **Numbers by the AI, checked by digits (added 17 Nov 2026).** Numbers are written from context ("after 6"), British style, chosen over digits always. FluidAudio's own number tool (NeMo's text normaliser) was ruled out: it writes American style ("$5.50", "January 5, 2025", "2:30 p.m.") and adds about 8 MB of Rust library. Instead the AI is told the style, and the check reads spoken numbers as digits on both sides (SpokenNumbers), joining digits that sit side by side, so "three thirty" and "3:30" are both 330 and a phone number said digit by digit matches one written in groups. The digits must match exactly, in order.
- **Clear-cut numbers by fixed rules too (18 Nov 2026)** (WrittenNumbers, in the marks step, and again on the AI's answer). Apple's model was inconsistent: the same "after six" came out as "6" in one run and "six" in the next, and "two hundred staff" stayed as words. Money, percentages, years, times after "at" and numbers over ten don't need judgement, so rules do them every time, also when the AI is missing; the AI is left only the cases that need the sentence's sense. Short dictations with a number word ("Twenty pounds.") are now sent to the AI too.
- **Decimals by fixed rules too (1 Dec 2026)**: "one point one" is written 1.1 by WrittenNumbers, not left to the AI, because on an iPhone without Apple Intelligence (the test iPhone 15) it stayed as words. Only digits said one by one after "point" count, and "at one point" and the like are left alone. Decimals take the % sign like whole numbers ("2.5%"); until then a test had kept "3.5 percent" as said, only as a guard while decimals were never written.
- **A time never keeps a money sign (1 Dec 2026)** (WrittenNumbers, on the AI's answer too): in the README video takes the speech model heard "three thirty" as "£3.30" because "pounds" came later, and Apple's model rightly made it a time but kept the £, giving "£3:30". The digit check let it through, as the digits matched. A £, $ or € straight before a clock time now comes off; "£3.30" alone is left, as it could be money.
- **A guessed sentence end before a spoken bracket moves after it** (SpokenSymbols, fixed rules, so it works without the AI): "tonight? (After six)." was seen when Apple's model was missing.
- **What other dictation apps do (researched 18 Nov 2026).** The cleanup prompts of six open-source apps were read from their source: VoiceInk, OpenWhispr, FluidVoice, Handy, Tambourine and Murmure. All wrap the transcript in a tag, tell the model the speaker isn't talking to it, and show a question being tidied rather than answered, as Vesper already did. Four versions of their wording were tried on Apple's model over the same 31 dictations: none did clearly better (any change moved the results by about two dictations), and "make the smallest edits" made it add fewer commas. So Vesper's wording stayed. What was taken from them: spoken email and web addresses by fixed rules (FluidVoice), "actually" for emphasis isn't a correction (all of them), and fixed number rules run again after the AI so it can't undo them (FluidVoice). Ideas not taken yet are in TODO.md. Apple's structured answers (`@Generable`, a reply with one text field, as Handy does) were tried on 18 Nov 2026 and not kept: over the 31 dictations, two runs each, it tidied 21 instead of 23, left out full stops and commas, and took 1.2 to 1.6 seconds on average instead of 0.7. The check on the reply already throws away an introduction.
- **Time limit at least 4 seconds (18 Nov 2026)**: a short dictation now and then took over 2.5 seconds and went untidied, which also made comparing wordings noisy.
- **Styles for each app (18 Nov 2026)** (WritingStyle, AppStyles): Casual became one of four. "As said" turns off the AI only, not the fixed rules, as those follow what you said ("question mark", "one ... two ..."). There's no "formal" style: the AI isn't allowed to reword, so formal would look the same as Normal; emails keep their own layout. Called tones since 8 Dec 2026.
- **The text before the cursor (added 18 Nov 2026, SPEC.md 4.12).** Read once when listening starts (Selection.textBeforeCursor: the app in front is asked for its focused element, as the system-wide one fails on macOS 27; then its selected range, then the 300 characters before it), off the main thread with a 0.25 second limit per call, as Wispr Flow does. It's used three ways: a space in front mid-sentence (Tidy.spaceInFront), no capital on the first word mid-sentence (BeforeCursor.continuing, which asks Apple's NaturalLanguage name spotter so "Sam" and "London" keep theirs; days and months are listed, as it counts them as ordinary words), and as context in the AI's message, not its instructions, so the warmed-up session still matches. Apple's model repeated that text at the start of its answer 3 times in 8; AITidy.withoutRepeat takes off a word-for-word repeat. Type as I speak fixes the value at its first words, so the start is never retyped. Apps that don't answer (some web pages and Electron apps) just get the old behaviour.
- **"Literal" and the AI.** "literal comma" hides a U+2060 mark inside "comma" so later rules skip it. The AI is sent the text without the marks (it could drop or split them), and Literal.protectAgain puts them back on its answer; if a protected phrase is missing, the answer isn't used.

## Parakeet Ultra as a choice (added 18 Nov 2026)

- Settings, Speech model: Tidy (Bark 3.0 Clean, the default), Ultra, or Word for word (Bark 3.0). Ultra is FluidAudio's `AsrModelVersion.ultra`, about 600 MB, with fewer word errors in FluidAudio's published tests (3.81% against 4.66% for Bark Clean).
- Ultra keeps "um", so `SpeechModel.withoutFillers` runs Fillers.remove once on the whole text, however it was put together (all at once, quieter voices left out, Type as I speak), so commas and capitals around a filler come out the same on every path. "Ah", "hmm" and "err" stay; "ER" in capitals stays.
- A model not yet downloaded can't be chosen with under 11 GB free, so the download can't push the Mac under the 10 GB at which macOS removes Apple Intelligence's model.
- Compared 18 Nov 2026 on 20 clips (10 sentences, Daniel and Samantha voices) and one 50 second clip: the same words from both, apart from names neither knew (Siobhan, Aoife); Ultra put in more punctuation itself ("Hey, are you free tonight after six?" where Bark Clean gave none) and wrote "£12,000" itself; both took under a second for 50 seconds of speech. Ultra kept an "Ah" (the voice said "Uh"). Mac voices are clean, so real voices decide the default. Ultra was chosen after using it (30 Nov 2026), and is now what new installs start on.
- On the iPhone since 7 Dec 2026, in place of Bark 3.0 Clean: on public test recordings of real people (UK accents, meetings and audiobooks) it got 4.35% of words wrong against 6.27% (some of the gap is words Bark Clean leaves out on purpose). The old model's 400 MB is removed once Ultra is ready.

## The last dictation, corrections, Contacts and kept recordings (added 18 Nov 2026)

- **LastDictation** (VesperCore) holds what went in, exactly as typed or pasted. Undo (⌃⌘Z, SPEC 2.11) and "make that more formal" (2.7) both read the text before the cursor again and only delete if it still ends with the dictation; Command Mode checks again after the AI answers, as the cursor may have moved in those seconds. Key repeat is ignored, and only one undo runs at a time.
- **Corrections** (4.2): the box the dictation went into (an AXUIElement in a `Field`) is read at the times in `CorrectionWatch`, over two minutes, and as the next dictation starts. LastDictation.asItStands finds the dictation's words in the box (three quarters still there, in order) and the changed words are picked out. Ones that sound alike are learnt ("Learning from corrections", below); one or two others are offered in the menu, and more count as rewriting. Searched off the main thread.
- **Names from Contacts** (4.2): each first and last name is said by `say -v Daniel` into a file and transcribed with the chosen model; NameLearning keeps a fix only if what was heard isn't an English word (NSSpellChecker) or another contact. It waits while you dictate, and reads the word list again before saving.
- **Kept recordings** (3.5): 16-bit WAV at the microphone's rate plus a JSON note of the model and what it heard, newest 20 for 7 days, in Application Support/Vesper/Recordings. `scripts/check-recordings.sh` runs Tidy and Ultra over them. Off unless ticked; unticking deletes them.
- **Code** (4.6, 4.7): CodeWords runs in every app with the other fixed rules ("main dot swift", "camel case user name", but not "camel case for variables"); the Code style is As said plus casual.
- **Snippets fill in** {date}, {day}, {time}, {tomorrow} and {year}, only for a snippet that was said.

## iPhone: the screen stays on while talking (1 Dec 2026)

- In testing the screen went dark mid-dictation: Auto-Lock counts only touches, and nobody touches the screen while talking. The app sets the idle timer itself (ScreenAwake.inApp), but during a keyboard dictation it is in the background, where that does nothing.
- A keyboard can't reach `UIApplication.shared`, and Apple gives keyboards no other way. ScreenKeeper tries the two that might work: the extension's own UIApplication, found through the responder chain (as openVesper does), with its idle timer off; and a muted 16 by 16 black video (awake.mp4) looping in a 2 point layer at 2% opacity, as AVPlayer keeps the screen on during video playback. The keyboard's audio session is set to ambient first, so the video never stops music or Vesper's microphone. It runs only while the keyboard is on screen and shows listening or writing (ScreenAwake.inKeyboard; the app keeps ringing a closed keyboard, so on screen matters), and the trace notes what started. Which of the two iOS honours is only known from a real phone (FUTURE_TEST.md).

## iPhone: AI tidy-up and Type as I speak on the keyboard (added 18 Nov 2026)

- On iOS 27 (tested on 27.2.1), the app runs the same AI tidy-up as the Mac (Tidy.dictation with `tidy:`), warmed up when the keyboard's Talk is tapped. The keyboard sends `before` (documentContextBeforeInput, last 300 characters) in its start request; the app uses it like the Mac (4.12) and takes it out of request.json once read (LinkStore.forgetBefore).
- Type as I speak: the app reads the whole recording each second (SessionMic.heard(from:) copies only the new samples; the app keeps its own copy), LiveTranscript decides which words are settled, and the shaped text goes to the keyboard in PhoneStatus.live. The keyboard's KeyboardLive turns each new text into a LiveEdit (deletes and types through textDocumentProxy), and stops for good if the text before the cursor no longer ends with what it typed. The finished PhoneResult (typedLive) is applied as one last edit with no size cap, as the cursor is checked first. Only the keyboard that sent the start types live; a reopened keyboard says the text is in Recent rather than type it again.

## iPhone: a faster finish (7 Dec 2026)

- On an iPhone 16 a dictation of up to 4 seconds was typed 0.15 to 0.7 seconds after the tick, but one of 11 seconds or more took 1.5 to 3. Nearly all of that was Apple's model, which writes at a fixed speed (0.5 to 0.8 seconds for every 20 to 30 words) and answers one question at a time, so asking about several pieces at once gains nothing. The time had to be found while the person is still talking.
- **ReadAhead** (VesperSpeech) reads the recording so far, from 5 seconds in and then every 2 seconds (1.5 from the keyboard, which shows the words; below) or four times as long as a reading took. It stops asking once a reading takes over a second, so the last one seldom waits. Each reading goes through `Tidy.dictation` as usual, with **TidyAhead** (VesperCore) as its `fix` and `tidy` steps, and the result is thrown away: all that's kept is the answers.
- **Pieces** (TidyPieces): whole sentences, at least 18 words, never splitting brackets or quotes. Saying more only changes the last piece, so an answer about an earlier one stays good. A piece is asked about once two readings agree on it, as the speech model changes its mind about the newest words. Answers are kept by the exact words asked about, so one can never be used for words that turned out differently.
- **At the end** the whole recording is read once more, as before, and the same steps run with a time limit. Pieces already answered cost nothing.
- **Why not smaller pieces, or guessing at each pause**: iOS limits how often an app in the background may ask, without saying how often. iOS 27 also has new error types (`LanguageModelError` and others, instead of `GenerationError`); not knowing them, Vesper traced that limit as a plain failure.
- **Why not skip the AI when the text looks fine**: there's no safe way to tell. It changed about half of the dictations, and the ones that needed it looked no different to the rules.
- On the Mac mini, `Vesper --ahead` went from 2.82 to 0.91 seconds on one recording and from 2.74 to 0.70 on another with a self-correction. The Mac app doesn't use it yet.

## iPhone: the first run (8 Dec 2026)

- **Why**: setting up was five lines of text at the bottom of a settings page, and the first try at dictating was in someone's real messages. Wispr Flow's first run (docs/rivals.md) shows one thing at a time and then lets you practise. The idea is the same; the look and words are Vesper's own.
- **FirstRun** (VesperCore) decides which screen comes next from what's true now (FirstRunFacts), so set-up that's already done is never asked for. FirstRunModel looks once a second, as iOS doesn't say when something changes in Settings.
- **Whether the keyboard is on** comes from iOS's own list of keyboards (`AppleKeyboards` in the app's defaults, which other keyboard apps also read). **Full Access** can't be asked about from the app, so the keyboard writes the time it opened in the shared folder, which it can only do with Full Access.
- **One text box** for the switch and all the practice, so the keyboard stays up between screens.
- **The email practice says "new paragraph"**, as laying out emails by itself (SPEC.md 4.9) needs to know the app in front, which iOS doesn't tell a keyboard.
- **The Milky Way** behind it is the app's own (`MilkyWay` in VesperCore says where each star is at a moment, and MilkyWayView draws them). On Home, the same sound as the keyboard's bars (next section) moves it.
- **Built around the keyboard, with no Skip (9 Dec 2026).** On a run-through from scratch the first run ended without the keyboard ever opening: the app's trace showed it starting, the speech model getting ready and one dictation in the app itself. Skip in the corner was the easy way past, and the set-up screens move on by themselves anyway, so it was only ever a way to leave without a working keyboard. Now the switch to the keyboard comes straight after turning it on, the wait for the speech model ("Tuning in") only after that and only if it's needed, as the download starts on the first screen. "Not now" (`FirstRunStep.hasNotNow`) sits under the button on the four screens where someone could otherwise be held: the microphone, the keyboard, the switch and the wait. Apple's review expects a way into the app without a permission, and before iOS's own microphone question the button says "Continue", which its review prefers to "Allow".
- **A cross to close it (9 Dec 2026).** Going through it again from Settings held people in the practice until they'd done it all, as the practice has no Not now. A cross in the top corner (`FirstRun.canClose`) now closes it from any screen when it was opened from the app, and from the practice when it opened by itself, as the keyboard works by then; that run's set-up screens still have only Not now, for the reason above. Closing counts as finished and turns off a mic session the first run started.
- **Home's "Finish setting up" card** (`FinishSettingUp`) shows until the microphone is allowed and the keyboard has opened with Full Access at least once (the time it writes in the shared folder), and carries on at the first screen still to do (`FirstRun.carryOn`).

## iPhone: the listening view, sounds and Dynamic Island (8 Dec 2026)

- **Why**: while you talked, the keyboard looked almost the same as while you typed, with keys that did nothing useful and a thin row of bars. Wispr Flow's takes over the whole keyboard and shows it's hearing you (docs/rivals.md). The idea is the same; the look and the sounds are Vesper's own.
- **ListeningView** takes the keys' place rather than covering them, as covered keys could still be found by VoiceOver. `Listening` (VesperCore) decides when. It sits on the keyboard's own background: a sky of its own looked like a box, as iOS leaves 17 points above a keyboard and a strip below that it can't colour.
- **The bars** replaced the Milky Way on the keyboard the same day. The stars drifted by themselves, and all that reached the keyboard was one loudness at a time, in status.json, so a word didn't show as a word: it didn't look as if it was listening. Now `SoundMeter` measures every fiftieth of a second in decibels, the app writes the last 64 of those to sound.dat, and `VoicePlayer` in the keyboard plays them back at their own speed, as they come a few at a time. Only loudness is passed on, never the sound. `VoiceLoudness` sets them against the room's own noise and the voice's own loudness. `VoiceBars` is how tall each bar is: the middle one is now, and the further out, the longer ago. Nothing moves in silence, which is what makes it believable.
- **Drawn by UIKit, not SwiftUI's timeline** (9 Dec 2026). At first a SwiftUI `TimelineView` drew them on a `Canvas`. Now and then the listening view came up with no bars at all, not even the dots of silence, so nothing was drawing; most likely the timeline stayed still after the keyboard had been off screen (when the mic opened Vesper, say), which can't be checked from outside. `VoiceBarsUIView` draws them as one shape filled with the sunset, moved by a `CADisplayLink` that starts each time the view is back in a window or the keyboard's host app is active again. The dots are drawn as soon as it has a size; `VoiceBars.frames` gives dots even for a keyboard with no width yet. When the bars go, the keyboard's trace says how often they were drawn (`VoiceBars.Drawn`), so if they're missing again the trace says whether the clock stopped.
- **The words as you talk** come from the readings ReadAhead already makes, through `show`: every 1.5 seconds, or four times as long as a reading took. Once a recording is over 15 seconds and reading it all takes over a second, only the last 15 are kept and read, for showing. The AI works alongside, so the words don't wait for it. They go to the keyboard in `PhoneStatus.heard`, as `live` does, and only the last 80 characters.
- **Sounds** are system sounds, which the iPhone's silent switch is meant to quieten, and the start one plays in the keyboard, not the app, as the app is in the background. iOS quietens a phone's taps and system sounds while something records, so the app's audio session asks it not to (`setAllowHapticsAndSystemSoundsDuringRecording`). The microphone hears them, which the speech model ignores; but in Whisper mode the quiet voice is made louder to match the loudest thing heard, so there are none. `scripts/make-sounds.py` made them.
- **The Dynamic Island** is a Live Activity: the app says what to show (IslandGlance, from VesperCore; `Island.swift`) and the widget, VesperIsland, draws it. It has no words in it, as anyone can see a Lock Screen. Its buttons run in the app (LiveActivityIntent), whose `IslandButtons` says what they do. iOS only lets one start with the app on screen, which is where sessions start.

## A new look for the iPhone (8 Dec 2026)

- **The keyboard is as close to the iPhone's own as it can be.** People know that one with their eyes shut, so every difference is a mistake waiting to happen. KeyboardLayout holds the sizes, measured on iOS 26. The full stop key went, as the iPhone's has none; what was on keys of its own (again, undo, mic off) moved to the bar, and to holding the mic.
- **The mic is the one thing that's bigger.** At 34 points in a 42 point bar it was hard to hit and looked like an afterthought; it's 50 in 56. iOS 26 puts 17 points of its own above every keyboard that isn't Apple's, and the bar can't go there, so the keyboard stands about 27 points taller than Apple's.
- **No tone button.** The first version had one on the left, with a sky for each tone, which also led to three things that had nothing to do with tones. Nobody could tell what it was. The tones are now words, shown while you talk, when you know what you're writing; the rest is behind holding the mic.
- **A keyboard has no width the first time it's drawn.** Dividing that into ten keys gave sizes below nothing, which crashed it every time it opened. KeyboardLayout takes any width under 200 as 200; a test draws one at no width.
- **An emoji page of its own**, as iOS won't let a keyboard open Apple's. The list is Unicode's 15.1 (scripts/make-emoji.py), which every iPhone Vesper runs on can show. In the simulator the keyboard takes 45 to 50 MB, and 67 for a moment on that page.
- **Next words come from a list** (iPhone/Keyboard/next-words.txt, made by scripts/make-next-words.py from Tatoeba's sentences): which words most often follow each word or pair. Apple learns from what each person types; Vesper's keyboard keeps nothing, so it doesn't. The file is read where it lies, by halves, so it takes next to no memory. One spelling of each word is kept, and BritishSpelling gives the other.
- **Tones** grew out of the styles for each app. Casual was too casual for most chats and Normal too stiff: people tend to keep the capital and drop the last full stop, which is Relaxed. Wispr Flow has tones too; the names, what they do and how they look are Vesper's own. Only the end of the text changes, by fixed rules, so it costs no time and works without the AI. `Tone` is the iPhone's four, each one of the Mac's `WritingStyle`s. The saved names on the Mac are the old ones, so nobody's choices were lost.
- **One set of names, symbols and lines for both (9 Dec 2026).** The Mac's menu said "Relaxed (no full stop at the end)" while the iPhone said "Capitals, but no full stop at the end. For chats", with a symbol only on the iPhone. Now `WritingStyle` holds the name, the line and the symbol, and `Tone` only points to them, so the two can't drift apart; the Mac's menu shows the line in grey under the name (NSMenuItem's subtitle). Casual went at the same time, as it was too close to Low-key; `WritingStyle(saved:)` reads a saved "casual" as Low-key. The words on every screen were rewritten to one voice, kept in BRAND_GUIDE.md.
- **The tone is in tone.json**, which both the app and the keyboard write, unlike the other shared files. It's one word, and the last one to change it is right.
- **Learning words** (`DictionaryOffer`) compares the text box with the last dictation, as the Mac does, but on the phone the box can be seen changing, so it looks 2 seconds after the last change when the box empties (sent), and as the keyboard closes. What's learnt and what's asked about is in "Learning from corrections", below. The keyboard can't write the dictionary, which is in the app's settings, so it leaves words in added.json for the app to take.
- **The app's look** is in iPhone/App/Look.swift: the logo's sunset along the top of each page and cards below, with the colours in Dusk, which the keyboard and first run share. It was one long iOS list, with the dictionary far down it.

## Statistics (8 Dec 2026)

- **Stats** (VesperCore) is a handful of numbers, added to as each dictation finishes. The words said are counted, not the ones typed, so a long snippet doesn't look like fast talking. A day is a number in the time zone you're in, so the clocks changing doesn't break a run, nor does flying, unless it's east over the date line.
- On the Mac it's in the app's settings. On the iPhone it's `stats.json` in the shared folder, as the test keyboard (below) counts too, and that can go on for weeks without the app being opened. If the file is there but can't be read, nothing is counted, rather than starting again from nothing.
- Not shared between devices: that needs iCloud, and so an account, for a number.

## iPhone: listening in the keyboard, a test (8 Dec 2026)

iOS refuses a keyboard the microphone, so the first dictation of a session jumps to the Vesper app and back (SPEC.md 9.3). Other keyboards have found a way round it, so there's a test of it (SPEC.md 9.8).

- **The microphone is a web page's.** The keyboard shows a page of its own, 2 points wide and all but invisible, and iOS lets that page use the microphone if the app has been allowed it. The page is a string in `iPhone/Keyboard/KeyboardEar.swift`, never goes online, and hands the sound to Swift.
- **The speech model runs in the keyboard.** A keyboard can't read the app's files, so the app puts a copy of the model in the shared folder: a clone, which takes no more space. A keyboard may use far less memory than an app (about 177 MB has been measured); the model runs on the Neural Engine, so most of it isn't counted. On a Mac, Ultra peaked at 64 to 66 MB. Whether it fits on an iPhone, and how long it takes to get ready there, is what the test is for. If it doesn't, FluidAudio's 110M model is known to (its issue 1179).
- **A crash guard.** iOS closes a keyboard that uses too much memory without telling it. `KeyboardEarNote` is written before the model is used and crossed out afterwards, so the keyboard can tell. After two it leaves an hour, then four, 16 and a day: at first it stayed off until the next install, so one bad minute ended the test.
- **Why iOS closed it** (8 Dec 2026, from the trace of a real iPhone): twice, straight after an install, while the keyboard loaded the model as the app was getting the same one ready. Each time it was opened again there was less memory free, as loading the model afresh didn't give back all of the last one's. So now it waits until the app has got the model ready in this build, doesn't load it at all while the app has a session, keeps it once loaded, and checks how much memory is free first.
- **Its own targets, VesperPhoneTest and VesperKeyboardTest**, with the same bundle ids, so it installs over the ordinary app and keeps its settings. Linking the speech code made the ordinary keyboard four times bigger even unused, and this way the test can't reach the App Store by mistake. Everything is behind `KEYBOARD_MIC`; RulesTests checks that only the test targets have it.
- **Before it could be released**: Apple hasn't been seen to refuse an app for it, but it could, and could close the way round in any iOS update. Today's way would have to stay as the fallback. Music probably stops while it listens.

## Listening for word list words (8 Dec 2026)

FluidAudio can check a recording for the word list's words with a second, smaller model (Parakeet CTC 110M, 98 MB) and swap them in. Tried on 17 Nov 2026 and not kept: it turned "ums" into "Vesper", gave an ordinary word a capital, and added 2.2 seconds to a one-minute clip. But the word list alone only mends mishearings that someone has already put right, and an unusual name is misheard a new way each time. So it's back, with Vesper checking its answers:

- **`ListenFor.words`** picks what to listen for: the words in the list that are long enough, and unusual enough, not to be heard everywhere. `ListenFor.candidates` then keeps up to ten that something in this dictation sounds like, as the small model works best with few; if there are none, it isn't run.
- **`ListenFor.checked`** compares its answer with what the main model wrote. A word is only changed to a listed one that sounds like it (`SoundAlike`), and everything else stays as it was.
- **Measured with computer voices**, as there were no recordings of real ones: of 126 unusual words said, 42 came out right without it. With it, 109 did with 3 words in the list, 109 with 14 and 113 with 80. Of 150 sentences without any of those words, 0, 11 and 16 changed, nearly all where something sounded just like a listed word ("Vespa", "Neve"). No other words were lost. FluidAudio's own answer, unchecked, changed 17 to 46 of the 150, and harmed other words in 8 to 33 sentences.
- **Time**: 10 to 24 thousandths of a second for a dictation on a Mac, and under half a second for one of 68 seconds, with loading the small model. The small model is kept loaded, and runs on the Neural Engine.
- **Only the person's own words.** Listening for "Vesper" for everyone was considered, but it would turn some people's "Vespa" into it.
- **Not in the keyboard's own listening** (SPEC.md 9.8): it takes about 64 MB more memory than a keyboard can spare.
- `Vesper --transcribe file.wav --listen-for "Siobhan,Vesper"` tries it.

## Learning from corrections (8 Dec 2026)

The first version offered a fix only if the new word was one the keyboard's list didn't have, only on the iPhone within one opening of the keyboard, and on the Mac only as a line in the menu. So most corrections went by unnoticed, and the same mistake came back.

- **Sounding alike is what tells a mishearing from a change of mind.** `SoundAlike` spells both words roughly as they sound and says how close they are, from 0 to 1. Over the line, it's learnt without asking; under it, it's asked about, as before.
- **Common words aren't learnt.** The speech model knows them well, so changing "their" to "there" or "Monday" to "Tuesday" says nothing about the next dictation. The list is the keyboard's words.txt, which make-app.sh also puts in the Mac app. Without it, nothing is learnt by itself.
- **Undo, rather than asking first.** A question has to be answered each time, at a moment when someone is busy with a message; a wrong guess is rare and one tap to put right. Undo also means never again.
- **The Mac looks often, as it can't be told.** Watching for changes through Accessibility works differently in each app, and reading the box now and then works in all of them. A half-typed word that looks like a fix is replaced by the finished one.

## Fix last dictation (10 Dec 2026)

Learning from corrections depends on reading the box a dictation went into, and some apps don't share their text boxes through Accessibility (often web pages, and apps built from them): there, edits went unseen, and nothing said so. A fix that didn't sound alike was offered once, on the pill, and easy to miss. Adding a misspelt word meant putting it right in the app, selecting it, then the menu.

- **Vesper's own window, so nothing has to be read back.** The words before and after are both Vesper's, so every app works the same. `FixWindow` (the Mac app) only shows the words; `FixLast` (VesperCore) decides what's learnt and what goes back.
- **Every change is a fix, so the rules are looser than in the box.** `changes(in:whole:)` needs no stretch of words to line up, as it's sure the window is this dictation, and compares the first and last words as they are; a one-word dictation put right all at once counts. `DictionaryOffer.found(sure:)` learns a rare word ("vesper") that doesn't sound alike. Common words still aren't learnt: a fix for "Friday" would change every Friday. Over four changes is a rewrite.
- **Swapping it back in, never guessing.** As with Undo, the text before the cursor is read and must still end with the dictation. Where the app doesn't say, the key watch is the check instead: it already sees every key and click (and skips Vesper's own presses), so "nothing since the dictation went in" means the cursor is still after it. Otherwise the fixed text is copied, rather than risk deleting the wrong words.
- **The watch on the old words stops** before the swap, or it would see the fixes and offer them again; after a copy nothing is watched, as the box may still have the old words, which would look like fixes the wrong way round.
- **Control-Command-E**, beside ⌃⌘V and ⌃⌘Z, kept by Vesper for itself like them.

## The Mac's Dictionary window (9 Dec 2026)

The old window was a plain list with a form behind "Add a word", so adding one name took a click, two boxes, Save and a click back. It also said "word list" where the iPhone says "Dictionary".

- **One line to add a word**, as most words need only "Write it as": type and press Return. "Sounds like" is the second box, optional. The newest come first, so what was just added is in sight. Changing one still opens the same form as the iPhone's (`WordForm` in VesperUI).
- **The iPhone's look**: its sunset across the top, running up behind the window's buttons (a transparent title bar), and its coral and violet. `WordsView` is the Mac's only; the iPhone's page is `DictionaryView`. Both edit through `WordsModel`.
- **Adding a word selected in any app**, from Vesper's menu, as names turn up in what you're reading or writing. The selection is read through Accessibility as the menu opens (`Selection.selectedText`, at most a tenth of a second a question, so the menu isn't held up), never by copying, which would touch the clipboard each time the menu opened. `SelectedWord` (VesperCore) says what counts: up to four words on one line, without the punctuation around them.
- **Called your dictionary everywhere on screen**, as on the iPhone. The file is still words.txt, and the code still says word list.

## Words said twice (8 Dec 2026)

Ultra writes down "to this, to this version", which Bark Clean leaves out. The AI tidy-up is told to take such slips out but often doesn't, and on many phones there is no AI. `Repeats` does it by rule, only for phrases that start with a small word, as that's where people pick a sentence up again.

Run over two million ordinary sentences (Tatoeba's), where it should change next to nothing, the first version changed 174, nearly all wrongly ("call a spade a spade", "what he does, he does well"). It now changes 13, most of them real slips.

## UK or US English (added 30 Nov 2026)

The choice came before releasing Vesper to others. It is one setting, `british` (true for UK), passed down as before; the old "British spelling" tick used the same key, so it carries over. A new copy takes its first value from the region (English.britishByDefault): the United States, its territories and the Philippines start on US English.

- **US English leaves spelling alone**: the speech models write American spelling already, so there's no American word list to keep.
- **"Pounds" by context.** UK English keeps the old rule (money unless a weighing word comes before, such as lost or weighs, or "of" after). US English turns it into £ only after a spending word (cost, paid, price, spent, for and so on), so "it cost twenty pounds" is £20 and "it weighed twenty pounds" stays. "Dollars" is $ in both.
- **"Period" only where a sentence ends**, and not after words like "a difficult" or "the trial", since it's an ordinary word in American English. Only in US English, so UK dictations can't change.
- **The AI tidy-up's instructions differ only in the number examples, the spelling line and the Oxford comma**; the UK instructions are byte for byte as before (checked with cmp on 30 Nov 2026), so the UK tidy-up didn't change. Its examples for US English are the British ones with three swapped. check-tidy.sh runs a US round with `--us` (passed on 30 Nov 2026).
- **The test modes take `--us` or `--uk`** (Settings.british), to try the other without changing the menu.
- **The choice is saved the first time the app opens** (Settings.settleEnglish, and PhoneVesper's init), not left as a registered default: a copy with other settings already saved was in use before the choice existed and keeps UK English, whatever the region (found in review).

## Spoken edits (added 7 Dec 2026)

Instructions said in the middle of a dictation ("wait, delete everything I've said, let's start again"), understood in the speaker's own words and confirmed before anything changes (SPEC.md 4.13). On the Mac first; the rules are in VesperCore and the AI part in VesperSpeech, so the iPhone can use both.

- **Always ask, because the AI can't tell when it's wrong.** On tricky sentences that only sound like instructions ("please delete that last line and send it back"), Apple's model on its own took 8 of 15 for one, and said it was 85 to 95% sure every time. So asking only when it's unsure wouldn't work. Asking every time costs one tap, and a wrong guess costs no words.
- **Rules first, then the AI, then the rules again** (SpokenEdit). Rules look for parts where hardly a word is about anything but the dictation. Clear ones ("let's start again") need no AI, so they're instant and work without Apple Intelligence. The others go to the model, which gets the dictation in numbered parts and answers with a number and a kind (`@Generable`), and the rules check the answer.
- **Numbered parts, not quotes.** Asked to copy out the instruction's exact words, the model took too much (right in 7 of 13). Asking for its reasons first was no better. So code splits the dictation and the model only points.
- **The speech model leaves out every full stop when there's no pause**, so sentences alone aren't enough: parts are also split at the words instructions start and end with ("... at 3 | wait delete everything I've said let's start again | hi Sam ...").
- **How well it does.** On 94 made-up dictations written separately and not used for tuning: 26 of 35 instructions spotted, and no needless question in 59 ordinary dictations, many written to be confusing. Four of the nine misses pointed at words that were never said. After fixing what those showed, and what a code review found, 30 of 35 and still none (no longer a blind test). On the tuning sets: 31 of 32, with one needless question in 30.
- **Weak spots**: "take out that bit" in a long sentence with no pauses may offer more than was meant (the question shows it), and a name spelt two ways ("Jon", "John") isn't found.
- **Only a lone tap of Fn is a yes.** A double tap is how the next dictation starts, so it can't be one. Escape is kept from the app in front while a question is up, as there it might close a window (FnKeyMonitor.takesEscape).
- **Only what the question says changes.** At first a yes also took out short sentences beside the instruction ("No.", "Don't forget."), and "delete the first sentence" took out the last one (found in review). When it isn't clear which words are meant, nothing is offered.
- **Nothing said is lost**: after a yes the whole dictation goes in Recent as well.
- **Before the "no wait" fix**, which then only sees what's left; after a no it's skipped, as a no means "leave my words alone".
- **Any reply shape can have the time limit** (OnDeviceAI.limited), which the plain text replies now use too.
