# First version, 2 November 2026

Built in one session, started in another project's folder and moved here.

- Double tap Fn to start and stop (chosen over holding the key).
- Speech to text on the Mac with Parakeet Bark 3.0 Clean; Bark 3.0 word for word as the alternative.
- British spelling, word list, first-letter capital, trailing space.
- Paste with Command-V and restore the clipboard; recent dictations in the menu.
- The pill, the menu, sounds, Escape to cancel, 15-minute limit, retry a failed recording.
- Permission checks for microphone, Accessibility and the Fn key setting; Open at Login on first run.
- Install script, speech check script, 30 unit tests, pre-commit hook, CI.
- The first real test failed: the 🌐 key's extra key press (179) cancelled every double tap. Fixed, with tests from the real timings in the log, and confirmed working.
- Added Murmur's own log (Log.swift).
- Project set-up: a how-it-works section in docs/architecture.md, rules tests (SPEC sections, no em dashes), and working notes for keeping docs current, keeping things light and iPhone builds.
