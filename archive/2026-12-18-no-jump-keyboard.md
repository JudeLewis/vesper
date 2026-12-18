# Dictating without the jump to the app (stopped 18 Dec 2026)

- [x] Dictating without the jump to the app (SPEC.md 9.8): the test build has been on a real iPhone since 18 Dec 2026. Left: a few days' use, read its trace for keyboard closings, then decide whether it goes to Apple.

Stopped on 18 Dec 2026: on an iPhone 16, iOS closed the keyboard every time it got the speech model ready (the bar said it was getting ready, then iOS swapped back to the previous keyboard), as the model needs more memory than iOS lets a keyboard use. Measured on a Mac with `--transcribe`: 69 MB peak footprint the usual way, 143 MB on the main processor only, so that's no way round it. The mic opens the app once and stays ready instead (SPEC.md 9.3), as Wispr Flow's does. Possible later: a much smaller model only in the keyboard (Parakeet TDT-CTC 110M, English only, less accurate).
