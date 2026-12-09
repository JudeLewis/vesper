# The Mac's Dictionary window, and steadier bars on the iPhone (9 December 2026)

How it works is in SPEC.md 4.2 and 9.2; why, in docs/architecture.md, "The Mac's Dictionary window" and "iPhone: the listening view, sounds and Dynamic Island".

- [x] The Mac's word list window became the Dictionary window: a word added in one line (Return to add), an optional "sounds like", the newest first, Undo for a word learnt from a correction, and ✕ on hover to delete. Mocked up first, next to the old window.
- [x] "Add “Siobhan” to your dictionary" in the Mac's menu, for a word selected in any app.
- [x] "Word list" became "your dictionary" in the Mac's menu and pill, as on the iPhone.
- [x] The keyboard's bars drawn by UIKit, started again each time the keyboard is back on screen, with the dots there from the first moment: now and then they hadn't shown at all. The keyboard's trace says how often they were drawn.

Checked with pictures of the window, light and dark, and the iPhone build. Trying them for real is in TODO.md.
