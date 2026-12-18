# Privacy

Vesper collects no data. There is no account, no analytics, no advertising and no tracking. This covers the Mac app, the iPhone app and the Vesper keyboard.

## Your voice

- Speech is turned into text on your own device, by a speech model that runs there.
- Audio is kept in memory while you dictate and is never sent anywhere.
- It is never saved, unless you turn on "Keep recordings for testing". Then the last 20 recordings are kept on that Mac or iPhone for 7 days (on the iPhone it turns itself off after 7 days).
- On the iPhone, a dictation that didn't turn into text (the speech model failed, or iOS stopped Vesper part way) is kept on the iPhone for up to a day, so you can tap Try again rather than say it again. It's deleted once it has worked, when you tap Delete, or after a day.

## Your text

- What you dictate goes where you are typing, and nowhere else.
- Recent dictations, your word list and your snippets are stored on your device only.
- Vesper counts how many words you've dictated, how fast, and how many days in a row. Only the numbers are kept, on your device only.
- The AI tidy-up and Command Mode use Apple Intelligence's model on the device. Nothing is sent to Apple, to Vesper's developer or to anyone else.
- To learn from your corrections, Vesper looks again at the text box you dictated into: on the Mac for up to two minutes and as the next dictation starts, and on the iPhone for up to five minutes. It keeps only the word it learns, in your word list on your device.
- On the Mac, "Learn names from Contacts" reads your contacts' names on the Mac, to add them to the word list. They stay on the Mac.

## The internet

Vesper uses the internet only to:

- download the speech models, once, from Hugging Face (as with any download, their servers see your IP address). One turns speech into text; a small second one listens for the words in your dictionary, and can be turned off in Settings; a third, for Hebrew, is downloaded only if you choose Hebrew;
- on the Mac, from version 0.2, check GitHub for a new version of Vesper about once a day. You can turn this off in Settings.

## The iPhone keyboard and Full Access

iOS doesn't let keyboards use the microphone, so the Vesper keyboard asks the Vesper app to listen. "Allow Full Access" lets the keyboard and the app share a few small files on the phone: the request to start or stop, the last few words as you say them, the finished text to type, any text you selected for Command Mode, the tone you chose, words the keyboard learns or that you tell it not to, how loud the microphone is (for the moving bars), and your word list and choices, for autocorrect. The last dictation's text stays there until the next one. The keyboard sends nothing online and doesn't keep what you type with its keys, apart from which emoji you used lately and how far off the middle of the keys your fingers tend to land (a few numbers, with no letters or words), on your phone only. To learn from your corrections, it holds the text box you dictated into in memory only, and forgets it when the keyboard closes. iOS gives keyboards the names in your contacts and your text replacements; Vesper uses them only so that autocorrect gets them right, and doesn't save them.

## Feedback

"Send feedback" (from iPhone 1.2 and Mac 0.3: in Settings on the iPhone, and in the menu on the Mac) opens a short Google Form in your web browser. Nothing reaches Vesper's maker unless you press Submit. On the iPhone the form opens empty. On the Mac its details box is already filled in with Vesper's version, your system's version and your Mac's model, whether Apple Intelligence can be used, and a few of Vesper's settings. Nothing you've typed or said is in it, and you can delete any of it. The details are part of the form's web address, so Google's servers see them when the form opens. Your email address is asked for only if you'd like a reply, and you needn't give it. The form is run by Google, so what you send it is also covered by [Google's privacy policy](https://policies.google.com/privacy).

## Logs

Vesper keeps a log on the device of timings and what it did, such as "typed 84 characters", to help find problems. It never holds your words or the keys you type, and it stays on your device unless you choose to send it.

## Questions

Use "Send feedback" in Vesper, or open an issue at [github.com/JudeLewis/vesper/issues](https://github.com/JudeLewis/vesper/issues).

Last updated 17 December 2026.
