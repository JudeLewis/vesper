# Changelog

What changed in each version of Vesper. [SPEC.md](SPEC.md) describes how everything works now.

## Unreleased

### Mac
- Other languages: tick the languages you speak in Settings, Language: 24 besides English, among them French, German, Spanish, Italian, Portuguese, Dutch, Polish, Russian and Ukrainian, and Hebrew. Vesper hears which one you're speaking, sentence by sentence, so you can switch between them, even in one dictation, with nothing to choose first. English sentences get all the English extras.
- Apple Intelligence tidies French, German, Spanish, Italian, Portuguese, Dutch, Swedish and Danish too, and fixes "no wait, I mean" in them ("lundi, non attends, mardi" writes "mardi"). Emails are laid out, and tones work, in every language.
- Hebrew, with a speech model of its own (ivrit.ai's Hebrew Whisper, about 900 MB), downloaded only when you tick Hebrew. Ticked with other languages, it hears again the sentences the main model couldn't make out; ticked on its own, its words appear once you stop, so Type as I speak is off for it.
- The speech model is downloaded once: if it fails to load for a moment, Vesper tries again from the files on your Mac rather than deleting them.

### iPhone
- No more waiting for the voice model when the keyboard opens Vesper: it says "You're live" at once, so you can jump back and talk while the model loads.
- Vesper takes up much less space: each update left over 1 GB of old copies of the voice model behind, and they're now cleared the first time a new version opens.
- Hebrew's model finishes downloading and stops starting over when the iPhone runs short of memory, and Home says it's the Hebrew model that's downloading.
- If the quick copy of the voice model doesn't work on your iPhone, Vesper leaves it out, which saves time at each open, and space.
- Copy timings, in Settings under Feedback: copies what Vesper did and when, and what takes its space, never your words, to paste into a message about a problem.
- A better wait while the voice model downloads or gets ready: one bar for the whole wait that keeps moving rather than sitting at 99%, the time left ("About 3 minutes left"), the steps ticked off as they're done, and a soft sound when it's ready, so you don't have to watch it. The download itself is quicker to finish, as it no longer stops part way to get each piece ready.
- Other languages: tick the languages you speak in Settings, Language: 24 besides English, among them French, German, Spanish, Italian, Portuguese, Dutch, Polish, Russian and Ukrainian, and Hebrew. Vesper hears which one you're speaking, sentence by sentence, so you can switch between them, even in one dictation, with nothing to choose first. English sentences get all the English extras.
- Apple Intelligence tidies French, German, Spanish, Italian, Portuguese, Dutch, Swedish and Danish too, and fixes "no wait, I mean" in them ("lundi, non attends, mardi" writes "mardi"). Emails are laid out, and tones work, in every language.
- Hebrew, with a speech model of its own (ivrit.ai's Hebrew Whisper, about 900 MB), downloaded only when you tick Hebrew. Ticked with other languages, it hears again the sentences the main model couldn't make out; ticked on its own, its words appear once you stop, so Type as I speak is off for it.
- Try again: if a dictation doesn't come through (the speech model fails on it, or iOS stops Vesper part way), the Vesper app keeps the recording for a day and its Home page offers Try again, so you don't have to say it all again.
- Spoken edits, as on the Mac: say "delete all that, let's start again", "take out that last bit" or "change Monday to Tuesday" while dictating, in your own words. Nothing is typed until you answer: the bar above the keys asks what Vesper would change, with No and Yes. On to start with; in Settings.

## iPhone 1.2.1 (20 December 2026)

### iPhone
- The voice model is downloaded once. Before, every so often the app said "Downloading the voice model" again, even with nothing updated: a load that failed for a moment deleted the model's files. Now Vesper loads it from your phone and tries again, and only checks the files if it still can't get ready.

## iPhone 1.2 (18 December 2026)

### iPhone
- "No, scratch that" no longer leaves the "no" behind, or the sentence you meant to take out: "Friday. No, scratch that. Monday." and "Friday. Scratch that, no, Monday." both write "Monday.". It takes out a question before it too.
- "No, scratch that" in the middle of a long sentence takes out only the words you changed, not the whole sentence before it: "the one based on the word, no, scratch that, based on the letters" keeps "the one".
- "No wait" works when an emoji comes after it: "lunch on Monday, no wait, Tuesday, laughing face emoji" writes "Lunch on Tuesday 😂". And an emoji the AI tidy-up leaves out goes back, rather than the whole tidy-up going without it.
- Whisper mode notices a whisper by itself: whisper, and Vesper makes that dictation louder so every word is heard. On the Mac, "Whispering" shows while it does. Settings has Automatic, Always or Off, Automatic to start with; if Whisper mode was on, it stays on as Always.
- Send feedback, at the bottom of the iPhone app's Settings and in the Mac's menu: a short form opens in your web browser, and you don't need an account. On the Mac, Vesper's version, your system's and a few settings are already filled in below it; nothing you've typed or said is in it.
- Vesper can be used straight away after an update, rather than a few minutes later: while the voice model gets ready for the iPhone's chip, it runs on the main processor meanwhile.
- The first download shows how far it has got ("43%"), and says "Downloading" rather than "Tuning in". A download that stops carries on by itself, from where it stopped, before Vesper asks you to try another Wi-Fi.
- "Keep recordings for testing" in Settings, off to start with: your dictations are kept on the iPhone for 7 days, to check changes to Vesper against your own voice, and then it turns itself off.
- Fast typing no longer drops letters or types the key next door: a tap between two keys types the nearer one, as on Apple's keyboard, and a quick tap counts where your thumb landed, however it rolls as it lifts.
- A Whisper button at the top of the keyboard while you talk: tap it and your words are made louder until the mic goes off, and it fills in by itself when Vesper hears you whisper. "Listening" is now small at the bottom.
- Hold space to move the cursor, as on Apple's keyboard: the keys go blank and the cursor follows your finger, left and right a letter at a time, and up and down a line.
- The keyboard no longer shows iOS's own mic in the corner below it, which looked like a second Vesper mic. Vesper's mic is the round one at the top.
- Keys no longer give a tap you feel as you type, as on Apple's keyboard. "Feel the keys" in Settings turns it back on.
- Fewer wrong letters: the keyboard learns where your fingers tend to land and allows for it, and a quick tap that rolls onto the next key as you lift types the key you meant.
- Autocorrect fixes more, as Apple's keyboard does: "ill be there" becomes "I'll be there" once you type the next word ("I feel ill" stays), "thisis" becomes "this is", and "ot" becomes "to". Typing fast no longer skips a correction like "cant" to "can't".
- Autocorrect and the keys look at the words before too: "around the woeld" becomes "around the world", not "would", and after "The quick brown fo" a touch between x and c types x. In tests, fast typing got about a sixth fewer words wrong.
- "cant" becomes "can't" every time: deleting straight after a correction puts back what you typed that once, rather than stopping that word being corrected until the keyboard was closed.
- The words above the keys are laid out as on Apple's keyboard: what you typed on the left, the likeliest word in the middle.
- Keys click as you type, when Keyboard Clicks is on in the iPhone's own settings.

## 0.3 (18 December 2026)

Fix last dictation, Whisper mode that notices a whisper by itself, Send feedback, emoji by name and a steadier "scratch that". Copies on 0.2 offer it at the top of the menu, or click "Check for updates…".

### Mac
- Brackets, quotes and symbols you say out loud are no longer lost when the AI tidy-up is on.
- "Comma" works when the speech model writes it as "Commer".
- "Scratch that" works when it comes straight after a word, with no pause before it, as long as you start the sentence again after it.
- "No, scratch that" no longer leaves the "no" behind, or the sentence you meant to take out: "Friday. No, scratch that. Monday." and "Friday. Scratch that, no, Monday." both write "Monday.". It takes out a question before it too.
- "No, scratch that" in the middle of a long sentence takes out only the words you changed, not the whole sentence before it: "the one based on the word, no, scratch that, based on the letters" keeps "the one".
- Any emoji by its name: say the name and "emoji", such as "laughing face emoji" or "four leaf clover emoji". About 2,100 names, with "face" or without.
- The AI tidy-up keeps your own words: it only swaps a word for one that sounds like it (a mishearing), so "homie" no longer becomes "mate". If it swaps one anyway, the word you said goes back and the rest of its tidy-up is kept, rather than none of it. Letters said one by one, like "PR", are never swapped for a word.
- No more long dashes from the AI tidy-up: one it adds becomes a comma.
- "No wait" works when an emoji comes after it: "lunch on Monday, no wait, Tuesday, laughing face emoji" writes "Lunch on Tuesday 😂". And an emoji the AI tidy-up leaves out goes back, rather than the whole tidy-up going without it.
- Whisper mode notices a whisper by itself: whisper, and Vesper makes that dictation louder so every word is heard. On the Mac, "Whispering" shows while it does. Settings has Automatic, Always or Off, Automatic to start with; if Whisper mode was on, it stays on as Always.
- Send feedback, at the bottom of the iPhone app's Settings and in the Mac's menu: a short form opens in your web browser, and you don't need an account. On the Mac, Vesper's version, your system's and a few settings are already filled in below it; nothing you've typed or said is in it.
- Dictated text stays on this Mac: Universal Clipboard no longer sends it to your iPhone or iPad as it's pasted, or when it's left on the clipboard for you to paste.
- A password copied from a password manager isn't put back on the clipboard after a dictation, so it no longer stays there for good.
- Updates after this one are checked more strictly: before they're unpacked, and the list of versions must be signed too.
- Emails: a list just before the sign-off no longer leaves two blank lines above "Thanks".
- Fix last dictation: Control-Command-E, or "Fix last dictation…" in the menu, opens your last dictation in a small window. Put the wrong words right and press Return: Vesper changes them in the app and learns them for next time. It works in every app, including those where Vesper can't see your edits.

## iPhone 1.1 (11 December 2026)

### iPhone
- Any emoji by name: say the name and "emoji", such as "laughing face emoji" or "four leaf clover emoji". About 2,100 names, with "face" or without.
- Brackets, quotes and emoji you say out loud are no longer lost when the AI tidy-up is on.
- "Comma" works when the speech model writes it as "Commer", and "scratch that" works straight after a word, as long as you start the sentence again after it.
- The AI tidy-up keeps your own words: it only swaps a word for one that sounds like it, so "homie" no longer becomes "mate". No more long dashes from it either.

## 0.2 (9 December 2026)

A set-up window, automatic updates, your dictionary and spoken edits. 0.1 can't update itself: choose Quit Vesper in its menu, then download this one from the release and drag it into Applications; your settings and dictionary are kept.

### Mac
- A set-up window the first time Vesper opens: what it needs and why (the microphone, Accessibility, the 🌐 key setting and the speech model), one button for each, a tick as each is done, and a box to try a first dictation. macOS's questions now come only when you click Allow.
- Automatic updates, with Sparkle: about once a day Vesper checks GitHub for a new version, which then waits at the top of the menu and installs with one click. "Check for updates…" in the menu; the daily check can be turned off in Settings.
- One "⚠️ Finish setting up Vesper…" line in the menu, which opens the set-up window, instead of a line for each thing left.
- Vesper learns from your corrections: put a misheard word right and, if yours sounds like it, it goes in your dictionary by itself. The pill says so, and the menu can undo it.
- Vesper listens for the words in your dictionary by their sound, so unusual names come out right far more often. A 98 MB download, the first time; in Settings.
- With the Ultra model, words said twice by accident are taken out ("to this, to this version").
- A dictionary word in small letters gets a capital at the start of a sentence.
- Statistics in the menu: how many words you've dictated, how fast you talk and your day streak. Only the numbers are kept, on the Mac.
- Tones in place of styles: "Tone in Messages" in the menu now has Relaxed (no full stop at the end) and Bright (an exclamation mark at the end). Normal is now called Polished and Very casual Low-key. Messages and WhatsApp start as Relaxed, unless you've already chosen a style for any app.
- Spoken edits: say "delete all that, let's start again", "take out that last bit" or "change Monday to Tuesday" while dictating, in your own words. Vesper asks before changing anything: tap Fn for yes, Escape for no. On to start with; in Settings.
- "One point one" is written as 1.1 and "two point five percent" as 2.5%, by Vesper's own rules (no Apple Intelligence needed).
- A time never keeps a money sign: "to three thirty", with "pounds" later in the sentence, is no longer "£3:30".
- Letters said with full stops ("D. p. c.") are joined as "DPC".
- "Open brackets" (plural) opens a bracket when a closing one is said later.
- A new Dictionary window (in place of "Word list and snippets"): type a word and press Return to add it, with an optional "sounds like" box. The newest come first, words learnt from corrections can be undone there, and a word is deleted with the ✕ that shows on hover.
- Select a word or name in any app, then click the Vesper icon: "Add “Siobhan” to your dictionary".
- The Mac and the iPhone now use the same names and words. Each tone in the menu has its symbol and a line saying what it's for, and most of Settings has a short line in grey. Casual is gone, as it was too close to Low-key: apps set to Casual are Low-key now.
- On macOS 27 the set-up window says "Device Control and Data Access", as System Settings now calls Accessibility.

### Project
- Ready for TestFlight and the App Store: privacy manifests, a privacy policy ([PRIVACY.md](PRIVACY.md)) and `scripts/release-phone.sh`.
- Contributing guide and security policy.
- A "Download for Mac" button in the README that always gets the newest version (each release also has a plain Vesper.dmg).
- `scripts/release.sh` signs in to Apple with the App Store Connect API key, as the iPhone release does, when there is one.

## iPhone 1.0 (9 December 2026)

The first version on the App Store, free: the Vesper app and its keyboard.

- A new first run, built around the keyboard: add it, switch to it and practise with it, while Vesper downloads in the background from the first screen. There's no Skip in the corner any more; "Not now" sits under the button where you might want to stop, the practice has a cross to leave it, and Home shows "Finish setting up" until the keyboard works. "Walk me through it" in Settings runs it again, with a cross to close it at any point.
- Shorter, friendlier words on every screen and on the keyboard.
- The bars on the keyboard show every time you tap the mic: they sometimes didn't appear.
- "Keep the mic ready" in Settings: 10 minutes after your last dictation (as before), 1 hour, or until you turn it off, so the keyboard's mic opens the Vesper app less often.
- When Apple Intelligence can't tidy your writing, Home says why: the iPhone can't run it (older than an iPhone 15 Pro), it's turned off, iOS needs updating, or it's still downloading. "What works without it" lists what works on every iPhone. In Settings, the switches that need it are greyed out and say why.
- The keyboard now looks like the iPhone's own, in light and dark, with a big round sunset mic. It has an emoji page, and all the numbers and marks.
- Next-word suggestions: between words, the keyboard offers the three likeliest to come next. Nothing is learnt from what you type.
- Four tones for how your words are written, in place of the Aa switch: Polished, Relaxed (no full stop at the end), Low-key (small letters) and Bright (an exclamation mark). Choose one by name while you talk, or in the app.
- Vesper learns from your corrections: put a misheard word right and, if yours sounds like it, it goes in your dictionary by itself, with an Undo. For other words, the keyboard asks.
- Vesper listens for your dictionary's words by their sound, so unusual names come out right far more often. A 98 MB download, the first time; in Settings.
- Words said twice by accident are taken out ("to this, to this version").
- Hold the mic for more: type your last dictation again, tell Vesper what to write, or turn off the mic.
- A new look for the app, with Home, Dictionary, Tone and Settings along the bottom.
- Letters on the keyboard: shift, caps lock and a capital at the start of a sentence, with 123 for numbers and punctuation.
- Autocorrect and word suggestions on the keyboard, in UK or US English. Delete takes a correction back; "Autocorrect" in the app's Settings turns both off. Your dictionary and contacts' names are left alone, and nothing you type is kept.
- Smart keys: the letter likely to come next is easier to hit, without looking any bigger. Letters show above your finger, and you can slide to the right one before letting go.
- Swipe typing on the keyboard: slide a finger through a word's letters and lift. Other words it could have been show above the keys, and one delete takes it out.
- A smoother keyboard: keys respond faster and no longer stutter in quick typing.
- Parakeet Ultra, the Mac's speech model, on the iPhone too: fewer mistakes, for a 600 MB download.
- A listening view: while you talk, bars in sunset colours move with every sound you make, with the last few words you said below.
- Soft sounds as it starts and stops listening ("Sounds" in the app turns them off), and a tap you can feel as your words land.
- The Dynamic Island and Lock Screen show when Vesper's microphone is on and how long it's been listening, with a button to finish or turn it off.
- Statistics in the app: how many words you've dictated, how fast you talk and your day streak. Only the numbers are kept, on the iPhone.
- Long dictations finish sooner: the AI tidy-up works on each sentence while you're still talking, so there's only the last to wait for.
- The screen stays on while you dictate.
- The app and keyboard work on iPhones without Apple Intelligence (no AI tidy-up there).
- The "Tuning in" card no longer says the wait is only after an update: the first open takes a few minutes too. Once ready with the keyboard on, the app says the mic is ready in the keyboard, so it's clear when to go back.

## 0.1 (1 December 2026)

The first release.

- Double-tap Fn (or hold it) to dictate into any app, with speech turned into text on the Mac by NVIDIA's Parakeet models.
- Punctuation, capitals, numbers as digits, "um" and "er" taken out, UK or US English.
- An on-device AI tidy-up and Command Mode with Apple Intelligence (macOS 26 or later).
- A word list, snippets, spoken commands ("new line", "question mark"), a style for each app, and Type as I speak.
- Signed with a Developer ID and notarised by Apple.
