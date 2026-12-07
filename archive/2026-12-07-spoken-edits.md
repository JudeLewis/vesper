# Spoken edits on the Mac, 7 December 2026

Say "delete all that, let's start again", "take out that last bit" or "change Monday to Tuesday" in the middle of a dictation, and Vesper asks, then does it (SPEC.md 4.13; how and why in docs/architecture.md).

- Fixed rules spot clear ones; Apple's on-device AI reads the rest, and the rules check its answer.
- Vesper always asks on the pill first: Fn for yes, Escape for no, and every word is kept after 8 seconds.
- After a yes, the whole dictation is still in Recent.
- On 94 made-up dictations it hadn't seen: 26 of 35 instructions spotted (30 after fixes), and no needless question in the 59 without one.
