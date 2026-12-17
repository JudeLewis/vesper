# Emoji and the on-device AI (17 December 2026)

How it works is in SPEC.md 4.8 and 4.11, and docs/architecture.md ("Emoji are pictures to the AI").

- [x] "No wait" with a spoken emoji (found 11 Dec 2026): "lunch on Monday, no wait, Tuesday, laughing face emoji" wasn't corrected on the Mac, as the fix saw the emoji's words. Done: the fix now sees emoji as pictures, and one it leaves out goes back (Emoji.putBack). Tried with `--fix`: "Lunch on Monday. No wait, Tuesday. Laughing face emoji." now gives "Lunch on Tuesday. 😂".
- [x] AI tidy-up and spoken emoji (found 12 Dec 2026): Apple's model dropped the emoji in two of three short dictations ending in one, so its whole answer went and the sentence had no full stop. Done: the final check puts a dropped emoji back, as it does words.
