# The first release (1 Dec 2026)

Finished items moved from TODO.md.

- [x] Vesper 0.1 on GitHub (github.com/JudeLewis/vesper/releases/tag/v0.1): signed with a Developer ID, accepted by Apple's check (notarised) and stapled. Checked on a fresh download: macOS accepts the disk image and the app ("Notarized Developer ID"), and the released app's speech and AI tidy-up test modes give the same text as the everyday build. Xcode wouldn't make the Developer ID certificate, so it was made on developer.apple.com (README, "Making a release"). SPEC.md 10.1.
- [x] The README's "Why I made it" made shorter and plainer.
- [x] The first monthly rivals check ran at 10:37 and added its section to docs/rivals.md.
- [x] A 17 second clip of a dictation at the top of the README (docs/demo.gif), from the fourth take, trimmed and cropped.
- [x] "to three thirty" came out as "£3:30" when "pounds" came later in the sentence (seen in the video takes): a money sign on a clock time now comes off. SPEC.md 4.3.
- [x] Everyday installs signed with the Developer ID like releases, so a download and an install share permissions.
- [x] Vesper on a second test iPhone (an iPhone 15, without Apple Intelligence, so no AI tidy-up): `./scripts/install-phone.sh <id>` installs on a phone other than the one in scripts/phone-target, and the install tries again if the link to the phone drops.
- [x] Letters on the iPhone keyboard, so a slip can be fixed without switching keyboard: a letters page like Apple's (shift, caps lock, a capital by itself at the start of a sentence), with 123 for the numbers and punctuation page. No autocorrect or word suggestions. SPEC.md 9.2.
- [x] "One point one" written as 1.1 by the fixed rules, so phones without Apple Intelligence get it too (seen on the test iPhone 15), and "two point five percent" as 2.5%. SPEC.md 4.3.
- [x] Keys on the iPhone keyboard act the moment they're touched, taps in the gaps go to the nearer key, more than one finger at once, and no delay at the screen edges (in testing, the letters felt slower than Apple's keyboard).
- [x] The code's names changed from Murmur to Vesper: modules, folders, the iPhone project and targets, the test binary and the logo file. Hidden ids (bundle ids, App Group, murmur://start, log subsystem) keep the old name so permissions and phone settings carry over.
- [x] From a dictation on the test iPhone 15: letters written with full stops ("D. p. c.") joined as "DPC", and "open brackets" (plural) opens a bracket when a closing one is said later, so "setting. Open brackets, see specification)" is now "setting (see specification).". SPEC.md 4.3 and 4.6.
- [x] The iPhone screen stays on while you talk (found going dark mid-dictation in testing): the app while it listens or writes, and the keyboard by its app object's idle timer and a tiny silent video. Stayed on through a minute with Auto-Lock at 30 seconds on the test iPhone 16. SPEC.md 9.1 and 9.4.
- [x] The screen staying on checked on the second test iPhone too (iPhone 15, iOS 26 rather than 27, installed 1 Dec 2026): it stayed on during a dictation from the keyboard.
