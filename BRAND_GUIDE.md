# Vesper brand guide

How Vesper looks and sounds, on the Mac, the iPhone and anywhere it's written about. Agreed on 9 Dec 2026, when every screen's words were rewritten to match. Check new wording against this before it ships.

## Voice

Vesper sounds like a sharp, friendly tool made by people who care: short, sure of itself, warm, with a wink now and then. Confident and brief, British, never smug.

1. **Lead with what you get.** "Talk. Vesper types." beats "Speech is turned into text on the device".
2. **Short.** Titles of 2 to 5 words; lines of 15 words or fewer; one idea per line.
3. **Talk to "you".** The app is "Vesper", never "we" or "the app".
4. **Buttons start with a verb** and say what happens: "Add the keyboard", "Try it", "Open Settings". "Not now" is the quiet way past.
5. **Privacy is the boast.** Say "stays on your iPhone" or "on this Mac" proudly, once a screen at most.
6. **No tech words.** Not "model", "session" or "transcribe". Full Access gets one plain line. Apple's own names (Apple Intelligence, Full Access, System Settings pages) are used exactly as Apple writes them.
7. **Play only where it costs nothing:** greetings, empty lists, the done screen, a success ("Nailed it", "You're in!"). Never in errors.
8. **Errors say what happened and the one fix.** No blame, no "please", no "sorry". A question is fine where trying again is the fix: "Didn't catch that. Try again?"
9. **House style:** British spelling, sentence case, no em dashes, an exclamation mark only for Bright and the done screens, and an ellipsis only on a button or menu item that opens a window.
10. **Banned:** "simply", "just" (as filler), "please note", "utilise", "seamless", "revolutionary", "AI-powered".

| Instead of | Write |
| --- | --- |
| Say it, and it's typed | Talk. Vesper types. |
| Vesper can't use the microphone. Allow it in Settings, then try again. | Your mic is off for Vesper. Turn it on in Settings. |
| Couldn't get the speech model. Check the internet, then try again. | The download stopped. Check your connection and try again. |
| That worked | Nailed it |
| Getting ready | Tuning in |

## Names

The same thing has the same name on the Mac and the iPhone.

- **Tones:** Polished, Relaxed, Low-key and Bright on both, with the same symbols and lines (written once, in `Sources/VesperCore/Styles.swift`). Each line is written the way its tone writes: Relaxed has no full stop, Low-key is all small letters, Bright ends on "!". The Mac adds As said and Code, below a line.
- **Your dictionary**, never "word list", in anything people read. A word's other box is "Sounds like".
- **Tidy speech:** "Cuts the ums and ers".
- **Whisper mode:** Automatic ("Louder when Vesper hears you whisper"), Always ("Every dictation made louder") or Off ("Never made louder"; on the iPhone, "Only when you tap Whisper on the keyboard"), from `WhisperMode` in `Sources/VesperCore/Whispering.swift`. While it's at work, the Mac's pill says "Whispering". The iPhone keyboard's button says "Whisper" when off and "Whispering" when on, with "Heard you whisper" under it when Vesper turned it on.
- **Sounds:** "A soft chime as it starts and stops".
- **Numbers:** words, words a minute, day streak.
- **Mic**, not microphone, in Vesper's own lines; Apple's pages keep their names (Microphone, Accessibility, or Device Control and Data Access from macOS 27).

## Colours

Dusk: the logo's sky going from night to sunset, with the stars on top.

| Name | Hex | Where |
| --- | --- | --- |
| Night | #1B2550 | The logo's sky, text by day |
| Deep night | #141B42 | The top of the skies, the first run |
| Violet | #4A3C7A | The logo's middle, buttons and icons by day |
| Plum | #6A4A86 | Buttons' gradient |
| Glow | #E9846B | The logo's horizon, switches |
| Peach | #F6B197 | Highlights by night |
| Star | #FFFFFF | The stars, text by night |

The iPhone's pages are light or dark as the phone is (`iPhone/App/Look.swift`); the first run and the keyboard's listening view are always dusk. The keyboard itself looks like Apple's, day and night, except its round mic button, in the dusk gradient.

## Logo

Starlings at dusk: `Resources/Logo/vesper.svg`. `scripts/make-icons.sh` turns it into both app icons. Don't redraw or recolour it.
