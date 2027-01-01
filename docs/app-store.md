# The iPhone app on TestFlight and the App Store

What goes into App Store Connect for the iPhone app, kept here so it changes with the app. Uploads are made with `./scripts/release-phone.sh` (SPEC.md 10.2).

## The app

| Field | Value |
| --- | --- |
| Name | Vesper Dictation (it shows as Vesper on the Home Screen) |
| Subtitle (30) | Private dictation, on device |
| Bundle id | com.judelewis.murmur.iphone (the keyboard: com.judelewis.murmur.iphone.keyboard) |
| SKU | vesper-iphone |
| Primary language | English (UK) |
| Category | Productivity; second: Utilities |
| Price | Free, all countries but mainland China (which asks for government filings about AI features) |
| Age rating | 4+ (no to every question) |
| Privacy | Data Not Collected (Send feedback only opens Vesper's feedback form, a web page, in Safari, with nothing filled in by the app) |
| Privacy policy | https://github.com/JudeLewis/vesper/blob/main/PRIVACY.md |
| Support | https://github.com/JudeLewis/vesper/issues |
| Marketing | https://github.com/JudeLewis/vesper |
| Copyright | 2026 Jude Lewis |
| Release | By hand, once Apple has approved it |

## Promotional text (170)

Talk instead of typing, in any app. Vesper turns your voice into tidy text on your iPhone itself: free, private, no account, and nothing leaves your phone.

## Keywords (100)

dictation,voice typing,speech to text,keyboard,transcribe,voice to text,swipe,offline,notes,writing

## Description

Vesper is a free, private dictation keyboard. Tap the mic, talk, and your words are typed into any app: Messages, Mail, Notes, WhatsApp, anywhere you can type.

Everything happens on your iPhone. A speech model runs on the phone itself, so your voice is never sent anywhere. There's no account, no subscription and no tracking. Vesper is open source.

TIDIED AS YOU'D TYPE IT
- Punctuation and capitals added for you
- "Um" and "er" taken out
- Numbers as digits: "£250", "3:30", "2.5%"
- Say "new line", "question mark" or "open bracket" when you want them
- UK or US English

YOUR WORDS, SPELT RIGHT
- A dictionary for names and jargon, which learns when you put a word right
- Snippets: say "my email" and get your address
- Four tones, from polished for work to low-key for close friends

APPLE INTELLIGENCE
On an iPhone with Apple Intelligence, an on-device AI tidy-up fixes grammar and misheard words, "Monday, no wait, Tuesday" becomes "Tuesday", and Command Mode rewrites selected text when you say "make this friendlier". It all stays on the phone.

A KEYBOARD THAT TYPES TOO
Vesper's keyboard looks and feels like your iPhone's own, with letters, numbers, emoji, autocorrect, next-word suggestions and swipe typing, so you needn't switch keyboards. It keeps nothing you type.

HOW IT WORKS
iOS doesn't let keyboards use the microphone, so the Vesper app listens while the keyboard types. Tap the mic on the keyboard and Vesper opens to turn the microphone on; tap ◀ at the top left to go back to your app. It then stays on for 10 minutes after your last dictation (or an hour, or until you turn it off, in Settings), so you can keep dictating straight from the keyboard.

The first time you open Vesper, it downloads its speech model (about 600 MB, best on Wi-Fi) and gets it ready for your iPhone, which takes a few minutes.

There's a free Mac app too, at github.com/JudeLewis/vesper.

## What's New in 1.1

Vesper hears you better.
- Any emoji by name: "laughing face emoji", "four leaf clover emoji".
- Brackets and quotes you say stay in.
- "Comma" and "scratch that" work more often.
- The tidy-up keeps your own words, slang included, and adds no long dashes.

## What's New in 1.2

Ready sooner, and a keyboard that's easier to type on.
- Ready in seconds after an update, and the first download shows how far it has got.
- Autocorrect fixes more, looking at the words before: "cant" to "can't", "ill be there" to "I'll be there".
- Fewer wrong letters: the keys learn where your fingers land, and fast typing keeps every letter.
- Hold space to move the cursor, as on Apple's keyboard.
- Quiet keys, and only Vesper's mic shows. For a tap as you type, turn on Feel the keys in Settings.
- "No, scratch that" takes out just what you changed, and the tidy-up keeps your own words.
- Whisper, and Vesper notices: it makes your words louder by itself.
- Send feedback, at the bottom of Settings.

## What's New in 1.2.1

The voice model downloads once.
- Before, the app sometimes said "Downloading the voice model" again, even with nothing updated. Now Vesper loads the model from your phone, tries again if it isn't ready at first, and only downloads it again if its files really are damaged.

## What's New in 1.2.2

Vesper takes up much less space.
- Each update left over 1 GB of old copies of the voice model on your iPhone. Vesper now clears them the first time you open this version. Your dictionary, settings and the voice model itself stay as they are.

## What's New in 1.3

Speak in your own languages, and a calmer wait.
- Tick the languages you speak in Settings, Languages. Vesper hears which one you're using, sentence by sentence, even several in one go.
- Apple Intelligence tidies French, German, Spanish, Italian, Portuguese, Dutch, Swedish and Danish too.
- Hebrew, with a voice model of its own.
- Emails laid out and tones in every language.
- Say "delete all that, start again" while dictating, and Vesper asks before changing anything.
- Try again: a dictation that didn't come through is kept for a day.
- The voice model's wait shows the time left, keeps moving, and chimes when it's ready.

## TestFlight

- **Beta app description:** the promotional text above, then "Please report problems at github.com/JudeLewis/vesper/issues."
- **What to test:** "Dictating from the Vesper keyboard in your usual apps, and typing on its keys. Tell us about anything it writes wrong, and anything that's confusing to set up."
- **Feedback email:** set in App Store Connect (it is shown to testers).
- **Public link:** one external group, "Public", with the public link off (8 Dec 2026: the App Store is simpler). If it's turned on, no tester limit beyond Apple's 10,000. Builds last 90 days, so a new one goes up at least every 80 days.

## Notes for Apple's review

Vesper is a dictation keyboard. No account or sign-in is needed.

1. Open Vesper. A short first run asks for the microphone, then shows how to turn on the keyboard (Settings, Keyboards, turn on Vesper and Allow Full Access) and switch to it, then offers a practice dictation. "Not now" under the main button moves past each set-up step, and the cross in the top corner leaves the practice. Settings, "Walk me through it" runs it again. Meanwhile the speech model downloads (about 600 MB) and is prepared for this iPhone's chip, which can take a few minutes the first time. Please wait for "Ready" on the Home tab.
2. Full Access is needed only so the keyboard and the app can share small files in their App Group (the request to start, and the finished text). The keyboard sends nothing over the network.
3. In any app (Notes, say), switch to the Vesper keyboard with the globe key and tap the mic. iOS doesn't allow keyboards to use the microphone, so the keyboard opens the Vesper app, which turns the microphone on and says to tap ◀ to go back; this is the same approach other dictation keyboards use. Talk, then tap the tick: the text is typed.
4. The app keeps the microphone on in the background (audio background mode) for 10 minutes after the last dictation (the user can choose 1 hour, or until they turn it off), so the next one can start straight from the keyboard. The orange indicator shows while it's on, the app shows the session, and it can be ended from the app or the keyboard. Audio is never sent; it's only stored on the iPhone briefly while a dictation is written, and for up to a day if it fails, so the user can tap Try again.

The keyboard works without Full Access as an ordinary keyboard (letters, numbers, punctuation, autocorrect, the globe key); dictation needs it.

## Screenshots

6.9-inch (1320 x 2868), up to 10: dictating into Messages from the keyboard (listening, then the words typed in above the letters page), the app's Home, Dictionary and Tone pages. Made by `./scripts/app-store-pictures.sh` in the iPhone simulator (it has no Notes app), into build/app-store-pictures. A UI test (iPhone/Screenshots) turns the keyboard on in Settings and taps through, with made-up sample dictations and statistics, a made-up dictionary, and a made-up contact (Sam Taylor) for the conversation's picture. Messages heads the conversation with a made-up phone number, so the name is drawn over it. While the keyboard dictates, the script answers for the app through the shared folder, so the words are always the same and no microphone is needed. Numbered in the order they go in App Store Connect: 1-listening, 2-typed, 3-home, 4-dictionary, 5-tone.
