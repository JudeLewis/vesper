# Vesper: what it does

Vesper is a menu bar app. It has no window; everything happens through the Fn key, a small pill at the bottom of the screen, and the menu under its icon. On iPhone it is an app and a keyboard (section 9).

## 1. The idea

Talk instead of typing, in any app. Double-tap Fn, speak, double-tap Fn again, and your words appear where the cursor is: tidied, in UK or US English as you choose (or in any of 25 other languages, Hebrew among them, several in one go if you like, 4.14), with your own names spelt right. It runs on the Mac, so it is free, private and works offline.

## 2. Starting and stopping

### 2.1 Double tap Fn

- A tap is a press and release of Fn (the 🌐 key) lasting under 0.35 seconds.
- Two taps make a double tap when the second press comes within 0.4 seconds of the first release.
- Any other key or modifier pressed during or between the taps cancels it, so Fn used with another key (Fn+arrow, Fn+F5) never starts dictation. The 🌐 key's own extra key press (code 179) doesn't count as another key.
- A third quick tap does not count twice: after a double tap, two fresh taps are needed.

### 2.2 On and off

- Double tap when idle: start listening. The pill shows bars that move with your voice.
- Double tap while listening: stop, write the text and paste it.
- Double tap while writing: ignored until the text lands.
- Escape while listening: throw the recording away. The pill says "Cancelled". The Escape key still reaches the app in front.
- Start and Stop are also in the menu.
- If a recording can't be turned into text, it is kept in memory and the menu offers "Try the last recording again".

### 2.3 Sounds

A quiet "Tink" when listening starts and "Pop" when it stops, and a "Ping" when Vesper has a question (4.13). Can be turned off in the menu.

### 2.4 Longest recording

A recording stops by itself after 15 minutes and is written out as usual.

### 2.5 Hold Fn to talk

- As well as double tap: hold Fn on its own for half a second and Vesper starts listening; let go and the text is written.
- Pressing any other key while holding (Fn+arrow, Fn+F5) throws the recording away, so Fn still works as a modifier.
- A hold while a double-tap dictation is running does nothing; double tap again to finish that one.
- "Hold Fn to talk" in the menu, ticked to start with.

### 2.6 Music down while listening

- While Vesper listens, the Mac's volume drops to a quarter, then goes back once listening stops (or is cancelled).
- If you change the volume while it's down, Vesper leaves your new setting alone. If the sound moves to other speakers or AirPods mid-dictation, the first ones are still put back.
- If Vesper quits or crashes while the volume is down, it puts it back (straight away on quitting, otherwise next time it opens).
- The Tink plays before the volume drops and the Pop after it comes back.
- "Turn music down while listening" in the menu, ticked to start with. Mac only: iOS doesn't let Vesper change other apps' sound.

### 2.7 Command Mode

- Hold Fn and Control together (either first, within half a second of each other) for half a second, say what you want, let go. Control pressed later, during an ordinary Fn hold, throws that dictation away (2.5). Needs Apple Intelligence, which runs on the Mac, free and offline. On iPhone: the keyboard's ✨ button (9.7).
- With text selected: it is rewritten as asked ("make this friendlier", "turn this into bullet points", "shorter") and the new text replaces it.
- With nothing selected: Vesper writes what you asked for ("write a polite no thanks") where the cursor is.
- With nothing selected, an instruction about "that", "it" or "this" ("make that more formal", "translate it into French", "shorten this") rewrites your last dictation, if the cursor is still straight after it: it's taken out and the new version goes in its place. An instruction that starts with write, draft, compose, create, suggest, reply, generate, give, tell or list always writes new text ("draft a reply about it"). If the cursor has moved, it writes new text as before. Mac only.
- The pill shows the bars while listening, then "Thinking". The reply gets British spelling and the word list; it is added to Recent.
- Escape or another key while holding throws it away. If Apple Intelligence is off, the pill says how to turn it on. Too much text, a request the model won't do, or no answer within 20 seconds gets a short message instead. If the instruction itself couldn't be heard, the pill says to try again (it isn't kept for "Try the last recording again").
- Replies are asked to be short and plain. Short placeholder lines the model adds anyway ("Dear [Name],", "[Your Name]") are taken out.
- New text written where nothing was selected gets a space after it, like a dictation. British spelling in the reply only in UK English (4.1).
- The selected text is read after the keys are let go, through Accessibility (giving a busy app a quarter of a second); apps that don't share it get a quick Command-C, waiting up to half a second, with the clipboard put back if it changed. An app that says nothing is selected is believed.
- "Command Mode: hold Fn and Control" in Settings, ticked to start with.

### 2.8 Paste again

- Control-Command-V pastes the last dictation again, wherever the cursor is now, for when it landed in the wrong place. Also "Paste last dictation again" in the menu.
- Vesper keeps that shortcut for itself; the app in front doesn't see it. It waits for the keys to be let go before pasting.
- On iPhone: the keyboard's "again" key (9.4).

### 2.11 Undo the last dictation

- Control-Command-Z takes out the last dictation, if the cursor is still straight after it (Mac only). Vesper reads the text before the cursor to check, then deletes it, including the space it added. Also "Undo last dictation" in the menu.
- If you've typed or clicked somewhere since, or the app doesn't say what's before the cursor, nothing is deleted and the pill says "Can't undo here: the cursor has moved."
- Only the last one: a second press does nothing until you dictate again. Vesper keeps the shortcut for itself.
- To put words right instead of taking it all out: Control-Command-E, Fix last dictation (4.2).

### 2.9 Type as I speak

- "Type as I speak (turns AI tidy-up off)" in Settings, unticked to start with (from 17 Nov 2026; ticked before). Ticking it unticks AI tidy-up (4.11), which needs the whole dictation. The words appear where the cursor is while you talk, a second or two behind you, instead of all at once at the end. For double tap and hold Fn; Command Mode still answers at the end.
- About once a second Vesper reads the whole recording so far again with the same speech model, so what's typed is as accurate as reading it all at the end. A new word is typed once two readings in a row agree on it (if none agree for 8 seconds, the ones said more than 2 seconds ago are typed anyway). When a later reading is better, Vesper corrects what it has typed: it deletes back to the first difference and types the rest again.
- Punctuation on the very last word isn't typed until more is said: the model guesses a full stop at any pause. It appears with the next word, or when you stop.
- Only the last 250 characters or so are ever corrected; older words stay as they are. A comma, once typed, stays until the last reading (which can change the last 250 characters or so), as commas come and go between readings.
- If you click or press a key while listening, or another app comes to the front, the cursor may have moved, so nothing typed so far is deleted or corrected from then on. New words still appear at the cursor. If a change would need something already typed to be deleted, typing stops and the whole dictation is copied.
- Everything in 4 still happens to what's typed: British spelling, the word list, snippets, "new line", spoken punctuation, the tone. When a later word changes how the end should look (a snippet, a two-word fix, "question mark", a tone's full stop), Vesper deletes the last few characters and types them again.
- When you stop, the whole recording is read once more, what's typed is made to match (the last 250 characters or so), a space goes after it, and "press enter" presses Return.
- With Hebrew ticked among other languages (4.14), sentences Ultra isn't sure of aren't typed while you talk: Hebrew's model writes them once you stop, and they're typed then.
- The "no wait, I mean" fix (4.8) and spoken edits (4.13) aren't used while this is on: those words are already typed.
- Escape stops listening and leaves what's already typed. The pill says "Stopped. What's typed stays." (or "Cancelled" if nothing was typed yet).
- Vesper types with key presses rather than the clipboard. Text with a line break in it is pasted instead, since a typed line break would send a message; the clipboard is put back once, at the end. While Fn is held (Hold Fn to talk), a correction that needs deleting waits until Fn is let go, since Fn and Delete deletes forwards, and so does what comes after it.
- If it would ever need to delete more than 300 characters (the cursor was moved, say), it stops typing: the whole dictation is copied and the pill says "Typing stopped part way. The whole dictation is copied."
- If the last reading fails twice, the pill says "Couldn't write the last few words."
- Needs the speech model ready and Accessibility; otherwise the dictation is pasted at the end as before. Words go wherever the cursor is, so don't click elsewhere while talking.

### 2.10 Pause

- While listening after a double tap, a single tap of Fn pauses: the pill says "Paused. Tap Fn to carry on." Nothing said while paused is kept, not even for the model to hear, so you can talk to someone in the room. Another single tap carries on.
- A tap counts as single once the double-tap gap (0.4 seconds) has passed without a second tap, so a pause takes just under half a second to show. A double tap still stops, paused or not.
- A tap straight after the double tap that started listening (a bounce, a third tap) doesn't pause.
- While paused, the menu bar icon is a pause sign and the menu says "Paused. Tap Fn to carry on, double-tap to finish."
- Not during Hold Fn to talk (just let go) or Command Mode. Escape still throws the recording away.

## 3. Speech to text

### 3.1 The models

- Runs on the Mac with NVIDIA's Parakeet model, in the Bark 3.0 versions made by Conway Research. Bark 3.0 and Bark 3.0 Clean hear only English; Ultra hears 24 other languages too, and Hebrew has a model of its own (4.14).
- Settings, Speech model, one of three:
  - "Tidy (drops um and er)": Bark 3.0 Clean (the one to start with until 30 Nov 2026), which leaves out fillers, false starts and repeated words.
  - "Ultra (fewer mistakes, 600 MB download)", the one to start with since 30 Nov 2026: Parakeet Ultra, made by Moondream. In FluidAudio's published tests it gets fewer words wrong (3.81% against 4.66%), but it keeps "um", so Vesper takes out "um", "uh", "erm" and "er" itself, with the commas around them ("So, um, I think" to "So I think"). "Ah" and "hmm" stay, as they're often meant. It keeps words said twice too, so Vesper takes out the ones that are clearly slips (8 Dec 2026): "compare it to this, to this version" becomes "compare it to this version", and "the the" becomes "the". "Very, very", "I know, I know" and "she had had enough" stay. Other false starts are left to the AI tidy-up (4.11).
  - "Word for word": Bark 3.0, everything as said.
- Each model downloads once (about 400 to 600 MB) to ~/Library/Application Support/FluidAudio/Models. A model that isn't downloaded yet can't be chosen with under 11 GB free; the pill says to free up space first (below 10 GB, macOS removes Apple Intelligence's model).

### 3.2 Getting ready

- The model loads when Vesper opens. The menu shows "Tuning in. A few minutes the first time." until it's ready (no percentage: 7.5 says why).
- If you dictate before it's ready, the pill says "Tuning in" and the text appears once it is.
- If loading fails (no internet on the first run), the menu says so and offers "Try loading the speech model again".
- Once the model is downloaded it's loaded from the Mac's own files. A load that fails is tried once more after 5 seconds, and only that try checks the files and downloads any that won't load, so one bad moment never downloads the model again (19 Dec 2026).

### 3.3 The microphone

- "Microphone" in the menu: Automatic, or one of the Mac's microphones (each with a tick).
- Automatic uses the Mac's own default input. Only if that is the built-in microphone and the lid is shut does it use another one, since the built-in one only hears the keyboard. Software microphones (from Zoom, Teams, BlackHole) are never picked automatically, only by hand.
- A chosen microphone that isn't plugged in, or won't start, falls back to Automatic for that dictation.

### 3.4 Whisper mode

- "Whisper mode" in Settings: Automatic to start with, Always or Off (on iPhone, in the Vesper app's Settings). A recording made louder has its quiet parts made up to 20 times louder before the model hears them.
- Tested 2 Nov 2026 with the Mac's whispering voice at 2% volume: without it "book" was heard as "put"; with it, every word was right. Normal and merely quiet speech came out the same either way, so it isn't used unless you whisper (boosting silence can turn hiss into words).
- **Automatic** (14 Dec 2026): Vesper notices a whisper by itself, as you talk, and makes that recording louder. A voice hums (the vocal cords buzz 70 to 300 times a second, so the sound repeats at that pitch) and a whisper is breath alone, so it doesn't. Of the sound that rises well above the room's own (12 dB over its quietest tenth), once there's 1.2 seconds of it: 20% or less humming is a whisper, and it's a voice again only above 35%, so it doesn't flicker. A quiet room, hiss or a fan is never taken for a whisper, as none of it rises above the room. Rumble below a voice's pitch is filtered out first. Checked on 20 real dictations (every one 41% to 70% humming once judged, never a whisper) and the Mac's whispering voice (0%); `Vesper --whispering file.wav` shows the workings, and check-speech.sh checks both.
- On the Mac, while it's heard as a whisper, the pill shows "Whispering" after the bars. The pill can't be clicked; Off in the menu does the same there.
- **Always** makes every recording louder, as the switch before 14 Dec 2026 did (that switch on carries over as Always; off becomes Automatic). **Off** never does (on the iPhone, unless you tap Whisper).
- **On the iPhone, Whisper is on or off for the whole keyboard session** (17 Dec 2026), until the mic goes off (9.3), not for one dictation. The keyboard's Whisper button, at the top while you talk (9.2), shows which, and tapping it turns Whisper on or off for the rest of the session; tapped off, Automatic doesn't turn it back on in that session. The setting says how each session starts:
  - Automatic: off, listening out for a whisper. Once it hears one, Whisper turns on for the rest of the session: the button fills in by itself, with a light tap you feel and "Heard you whisper" in small type under it for 2 seconds. A whisper heard only at ✓ makes that dictation louder too, and the button is filled in from the next one.
  - Always: on from the start. Off: never on by itself, but the button still works by hand. Under Off, the iPhone's Settings says "Only when you tap Whisper on the keyboard" (the Mac keeps "Never made louder").
  - Choosing again in Settings starts it afresh. The first run's practice whisper (9.5) is made louder whatever the setting, unless the button's tapped off.
- The start sound, heard by the microphone, is far louder than a whisper and hums. So when it plays, the first second of the recording is left out when judging a whisper and, on Automatic, how loud to make it; its samples are made louder too, but no further than full scale. Always judges the whole recording, as it did before Automatic: set from the rest, a voice that starts loud would be clipped. On the iPhone the start sound doesn't play once Whisper's on (9.2), so the first second is left out only when it did: on Automatic, or when Whisper is tapped on part way through.

### 3.5 Keeping recordings for testing

- "Keep recordings for testing (7 days)" in Settings, off to start with (added 18 Nov 2026). While it's on, each dictation's recording is saved on the Mac in ~/Library/Application Support/Vesper/Recordings, with what the speech model heard, so changes (such as which speech model is best) can be checked against your real voice with `./scripts/check-recordings.sh`.
- Only the newest 20 are kept, none older than 7 days. Not Command Mode instructions. Unticking it deletes them all.
- They never leave the Mac and aren't in the repo. The folder is kept out of Time Machine backups.
- **On the iPhone** (17 Dec 2026): "Keep recordings for testing" in the app's Settings, with "For 7 days, then it turns itself off. On this iPhone only" under it, off to start with. It turns itself off 7 days after it was turned on, so it can't be left on by mistake. The same newest 20, none older than 7 days, saved in the shared folder (Library/Murmur/Recordings) and kept out of iCloud backups. Turning it off by hand deletes them all; once it has turned itself off, each one still goes after its 7 days. A Mac can copy them off a test build's iPhone with devicectl.

## 4. The text that's pasted

### 4.1 UK or US English

Settings, Language: "English (UK)" (colour, 30 November 2026) or "English (US)" (color, November 30, 2026), above the other languages (4.14) (added 30 Nov 2026 as "English", with only these two; before that, a "British spelling" tick, which carries over). On iPhone, Languages in the Vesper app's Settings. A new copy starts on US English when the Mac's or iPhone's region is the United States, its territories or the Philippines, and UK English everywhere else; the choice is saved the first time Vesper opens. A copy that was in use before the choice existed stays on UK English, so existing copies didn't change.

- UK English: American spellings become British ones from a fixed list (colour, favourite, realise, centre, travelled, grey, defence). Words spelt the same either way, or that change with meaning (program, license, practice, meter), are left alone. Capitals are kept ("Color" to "Colour"). "Pounds" is money unless it's clearly a weight (4.3). Snippet dates "18 November 2026" and times "14:05" (4.5). The AI tidy-up uses no Oxford comma and writes "21 March" (4.11).
- US English: the spelling is left as the speech model writes it, which is American. "Period" is a full stop too (4.6). "Pounds" is money only after a word about paying, such as cost, paid, price or spent: "it cost twenty pounds" gives "£20", "it weighed twenty pounds" stays (4.3). Snippet dates "November 18, 2026" and times "2:05 PM". The AI tidy-up writes American English, "March 21" and "$50", and Command Mode American spelling.
- Both: "dollars" becomes "$" ("fifty dollars" to "$50").
- Names from Contacts (4.2) are said with the Mac's British voice (Daniel) in UK English and its American voice (Samantha) in US English.

### 4.2 Word list

- The word list is called your dictionary on screen. On the Mac, "Dictionary…" in the menu opens its window (on iPhone, the app's Dictionary page, 9.1). Each entry has "Write it as" and, optionally, "When it hears". Leaving "Write it as" empty removes that word ("basically ->" in the file). Entries starting with # or containing an arrow can't be saved, since the file couldn't read them back. Tap or click an entry to change or delete it; on iPhone, add with the + button.
- **The Mac's window** (9 Dec 2026): a sunset across the top with "Your dictionary", how many words there are, and Words or Snippets. Under it, a word is added in one line: "Word or name", "Sounds like (optional)" (what Vesper hears when it gets it wrong) and Add, or Return in either box. The line underneath says "Added “Siobhan”.", or that it's there already. The newest come first, each with "when it hears …" if it has one; over five, a search box. Hovering over one shows ✕ to delete it; right-click for Change or Delete. A word learnt from a correction in the last hour says "Learnt from a correction", with Undo (as the menu's Undo learning). Snippets have the same add line ("When you say" and "Write"); longer text is changed by clicking a snippet.
- **A word selected in any app** (Mac, 9 Dec 2026): with a word or name selected (up to four words, one line), Vesper's menu has "Add “Siobhan” to your dictionary" above "Dictionary…", or "“Siobhan” is in your dictionary", greyed, if it's there already. Quotes, brackets and punctuation around it are left off. Clicking it adds the word and the pill says "Added “Siobhan” to your dictionary.". The selection is read only as the menu opens, through Accessibility (never by copying), and never kept.
- "Add a fix from a recent dictation": pick a recent dictation, correct it, and Vesper suggests entries from the words you changed (up to four words each). A change in capitals only becomes "always write it like this". Tick the ones to add.
- Behind the window it is still words.txt in ~/Library/Application Support/Vesper: each line a word or name to always spell exactly as typed ("Clocked In"), or a fix in the form `heard -> written` ("wisper flow -> Wispr Flow"). Lines starting with # are notes; saving from the window rewrites the file without old notes. A new word list starts empty, with the two kinds shown as notes.
- Matching ignores capitals, only matches whole words, and a space in the list also matches a hyphen ("clocked-in").
- Longer entries go first. The word list goes after British spelling, so its entries always win. An entry all in small letters still gets a capital at the start of a sentence ("payslip" to "Payslip").
- Changes work from the next dictation.
- **Listening for its words** (8 Dec 2026). After each dictation a second, small speech model listens to the recording again, only for the words in the list, and puts right the ones it hears: "shove on" becomes "Siobhan", without anyone having written down how it's misheard.
  - It changes a word only to one it sounds like, and never anything around it. Short words, ordinary words, and words with digits in them aren't listened for.
  - Every word added makes it a little more likely that something which sounds just the same is changed ("Vespa", with "Vesper" in the list).
  - On to start with: "Listen for your dictionary words (98 MB download)" in the Mac's Settings menu, and "Listen for your dictionary words" in the iPhone app's Settings. The small model downloads once there's a word to listen for; until then, dictations are as they were. Not while the iPhone's keyboard listens by itself (9.8), which hasn't the memory.
- **Learning from your corrections** (8 Dec 2026; before that, every fix was only offered). Put a dictated word right and, if your word sounds like the one Vesper wrote, it's a mishearing: Vesper learns it by itself, says so, and can undo it. If it doesn't sound like it, Vesper asks.
  - A real word counts too, so "Whisper" to "Vesper" is learnt. A common word (about 24,000 of them) put in place of another is taken as a change of mind, and nothing is learnt.
  - After a mishearing that isn't a word ("Shavon"), the fix is made every time from then on. If what was heard is made of real words ("shove on"), only the spelling is added, as changing those words every time would spoil them. Vesper then listens for it (above).
  - More than two changes that don't sound alike count as rewriting, and aren't asked about. A word only added or taken out never is. If a learnt word is changed again, the new one takes its place.
  - **On the Mac**, Vesper reads the box a dictation went into every few seconds for 30 seconds, then at 45, 60, 90 and 120, and as the next dictation starts. A learnt word shows on the pill: "Learnt “Vesper”. To undo it, click the Vesper icon in the menu bar." The menu has "Undo learning “Vesper”" at the top for an hour, for up to three words. Other fixes are offered: "Spotted a fix: Shavon → Siobhan. Add it from the menu.", with "Add to your dictionary" in the menu until the next offer.
  - **On the iPhone's keyboard**, the bar says "Learnt “Vesper”", with Undo, or asks "Add “Siobhan” to your dictionary?", with Add, for 8 seconds; ✕ puts either away. It also asks when autocorrect changed a word and you changed it back or kept yours. ✕ on a question means it's never asked again, and Undo that the word is never learnt again.
  - The keyboard looks 2 seconds after the last change (5, for the word the cursor is at), when the message is sent, and as the keyboard closes. It watches the last five dictations for 5 minutes each. Closing the keyboard and opening it again is fine: it carries on with the last one.
  - The app puts the keyboard's words in the dictionary the next time it's used, and says "New: learnt from your fix" beside them. Only the words you changed are compared, and they're never logged.
- **Fix last dictation** (Mac, 10 Dec 2026): Control-Command-E, or "Fix last dictation…" in the menu, opens a small window, "Put right any words Vesper got wrong", with the last dictation's words and the cursor at the end. Put them right and press Return (or Fix); Escape or Cancel leaves everything as it was.
  - It works in any app, as nothing has to be read back from the app. That matters most where Vesper can't see your edits: some apps don't share their text boxes with the Mac's accessibility features.
  - Every change is taken as a fix. A word that sounds like what was heard is learnt, as above, and so is one that doesn't if it's unusual (not one of the 24,000 common words, or rare among them, like "vesper"). A common word put in place of another ("Thursday" to "Friday") isn't learnt, as the fix would change every one. More than four changes count as a rewrite, and nothing is learnt. Learnt words can be undone from the menu, as above.
  - Back in the app, the dictation is swapped for the fixed words if the cursor is still straight after it. Vesper checks by reading the text before the cursor, as Undo does (2.11); where the app doesn't say, only if nothing has been typed or clicked since the dictation went in. Otherwise the fixed words are copied.
  - The pill says "Fixed.", with any words learnt: "Fixed. Learnt “Siobhan” for next time." If copied: "Copied the fixed text: select the old words and press ⌘V." The fixed text goes in Recent and becomes the last dictation, to paste again, undo or fix again.
  - With nothing dictated yet: "Nothing to fix yet." Double-tapping Fn while the window is open dictates into it.
- **Names from Contacts** (Mac, "Learn names from Contacts…" in the menu): Vesper asks to see your contacts, says each first and last name with the Mac's voice, and listens to it with the speech model. A name it writes differently ("Shavon" for Siobhan) becomes a fix, unless what it heard is an ordinary English word or another contact's name. Names it already gets right need nothing. It runs on the Mac and nothing is sent anywhere; the pill says how many were added, and they're in the word list to check or delete.

### 4.3 Tidying

- Extra spaces and line breaks are squeezed to single spaces.
- A recording of silence (nothing, or only punctuation) pastes nothing; the pill says "Didn't catch that. Try again?"
- The first letter becomes a capital, unless the first word already has a capital inside it (iPhone).
- A full stop that can't be real goes: one before a small letter ("I haven't. worked"), or after a word no sentence ends on: a, an, the, and, but, or, my, your, our, their ("the. Whole" becomes "the whole"). Abbreviations and initials stay (e.g., a.m., Mr., U.S.), as do full stops before a spoken command.
- Letters the model wrote one at a time are joined: "the N H S" becomes "the NHS". A last "I" is left as the word I ("the N H S I think", "Plan B I think"), and so is a first "I" before two or more letters. Letters next to a hyphen are left alone ("A T-shirt"). Letters written with full stops are joined too, in capitals: "a new D. p. c. is installed" becomes "a new DPC is installed", and at the end "made in the U. S. A." becomes "made in the USA.". Before a word with a capital they're initials and stay ("J. R. R. Tolkien"), as do "e. g." and anything starting with a small letter ("7 p. m."). This happens after the word list, so an entry for the letters as heard can say what they should be ("a g p -> a GP").
- Two marks side by side become one: "issues., and" becomes "issues, and"; "ums.." becomes "ums."; "done?." becomes "done?". An ellipsis and an abbreviation's own full stop ("etc.,") stay.
- Numbers, by fixed rules, the same every time, with or without the AI tidy-up (added 18 Nov 2026), in a British style, with the differences for US English in 4.1:
  - Money and percentages: "twenty pounds" to "£20", "a hundred pounds" to "£100", "fifty pence" to "50p", "fifteen per cent" (or "15 per cent") to "15%", "fifty dollars" to "$50", "a twenty dollar bill" to "a $20 bill" (added 30 Nov 2026). Not a weight: "five pounds of flour", "I've lost ten pounds", "I lost 20 pounds" and "it weighs about ten pounds" stay ("spent about twelve thousand pounds" is £12,000), and "pound" on its own ("a twelve pound turkey", "a five pound note") is left as said, as it can be either. In US English "pounds" is money only after a word about paying (cost, paid, price, spent, for and the like), so "the baby is twelve pounds" stays.
  - Years from 1900 to 2099 after "in", "since", "from", a month or a season: "June twenty twenty-six" to "June 2026", "in nineteen ninety-eight" to "in 1998".
  - Times after "at", "from", "until", "by", "before", "after", "around" or "between": "at seven forty-five" to "at 7:45", "from eleven thirty" to "from 11:30"; "seven pm" to "7 pm", and "at seven am" to "at 7 am" (not the verb: "which one am I" stays). A time never carries a money sign: "to £3:30" becomes "to 3:30" (added 1 Dec 2026; the speech model can write "three thirty" as "£3.30" when pounds come later in the sentence, and the AI tidy-up made that "£3:30"). "£3.30" on its own stays, as it could be money.
  - A number, "point", then digits (added 1 Dec 2026, after "one point one" came out as words on an iPhone without Apple Intelligence): "version one point one" to "version 1.1", "two point five million" to "2.5 million", "zero point seven five" to "0.75", "two point five percent" to "2.5%". "At one point", "my one point" and "the first point" stay as said.
  - Anything over ten: "thirty two" to "32", "two thousand five hundred" to "2,500", "twenty first" to "21st", "twenty second" to "22nd".
  - One to ten stay as words ("two options", "ten minutes"), as do "a hundred times", "one in a million", "twenty twenty vision", "half three", "quarter past seven" and ranges like "between eleven and twelve". Numbers that need the sentence's sense ("after six" meaning 6 o'clock) are left to the AI tidy-up (4.11).
- A space is added after each dictation so the next one doesn't run on.

### 4.4 Pasting

- With "press enter" at the end (4.6), Return is pressed 0.15 seconds after the paste, and no space is added.

- The text goes on the clipboard and Vesper presses Command-V. It goes on as a promise, as Handy does (added 30 Nov 2026): macOS asks Vesper for the text when the app pastes, so Vesper knows when it has been taken. What was on the clipboard before goes back 0.1 seconds after that, but never sooner than 0.6 seconds after the paste (a clipboard history app may read it first), and after 5 seconds if nothing took it. Not at all if something new was copied in the meantime. Before, it always went back after 0.6 seconds, so a slow app could paste the old clipboard instead. A dictation, Command Mode or Type as I speak started while an earlier paste is still waiting puts back the same old clipboard, not Vesper's earlier text, and quitting Vesper puts it back at once.
- The text is marked so clipboard managers don't keep it, and as for this Mac only (11 Dec 2026), so Universal Clipboard doesn't send it to the iPhone or iPad. The same goes for a dictation left on the clipboard because it couldn't be pasted. Text copied from Recent is copied as usual. So pasting into an iPad through Universal Control may paste the iPad's own clipboard instead.
- A password isn't put back (11 Dec 2026). Password managers mark what they copy, and clear it after a while; put back by Vesper, it would stay on the clipboard for good. So when the old clipboard was a password, the clipboard is left empty instead, as the password manager would have left it.
- Without Accessibility, the text is left on the clipboard and the pill says "Copied. Press ⌘V to paste."

### 4.5 Snippets

- Say a short phrase and Vesper writes saved text instead: "my email" becomes your email address. Set them up in the Snippets tab of the Dictionary window (iPhone: the app's Dictionary page), with "When you say" and "Write".
- If the whole dictation is the phrase, only the saved text is written, exactly as saved (no capital added, no full stop, line breaks kept).
- Said inside a sentence, the phrase is swapped for the text (whole words, capitals and either kind of apostrophe ignored): "Send it to my email, please." All phrases are found first and then swapped, so one snippet's text is never changed by another.
- Phrases get British spelling, the word list, addresses and numbers too before matching, so "my favorite color" still matches and "eleven plus notes" matches "11 plus notes".
- Snippets come last, after British spelling, the word list and the tone, so their text is never changed.
- Saved text can fill itself in (added 18 Nov 2026): {date} writes today's date ("18 November 2026"), {day} the day ("Wednesday"), {time} the time ("14:05"), {tomorrow} tomorrow's date and {year} the year. So a snippet "today's date" with "{date}" writes the date. In US English (4.1), {date} is "November 18, 2026" and {time} "2:05 PM".

### 4.6 Spoken commands

- Say "question mark", "exclamation mark" (or "exclamation point"), "full stop", "comma", "colon", "semicolon", or "ellipsis" or "dot dot dot" to get ? ! . , : ; or ... (the speech model throws away repeated words, so "dot dot dot" can get lost; "ellipsis" is safer). In a British voice the speech model sometimes writes "comma" as "Commer" (10 Dec 2026); that's a comma too when the model put a mark after it or it ends the dictation, so "an old Commer van" stays. "Coma", "karma" and "Kama" are real words or names, so they stay. Any punctuation the model guessed around those words goes, and the next word gets a capital after ? ! or . Two in a row are both kept ("?!").
- In US English (4.1), "period" is a full stop too (added 30 Nov 2026), but only where a sentence ends: at the end of the dictation, before a full stop, question mark or exclamation mark the speech model guessed, before a closing bracket or quote, or before "new line", "new paragraph" or "scratch that". After a word that makes it the word ("a difficult period", "the trial period ends", "a fun period") it stays. In UK English it's always the word.
- Words about punctuation stay as said: after a, an, the, my, your, our, their, its, big, huge, massive, giant, Oxford, serial, inverted or double ("a question mark over it"), or before cancer, splice, separated, key or button ("colon cancer"). "Do you like this question mark" means the symbol.
- Brackets, quotes and slashes: "open bracket" and "close bracket" (or "closed bracket", "end bracket", "open paren", "open parenthesis") give ( and ); "open square bracket" and "close square bracket" give [ and ]; "open quote" and "close quote" (or "end quote", "unquote", "open speech marks", or "quote ... unquote") give “ and ”; "forward slash" gives /. Opening marks join the word after, closing marks join the word before, and a slash joins both ("and/or"). Commas and full stops the model guessed around them go; punctuation after a closing mark stays ("(if that works)."). After a, an, the, my, your, our, their, its, this or that they're being talked about and stay as said ("you missed a close bracket"), as does "quote unquote" with nothing between. Closing marks can be plural ("close brackets", "closed brackets"). "Open brackets" opens only when a closing bracket is said later in the same dictation, so "keep open brackets for now" stays as said, while "setting. Open brackets, see specification, close bracket." gives "setting (see specification).". Punctuation you say next to them is kept: "open bracket page two full stop close bracket" gives "(page two.)". A "?", "!" or "." the speech model guessed just before "open bracket" moves to after the closing bracket, and a small word it gave a capital inside loses it: "free tonight? Open bracket. After six. Close bracket." gives "free tonight (after six)?". Not when the brackets hold a whole sentence, and not after "etc." and the like.
- Email and web addresses: "sam at gmail dot com" gives "sam@gmail.com" and "bbc dot co dot uk" gives "bbc.co.uk", in small letters. Only with a known ending (com, co.uk, org, net, io, uk and a few more). An email needs a mail provider (Gmail, Outlook, iCloud, Yahoo, Proton and so on) or the word "email" or "address" just before it, so "have a look at bbc dot co dot uk" is a website. "Me", "us", "home", "the" and the like are never the name ("send it to me at gmail dot com" stays "me at gmail.com"; "the dot com boom" stays).
- Lists (added 18 Nov 2026): start each point with "one", "two", "three" (or "first", "second", "third", "firstly", "number one") and they become a numbered list, one point a line: "My plan: one, buy milk. Two, call Sam." gives "My plan:", then "1. Buy milk." and "2. Call Sam." on lines of their own. A comma before the first point becomes a colon. The points must start at one and go up in order, each at the start of the dictation or after punctuation, with words in each, so "One of them is red" and "one, two, three, go" stay as said. The last point ends with its sentence; anything after it starts a new line. The speech model sometimes hears "four" as "for", so "For," or "For." straight after a third point is the fourth; "For the weekend" stays as said.
- Emoji by name (added 18 Nov 2026): say the name and then "emoji": "thumbs up emoji" gives 👍, "heart emoji" ❤️, "laughing emoji" 😂, "party emoji" 🎉, "fire emoji" 🔥. Since 11 Dec 2026 every emoji's Unicode name works too ("face with tears of joy emoji", "four leaf clover emoji", "United Kingdom flag emoji"; about 2,100 names), and "face" can be added or left off ("laughing face emoji" gives 😂). Without the word "emoji" the words stay ("give it a thumbs up"), and so does "emoji" with no name before it ("I sent the wrong emoji").
- "Literal" (added 18 Nov 2026): say "literal" before a command to write it as words: "literal comma" writes "comma", "literal new line" writes "new line", "literal thumbs up emoji" writes "thumbs up emoji". Only before a command, so "a literal translation" stays as said. In US English "literal period" writes "period".
- "New line" starts a new line and "new paragraph" leaves a blank line. Punctuation the model put after the command goes, and the next word gets a capital (not iPhone or eBay).
- Only at the edge of a phrase: with punctuation, or the start or end of the dictation, on one side ("Hello. New line. How are you?"). "A new line of shoes" is written as said. Pausing slightly before and after the command helps the model add that punctuation.
- "Press enter" (or "press return") at the very end of a dictation is not written: Vesper presses Return after the text, to send a message. Said on its own, it just presses Return. On iPhone it types a Return, which sends in apps where Return sends.
- Only the whole words count: "new lines" or "press enter to continue" are written as said.
- "Scratch that" takes out the sentence before it (back to the last full stop, question mark or line break), or in the middle of a sentence the part you changed (below): "Let's meet at three. Scratch that. Let's meet at four." becomes "Let's meet at four." It must stand on its own between punctuation, so "I need to scratch that itch" is written as said. The model sometimes writes a correction with no punctuation at all; then it counts only if the words after it start the sentence again ("Send it to tom no scratch that send it to Sarah" becomes "Send it to Sarah"). The same goes when there's punctuation after it but none before ("speaking to Alex about scratch that. I've just been speaking to...") or the model splits it ("Scratch. That"), both seen 10 Dec 2026. With a mark after it but not before, it's taken as the verb after words like "to", "can" or "I" ("I'm going to scratch that. I'm going to paint it." stays), and never before a question mark. Words said just before it go with it (17 Dec 2026): no, oh, oops, whoops, sorry, wait, hang on, hold on, actually, okay, right, well, yeah and sounds like um, er and hmm. So "Friday. No, scratch that. Monday." and "Friday. Oh no! Scratch that. Monday." become "Monday.", and "No scratch that" counts without a comma when there's a mark on both sides. "No." after a question is the answer being changed: "Are you coming? No. Scratch that. Yes." becomes "Are you coming? Yes." After it, "no" goes too when a comma joins it ("Scratch that, no, Monday.") or it starts the next sentence with a comma ("Scratch that. No, I'll call tonight."); "Scratch that. No one came." and "Scratch that. Sorry, I can't come." keep theirs. "There was no scratch that I could see" stays. A question before it goes too. After "literal" it's written as said. As a sentence of its own it's done before the AI's fix (4.8), which sometimes took out only "No, scratch that." and kept the sentence before, or kept "No." In the middle of a sentence ("The deadline is Friday, no, scratch that, Monday") the AI goes first, as it keeps the rest of the sentence ("The deadline is Monday."), and the rule after it catches what the AI leaves. When the rule does it, in the middle of a sentence less goes (17 Dec 2026): from where the first two words after it were said before ("the one based on the word, no, scratch that, based on the letters" keeps "the one"), or else back to the last comma ("If it rains, we'll stay in, scratch that, we'll go out." becomes "If it rains, we'll go out."); with neither, the sentence. Pause briefly before and after it: said straight on, the model sometimes leaves the words out altogether (seen 3 Nov 2026), and nothing happens. With Type as I speak what it takes out disappears from the screen. Within one dictation only.
- Code (added 18 Nov 2026), in every app: a file name said with "dot" and a known ending becomes one word ("main dot swift" to "main.swift", "README dot md" to "README.md"; endings such as swift, js, ts, py, md, json, html, css, txt, sh, yml, plist, csv, pdf, png, sql). "Camel case", "snake case" or "kebab case" before up to five words joins them ("camel case user name" to "userName", "snake case max retry count" to "max_retry_count"), up to the next punctuation mark or a joining word such as "and", "to" or "in".

### 4.7 Tones

How a dictation is written, going by where it's going (8 Dec 2026; before that, styles, and an "Aa" casual switch on the iPhone's keyboard). "Sounds good. See you at 6." becomes:

- **Polished**: capitals and full stops, for work: "Sounds good. See you at 6."
- **Relaxed**: capitals, but no full stop at the end, for chats: "Sounds good. See you at 6"
- **Low-key**: small letters, no full stop at the end, and commas for the ones inside, for close friends: "sounds good, see you at 6"
- **Bright**: the last full stop becomes an exclamation mark, for good news: "Sounds good. See you at 6!"

In all of them question marks, exclamation marks and three dots stay. In Low-key (and Code, below), "I", words with capitals inside (iPhone, NASA, NHS) and names in the word list keep their capitals.

The Mac and the iPhone use the same names, symbols (a star, the sun on the horizon, the moon and the sun) and lines, each line written the way its tone writes (9 Dec 2026): "Proper capitals and full stops. For work.", "Capitals, no full stop at the end. For chats", "all small letters, barely any punctuation, for your people" and "Ends on a high. For good news!". They're written once, in the shared code, so the two can't drift apart.

On the Mac, each app has its own:

- The menu shows "Tone in Messages: Relaxed" (or whichever app is in front). Each tone has its symbol, and its line under its name in smaller grey text. Below a line, the Mac's own two:
  - **As said** ("Exactly as you said it, no AI. For notes"): no AI tidy-up, no "no wait" fix and no spoken edits, so your words stay as the speech model heard them (for notes). The fixed rules (spoken punctuation, numbers, lists and so on) still apply.
  - **Code** ("For code and the Terminal. No AI, no capital, no full stop"): for code and the command line. No AI tidy-up, no "no wait" fix and no spoken edits, no capital at the start and no full stop at the end. No app starts as Code: a code editor is often used for writing prose too (comments, messages, chat panels).
- Messages and WhatsApp start as Relaxed and every other app as Polished. If a style was ever chosen for any app before 8 Dec 2026, all the choices stay as they were: Normal is now called Polished, and Very casual Low-key.
- Casual (no capital at the start or full stop at the end) went on 9 Dec 2026, as it was too close to Low-key; an app set to Casual is Low-key now.
- The app in front when listening starts decides.

On the iPhone there's one tone, as a keyboard isn't told which app it's in. It starts as Polished and stays until it's changed: by its name, on the keyboard, while you talk or by holding the mic (9.2), or on the app's Tone page (9.1).

### 4.8 Self-corrections

- "Fix “no wait, I mean” (Apple Intelligence)" in Settings, ticked to start with. On iPhone too, in the Vesper app's Settings: there the app does it after writing, usually in the background; if iOS won't let the AI answer then, what you said is typed.
- "Let's meet on Monday, no wait, I mean Tuesday at three" becomes "Let's meet on Tuesday at three."
- The on-device AI is only asked when the dictation has a correction word (no wait, I mean, sorry, actually, scratch that, rather, or "no,"), so other dictations aren't slowed down. It adds about half a second to a second.
- Emoji said by name reach the AI as pictures ("Tuesday. 😂", not "Tuesday. Laughing face emoji."), as their names stopped the fix (11 Dec 2026). An emoji its answer leaves out goes back after the word it came after, unless that word went with the mistake ("pizza 🍕, no wait, pasta 🍝" becomes "Pasta 🍝"). Since 17 Dec 2026.
- "Actually", "sorry" or "I mean" said for emphasis or politeness isn't a correction ("The flat is actually bigger than I thought" stays as said): an answer that only takes out words like these is ignored, since a real correction takes out the mistake too.
- Its answer is only used if it carefully takes words out: its words are in what you said, in the same order; it ends with the same word (the correction comes last); it keeps everything said after the last correction words, bar a lead-in like "make it" or "I meant", and takes out some of what came just before them, but not much more than what came after (17 Dec 2026: Apple's model kept the mistake in one long sentence, and took out half of it in another); it keeps every "not", "never" and "n't"; and it keeps "press enter", "new line", "new paragraph" and snippet phrases. Otherwise what you said is kept.
- It gets 3 seconds; if the AI is slower, what you said is kept.
- It happens after British spelling, the word list and "scratch that" as a sentence of its own (4.6), and before line breaks, the tone and snippets.
- Not while "Type as I speak" is on (2.9), nor in a dictation where the answer to a spoken edit was no (4.13).

### 4.9 Emails

- "Lay out emails" in Settings, ticked to start with. Mac only.
- In a mail app (Mail, Outlook, Spark, Superhuman, Airmail, MailMate, Mimestream, Proton Mail) or a browser showing Gmail, Outlook, Proton Mail, Yahoo Mail, iCloud Mail or Fastmail (from the window's title), the greeting and the sign-off get their own lines:
  "Hi Sam. Thanks for the report. Best, Alex." becomes "Hi Sam,", a blank line, "Thanks for the report.", a blank line, "Best," and "Alex" on the line below.
- The greeting: at the very start, "Hi", "Hello", "Hey", "Dear", "Good morning" and so on, then up to three names (or "everyone", "all", "team"), then a comma and a blank line. A greeting on its own leaves the cursor ready for the message.
- The sign-off: the last sentence, "Thanks", "Cheers", "Best", "Kind regards" and so on, with a name after it; "Kind regards", "Best wishes", "Regards", "Yours sincerely" and the like work without a name.
- Only line breaks and the punctuation next to them change, never the words. "Thanks." at the end of a message with no name stays where it is. Say "new paragraph" between paragraphs.
- Decided when listening starts, from the app in front then. A browser's window title is read in the background just after, as a busy browser can be slow to answer.
- "I" is never taken for a name: "Hi, I wanted to ask" lays out as a greeting; "Hi I wanted to ask", with no comma, is left as it is.

### 4.10 Other people's voices

- "Ignore quieter voices (people nearby)" in Settings. A new copy starts with it unticked (since 30 Nov 2026; before that it was ticked, and it cut the speaker's own softer first and last sentences in about one dictation in four); a copy used before then keeps it ticked. Mac only.
- Someone across the room sounds much quieter than you at the Mac. A sentence whose loudest word is under a quarter of your voice's loudness (about 12 decibels quieter) is left out. Judging by the loudest word, not the average, keeps your own sentences when your voice trails off: one word is still near your usual level. A sentence ends at a full stop, question mark or exclamation mark, or a pause of over a second.
- Your own speech is measured from the loudest words in the dictation, so a long chat across the room doesn't count as you. A dictation with only one sentence is never cut, and nothing is cut if more than half the words would go (more likely you moved away from the Mac). The cost: someone across the room who talks for longer than you is kept too.
- When something is left out, the pill says "Left out a quieter voice (Settings, Ignore quieter voices)." for 3 seconds, so missing words are never a mystery.
- It doesn't catch what you say to someone else yourself: for that, tap Fn to pause (2.10).
- Tested 3 Nov 2026 with a second voice in the middle of a dictation: at a third of the loudness or less it was left out (the model itself also misses much of a quiet voice); at 60% it was kept. Tested again 30 Nov 2026 with the loudest-word rule: a second voice at 15% of the loudness was left out, at 33% it was kept, and your own last sentence at 40% was kept.
- Each word's loudness is its loudest moment, so short words before a pause aren't taken for someone else. When a recording is made louder (3.4), loudness is measured as heard, before the boost.
- Letting Apple Intelligence decide what was side chat was tried on 3 Nov 2026 and left out: on 10 made-up dictations, twice each, it removed side chat cleanly only 4 times in 10, and changed real text in 3 of the 10 without side chat.
- With Type as I speak, a quiet sentence isn't typed; if a louder one comes later and shows an earlier sentence was someone else's, that earlier sentence is taken off the screen.

### 4.11 AI tidy-up

- "AI tidy-up (Apple Intelligence)" in Settings, ticked to start with. On iPhone too since 18 Nov 2026 (iOS 27's model), in the Vesper app's Settings: the app tidies each keyboard dictation before the keyboard types it. iOS may refuse Apple Intelligence to an app in the background; then the text is typed with the fixed rules only (the trace in 9.6 says so).
- After the speech model, Apple's on-device AI adds the punctuation, capitals and apostrophes the model left out and fixes small slips: "hey are you free tonight I was going to cook dinner" becomes "Hey, are you free tonight? I was going to cook dinner." Lists get commas, "dont" becomes "don't", a word said twice by mistake goes, and a word that was clearly misheard can be put right.
- Numbers are written as a careful British writer would (an American one in US English, 4.1), judged from the sentence (chosen 17 Nov 2026), on top of the fixed rules in 4.3, which run before it and again on its answer: digits for times, dates, money, measurements, percentages, phone numbers and anything over ten ("after 6", "3:30", "21 March", "£50", "5 km", "20%"); words for one to ten in ordinary sentences ("two options", "one of them"); spoken times like "half three" left as words. Tested 17 Nov 2026 on 12 examples: right in 10. It sometimes writes a small number as digits ("5 years") or leaves a percentage as words ("fifteen per cent"); a phone number said digit by digit is left as said.
- It runs on the Mac, free and offline, like the rest of Vesper. It needs Apple Intelligence on (System Settings, Apple Intelligence & Siri) and macOS 27's model (tested 17 Nov 2026).
- It never answers or obeys what you said: "What is the capital of France?" is written as said.
- Its answer is only used if it just tidied:
  - Out of every eight words, at most one taken out and one put in (at least one either way), so it can't drop a sentence or reword.
  - A word added on top only if it's a small one grammar needs (a, an, the, to, of and so on), and any other new word only in place of one taken out, so "done by 4" can't become "done by 4 pm". The new word must sound like the one it replaces (a mishearing, "by" to "buy"), so your own words stay: "homie" can't become "mate" (11 Dec 2026). Letters said one by one ("pr", "tv") can't become a word ("press"), a name can't become "her", "him" or "it", and a small word can only replace one of yours if it sounds like it ("too" to "to") (12 Dec 2026).
  - Every "not", "never" and "n't" kept, and every number: written as words or digits, the digits must be the same and in the same order, so "six" can become "6" and "three thirty" "3:30", but "six" can't become "7" and "three thirty" can't become "half three". "Pounds", "dollars" and "percent" may become £, $ and %, but a weight can't become money ("it weighed twenty pounds" can't become "£20"), and "the" and "of" may go from a date ("the fourth of November" to "4 November").
  - "New line", "new paragraph", snippet phrases and the word list's spellings kept as they are, and no line breaks added.
  - Every bracket, quote and emoji kept, and none added (curly and straight quotes count as the same), as they're only there because you said them: it dropped a pair of brackets you had said on 10 Dec 2026, and an emoji on 11 Dec 2026, and the check on words didn't notice. Since 17 Dec 2026 an emoji it leaves out goes back after the word it came after ("That's so funny." becomes "That's so funny 😂."), rather than the whole answer going: it left the emoji off two of three short dictations ending in one (12 Dec 2026). A bracket or quote it drops, or an emoji it adds, still means its answer isn't used.
  Its answer is used even if it has a dash, which it's told not to write: a long or short dash it added becomes a comma between words, or a hyphen between numbers (11 Dec 2026). The same goes for the "no wait, I mean" fix (4.8).
  **The final check** (12 Dec 2026): if its answer fails only because it put in words of its own ("my mate" for "my homie"), the words you said are put back in their place and its punctuation and capitals are kept, as long as no more than one word in eight goes back and the answer then passes every check above. Before, the whole answer went, so one swapped word cost the sentence its capitals and full stop. The answer is compared with the words the speech model heard, not with the sound: the speech model is what listens, and the AI is the only step that can put in words of its own. Words the AI only added or only took out aren't put back, nor numbers, nor words it moved ("me and Sam" to "Sam and I", where putting back would lose or double a word): those answers still go.
  Otherwise the text is pasted as it was, with the fixed rules (4.3, 4.6) only.
- It happens after spoken punctuation, brackets and "scratch that", and before line breaks, emails, the tone and snippets. Its answer gets British spelling (in UK English) and the word list again, so your words always win.
- It takes under a second for a sentence or two (0.7 seconds on average in testing), longer for long dictations, and much less of a wait on the iPhone, where most of it happens while you talk (below). The AI is woken when you start talking, so it's ready when you stop. It gets 4 seconds plus a second for every 40 words, up to 8 (a short one now and then took 2.5 seconds or more); if it's slower, the text is pasted as it was. Dictations of under three words or over 500 aren't sent to it (the fixed rules have already written any number in a short one: "Twenty pounds." becomes "£20.").
- **While you talk** (iPhone, 7 Dec 2026). The app reads the recording as you go, from 5 seconds in and then every couple of seconds, and the AI tidies each stretch of finished sentences (18 words or more) and each "no wait" (4.8) while you carry on. When you stop, only the last stretch is left, so a long dictation finishes about as fast as a short one. The text comes out the same as if it had all been tidied at the end in those stretches: an early answer only counts if the finished text still has exactly those words. One stretch the AI gets wrong is left as you said it, and the rest are still tidied. If some was done early, what's left gets 2.5 seconds, or longer for over 100 words (up to 8 seconds); anything not back by then is typed as it was. If Apple's model says it's been asked too often, it's left alone until you stop, then tried once more. A last sentence of one or two words is left as it is. Not with "Type as I speak" or Command Mode.
- It needs the whole dictation, so it isn't used with "Type as I speak" (2.9): ticking one unticks the other. If both were ticked before this setting existed, AI tidy-up wins.
- The pill says "Writing" while it works.
- If Apple's model isn't there (Apple Intelligence off, or still downloading after a macOS update), the text is pasted without it and the menu item reads "AI tidy-up (waiting for Apple Intelligence)". The pill says so once, just after the paste: "Pasted without AI tidy-up: Apple Intelligence isn't ready." (or "the AI took too long."), and not again until a tidy-up has worked. Seen twice on 17 Nov 2026, just after the macOS 27 update.

### 4.12 Text before the cursor

- When listening starts, Vesper reads up to 300 characters just before the cursor in the app in front, as Wispr Flow does. It's never logged or saved, and isn't read in Command Mode. On iPhone the keyboard sends the app what iOS tells it is before the cursor, when Talk is tapped (added 18 Nov 2026); it passes through the app and keyboard's shared folder, and the app takes it out again as soon as it has read it.
- In the middle of a sentence (after a word, a number, a comma, a semicolon, a dash or an opening bracket), the dictation goes in with a space in front, and the first word loses the capital the speech model gave it: "I'll call you" then "and then we can talk" gives "I'll call you and then we can talk.", and "milk, eggs," then "bread" gives "milk, eggs, bread". Names (spotted by Apple's NaturalLanguage, on the Mac), days, months, "I", words like "NHS" or "iPhone", and words the word list or the text before writes with a capital keep theirs. After a full stop, a line break or nothing, it starts as usual.
- The AI tidy-up (4.11) sees the text too, only to spell names the same way and to continue the sentence. Apple's model sometimes starts its answer by repeating that text (3 times in 8 when tried, 18 Nov 2026); those words are taken off, and the rest is checked as usual.
- With Type as I speak (2.9) the same happens, once the text before has been read (a fraction of a second).
- Some apps don't say what's before the cursor; then the dictation goes in as before. Vesper asks the app in front directly, as asking macOS for "whatever has focus" failed in every app on macOS 27 (18 Nov 2026). Checked in TextEdit, VS Code (Claude's panel) and the Claude app. Vesper's log says each time whether it could read it, never the words. `Vesper --before` shows what it reads in the app in front.

### 4.13 Spoken edits

- On the Mac (added 7 Dec 2026) and the iPhone (18 Dec 2026; how it asks there is below). "Spoken edits, like “delete that, start again” (asks first)" in Settings, ticked to start with. While dictating, say what to do with the words you've already said, in your own words, then carry on. Three things:
  - **Start again**: "Hi Sam, can we meet on Monday? Wait, delete everything I've said, let's start again. Hi Sam, are you free for lunch?" leaves only "Hi Sam, are you free for lunch?"
  - **Take something out**: "take out that last bit", "remove the part about dinner", "delete the last word".
  - **Change a word**: "change Monday to Tuesday", "make that four o'clock".
- It only changes the dictation it's said in, before it's pasted. It doesn't open apps, send anything or change text that's already there (Command Mode, 2.7, does that).
- Vesper always asks before changing anything. When you stop, a "Ping", and the pill asks what it thinks you meant: "Delete everything before “Hi Sam, are you free for lunch…”?", "Take out “Bring your laptop”?" or "Change “Monday” to “Tuesday”?" The pill's edge runs out as the time to answer does.
  - One tap of Fn: yes.
  - Escape: no. The app in front doesn't get that Escape. Any other key or a click is a no too (⌃⌘V, ⌃⌘Z and ⌃⌘E only say no, then).
  - Nothing for 8 seconds: no.
  - A tap in the first 0.8 seconds doesn't count, as it may have been made before the question came. A double tap does nothing.
- A no keeps every word: the "no wait" fix (4.8) is skipped, and the AI tidy-up (4.11) is only used if it left every word in.
- After a yes, the whole dictation as you said it also goes in Recent (6.2), under the one that's pasted. If nothing is left, nothing is pasted and the pill says "Deleted. It's still in Recent, in the menu."
- Up to three questions about one dictation.
- Fixed rules spot the clear ones at once, with no Apple Intelligence needed: they name a piece of it ("delete the last sentence"), all of it ("scrap all that", "start again") or the words to change. The rest, such as "take it out", are read by Apple's on-device AI, only when a part of the dictation could be an instruction, so other dictations aren't slowed down. It takes about a second and gets 3; if it's slower or isn't there, the words stay.
- What the AI says is checked: the part it picked must be one the rules say could be an instruction, the words to take out or change must have been said, and the new words must be in the instruction, so it can't make any up. If Vesper can't tell which words are meant ("the last two sentences"), the words stay. Only what the question says changes: the sentences around the instruction stay.
- A message to someone else isn't an instruction: "Please delete that file and start again", "can we change it to Saturday?" and "I deleted everything" are written as said.
- "Scratch that" on its own keeps its own rule, which doesn't ask (4.6).
- Not while "Type as I speak" is on (2.9), in Command Mode, in apps set to "As said" or "Code" (4.7), or without Accessibility (7.2), as then no key could answer.
- `Vesper --edit "text"` shows what it would ask.
- **On the iPhone** (18 Dec 2026): "Spoken edits, like “delete that, start again”" in the Vesper app's Settings, under the "no wait" fix, on to start with, with "Asks first, above the keys" under it.
  - The app writes the dictation both ways, with the change and with every word as said, so the answer needs no more waiting. When the two come out the same, nothing is asked.
  - From the keyboard, nothing is typed until you answer. The bar above the keys asks the same question as the Mac's pill, with No and Yes. Yes types the changed text; No types every word as said.
  - Any other key, a swipe, an emoji, a suggestion, the mic or "again" is a no too, and types every word first. Delete only answers no, so it can't take a letter of what was said. Shift, 123, ABC and the globe key don't answer. Undo drops the dictation without typing it, and the bar says "Not typed. It's in Recent in Vesper".
  - No time limit, as you may still be in the Vesper app after the jump. If the keyboard is put away first, nothing is typed.
  - One question a dictation, as each one means writing it twice more.
  - Every word as said goes in Recent (6.2), so nothing said is lost; after a yes the changed one goes in too, newest, as on the Mac. "again" (9.4) types whichever was chosen, and with a question waiting it's a no. If a yes leaves nothing, nothing is typed and the bar says "Deleted. It's all in Recent in Vesper".
  - From Talk in the Vesper app, Home asks with "No, keep every word" and "Yes", and copies the one chosen.
  - Not with Type as I speak, in Command Mode or in the As said and Code tones, as on the Mac, nor in the test build's own listening in the keyboard (9.8), which types what was said.

### 4.14 Other languages

- Added 18 Dec 2026, one language at a time. From 21 Dec 2026, the languages you speak, each ticked, and Vesper hears which one each sentence is in: speak English, then French, then Hebrew, in one dictation or in different ones, and each comes out in its own language, with nothing to choose first.
- Settings, Language on the Mac (in the menu's Settings, a list with a tick for each) and Languages on the iPhone (in the Vesper app's Settings; it opens a list with a tick for each, and "Done"): English (UK) and English (US) (4.1), then the 24 other languages Parakeet Ultra hears and Hebrew, each by its own name ("Français", "עברית"), with its name in English under it: Bulgarian, Croatian, Czech, Danish, Dutch, Estonian, Finnish, French, German, Greek, Hebrew, Hungarian, Italian, Latvian, Lithuanian, Maltese, Polish, Portuguese, Romanian, Russian, Slovak, Slovenian, Spanish, Swedish and Ukrainian. English to start with; a language chosen before 21 Dec 2026 is ticked on its own.
- Above the others: "Tick each language you speak. Vesper hears which one it is". Tapping one ticks or unticks it, and the last one can't be unticked; tapping the other English while English is ticked switches between UK and US. The Mac's menu line shows the ones ticked ("Language: English (UK), Français"), as does the iPhone's row, with "Vesper hears which one you're speaking" under it (or "Downloading the Hebrew model: 40%" while Hebrew's model downloads beside Parakeet). Under the iPhone's list: "Apple Intelligence tidies English, French, German, Spanish, Italian, Portuguese, Dutch, Swedish and Danish. Hebrew downloads its own model, about 900 MB, the first time."
- Which language each sentence is in: Apple's NaturalLanguage, on the device, chooses among the languages ticked only. A sentence of four words or more goes by what it's in; a shorter one ("Merci.", "OK, thanks.") only if NaturalLanguage is very sure (90%), and otherwise goes with the sentences either side. A whole dictation that short goes by NaturalLanguage at 80%, or else the main language of the last dictation in more than one, or else the first ticked. Anything in Hebrew letters is Hebrew. NaturalLanguage can't name Estonian, Latvian, Lithuanian, Maltese or Slovenian (asked to choose between English and Estonian, it said English for Estonian), so with one of them ticked it chooses freely among all it knows, and a sentence it gives to none of the other languages ticked goes to that one. Measured 21 Dec 2026 on 4,000 written sentences in each of 15 languages: no sentence of four words or more went to the wrong one of English and French, and about 3 in 1,000 short ones.
- Anything but English alone uses Ultra (3.1), as Bark 3.0 and Bark 3.0 Clean hear only English: on the Mac, Tidy speech and Word for word are greyed out with "Only in English" under them, and on the iPhone, Tidy speech is, with "Only with English alone". The choice comes back with English alone. Ticking one while Ultra isn't downloaded needs 11 GB free, as in 3.1.
- English sentences get everything in 4, as before: "um" and words said twice taken out (3.1), British spelling (4.1), numbers as digits (4.3), spoken punctuation, symbols and emoji (4.6), the "no wait" fix (4.8), the AI tidy-up (4.11), no capital mid-sentence (4.12) and "scratch that" (4.6). The other languages don't, as Vesper's English rules harm them: "color" is Spanish too and became "colour", and German "Er sagt, er kommt morgen" ("he says he's coming tomorrow") lost both "Er"s, as "er" is a filler in English. They get their own sounds taken out instead ("euh" in French, "ähm" in German, "eh" in Spanish, and so on, in the eight languages below and Hebrew), the dictionary's fixes (4.2) and a capital to start. Their words are otherwise as the speech model writes them, with its own punctuation and capitals.
- Apple Intelligence in nine languages: English, French, German, Spanish, Italian, Portuguese, Dutch, Swedish and Danish, the ones Apple's on-device model knows of those Vesper hears. Each sentence in them is tidied (4.11) and its "no wait, I mean" fixed (4.8) in its own language, with instructions and examples in that language ("Never translate"), and the same final check as in English, with that language's small words and its words for "not" ("no, espera" doesn't count as a "not" taken away in Spanish). Numbers stay as written. Apple's model isn't asked about the others (Hebrew among them, until Apple adds it), so nothing is slowed down. When none of the languages ticked is one of the nine, AI tidy-up and Fix "no wait, I mean" are greyed out with "Apple Intelligence doesn't know these languages yet".
- Over the whole dictation, whatever its languages: spoken commands said in English ("new line", "new paragraph", "press enter", 4.6), lists (4.6), snippets (4.5, their dates and days filled in in English), the tone (4.7, in any language), the email layout (4.9, with greetings and sign-offs in each language: "Bonjour Marie,", "Cordialement,", "Liebe Grüße,", "שלום דנה,") and spoken edits said in English (4.13; greyed out with "Only in English" when English isn't ticked). No capital mid-sentence (4.12) works in every language but German, whose nouns keep their capitals.
- Listening for dictionary words (4.2) is for English alone: greyed out with "Only with English alone" otherwise.
- Kept in every language: single spaces, the dictionary's fixes, Type as I speak (2.9), Whisper mode (3.4), Ignore quieter voices (4.10), Try again (9.1), Fix last dictation (4.2), Recent (6.2) and the stats (6.4).
- Command Mode (2.7) is unchanged: Apple's model is asked in English.
- On the iPhone, typing on the keyboard (its keys, autocorrect and suggestions) stays English.
- Why Ultra: measured on 18 Dec 2026 on public recordings in nine of these languages and English, it was best or joint best of seven speech models in each (docs/architecture.md, "Other languages"). Its mistakes are fewest in the most spoken languages.
- `Vesper --transcribe file.wav --language en,fr,he` (and `--tidy` and `--ahead`) tries the languages, by their two-letter codes, without changing the menu; with more than one, it says which language each part was found to be in. `--language he` downloads Hebrew's model the first time.

Hebrew:

- Parakeet doesn't hear Hebrew, so Hebrew has a speech model of its own: ivrit.ai's Hebrew Whisper (OpenAI's Whisper large-v3 turbo, trained further on Hebrew by ivrit.ai and converted for Apple's chips by eranshir on Hugging Face), run by WhisperKit. It writes punctuation, and gets about one word in five wrong on hard public recordings (docs/architecture.md, "Other languages"). Apple's own Hebrew dictation was tried first and got a third wrong, with almost no punctuation.
- About 900 MB, downloaded from Hugging Face the first time Hebrew is ticked, never before, and only from the one version tried. On the Mac, ticking it needs 11 GB free, as in 3.1. A download that stops carries on where it left off, and each file is checked against its fingerprint before it's used. It stays on the Mac or iPhone, kept out of backups, and isn't deleted on unticking it.
- Hebrew alone: Hebrew's model hears the whole dictation, and Parakeet is put away. On the Mac the menu's top line says "Downloading the Hebrew model: 40%" and the icon shows it's getting ready; on the iPhone the getting-ready card says "Once, about 900 MB" with the percentage, and tries again as for Ultra (9.1). It writes once you stop, so Type as I speak is greyed out with "Not in Hebrew, which writes once you stop" under it, and the iPhone keyboard shows no words while you talk. On the Mac, Ignore quieter voices is greyed out with "Not in Hebrew", as it needs to know how loud each word was, and so is Learn names from Contacts, which listens with Parakeet; each choice under Speech has "Hebrew has its own model".
- Hebrew with other languages: Ultra hears the dictation first. Hebrew's model then hears again the sentences Ultra wasn't sure of (it writes Hebrew as made-up words in Latin letters, unsure of each) and any stretch of speech Ultra wrote nothing for (it writes nothing at all for some Hebrew said soon after English), and its words go in their place, with a full stop if it left one off. Only the first part of a dictation is tidied with the text before the cursor (4.12). Where Ultra wrote nothing, only Hebrew is taken, as anything else there is most likely another voice. Until Hebrew's model is downloaded and ready, those sentences stay as Ultra wrote them: a dictation never waits for it, and a download that stopped is tried again after the next dictation. Meanwhile the Mac's menu says "Ready. Downloading the Hebrew model: 40%", and the iPhone's Languages row says so.
- While you talk (Type as I speak, the iPhone keyboard's words), the sentences Ultra wasn't sure of aren't shown; Hebrew's model writes them once you stop.
- Both models are kept ready together, about 320 MB (measured on a Mac). On the iPhone, Hebrew's is let go if iOS runs short of memory, and got ready again after the next dictation.
- Measured 21 Dec 2026 on 15 public recordings of an English, a Hebrew and a French sentence one after another, at one loudness: the Hebrew came out in all 15 (in 10 without the check for speech with no words). On 50 English and French recordings with Hebrew ticked too, nothing changed.
- Command Mode (2.7) still works with Hebrew alone: Hebrew's model writes English said to it in English, with the odd word in Hebrew letters ("בולטד" for "bulleted"), whichever language it's told to expect (tried 18 Dec 2026).
- On the iPhone, only the Vesper app runs it, never the keyboard (a keyboard may use little memory, so the test keyboard that listens by itself, 9.8, leaves dictation to the app whenever Hebrew is ticked).
- About 2 seconds for a sentence on a Mac mini (M4). Not yet timed on an iPhone.

## 5. The pill

- A black capsule at the bottom middle of the screen, above the Dock.
- Listening: a red dot and 12 white bars that move with your voice.
- Writing: a small spinner and "Writing" (or "Tuning in").
- A question (4.13): what Vesper would change, then "Fn Yes" and "Esc No" drawn as keys, with the pill's edge running out as the time to answer does.
- Messages show for a few seconds: "Cancelled", "Didn't catch that. Try again?", "Copied. Press ⌘V to paste.", "Vesper is ready. Double-tap Fn to talk.", a word it has learnt (4.2), and problems with the microphone or model.
- It never takes focus from the app you're typing in and ignores clicks.

## 6. The menu bar

### 6.1 The icon

The app icon (in Applications and on the iPhone) is the Vesper logo: a wave of starlings at dusk. In the menu bar: a wave when ready; a filled circle with a wave while listening; three dots while writing; a down arrow while the model gets ready; a warning triangle if the model failed to load.

### 6.2 Recent dictations

The last 20 dictations are kept, newest first; the menu shows 10. Clicking one copies it. Nothing is lost if a paste lands in the wrong place.

### 6.3 What's in the menu

1. A status line ("Ready. Double-tap or hold Fn to talk."), how much you've dictated (6.4), then "Install Vesper 0.3…" when a new version is waiting (10.1), and "Undo learning “Siobhan”" or "Add to your dictionary" after a correction (4.2)
2. Start or Stop dictation
3. "⚠️ Finish setting up Vesper…", only while something needs you; it opens the set-up window (7.5)
4. Recent (click one to copy it), Paste last dictation again (⌃⌘V), Undo last dictation (⌃⌘Z), Fix last dictation… (⌃⌘E, 4.2), "Add “Siobhan” to your dictionary" with a word selected (4.2), Dictionary…, Learn names from Contacts…
5. Tone in (the app in front): Polished, Relaxed, Low-key or Bright, then As said or Code (4.7)
6. Microphone (3.3)
7. Settings: AI tidy-up, Type as I speak, Lay out emails, Ignore quieter voices, Speech (Tidy speech, Ultra or Word for word, 3.1), Language (a tick for each language you speak: English (UK) or English (US), 4.1, and the others, 4.14; the menu shows the ones ticked, "Language: English (UK)"), Listen for your dictionary words (4.2), Fix “no wait, I mean”, Spoken edits (4.13), Whisper mode (Automatic, Always or Off, 3.4), Keep recordings for testing (3.5), Hold Fn to talk, Command Mode: hold Fn and Control, Turn music down while listening, Sounds, Open at login, Check for updates automatically (10.1): each with a tick (Speech and Whisper mode as lists with one ticked). Most have a line under the name in smaller grey text, in the same words as the iPhone's Settings where it has the same switch (9 Dec 2026), such as "Cuts the ums and ers" under Tidy speech, "Louder when Vesper hears you whisper" under Whisper mode's Automatic and "A soft chime as it starts and stops" under Sounds.
8. Send feedback… (10.3), Check for updates… (10.1), then Quit Vesper

### 6.4 Statistics

Added 8 Dec 2026, on the Mac (a grey line near the top of the menu) and the iPhone (on the app's Home page):

- **Words**: every word you've dictated, as you said it (a snippet counts as the words that call it up). Command Mode isn't counted, nor a dictation thrown away.
- **Words a minute**: how fast you talk, on average, once 50 words have been timed. Dictations of fewer than 5 words, or that work out slower than 30 words a minute (the microphone was left on) or faster than 400, are left out of it.
- **Day streak**: days in a row with a dictation, once there are two. Today needn't have had one yet. A run that's over isn't shown, and nothing ever reminds you to keep one going.

Only those numbers are kept, on the device, never the words. The Mac and the iPhone each count their own, from the first version that could. There's nothing to turn on or off.

## 7. Setting up

### 7.1 Microphone

Asked for from the set-up window (7.5), with macOS's own question. If it was turned down, the button opens Microphone in System Settings instead. Before 0.2, macOS asked on first launch.

### 7.2 Accessibility

Needed to see the Fn key and to press Command-V. Asked for from the set-up window (7.5): the first click shows macOS's own question; after that (remembered across restarts) the button opens Accessibility in System Settings, as macOS doesn't ask twice. Vesper checks every 1.5 seconds, so the step ticks itself once it's on (and outside the window the pill says "Vesper is ready"). If Accessibility is on but the keyboard still can't be watched, some macOS versions want Input Monitoring too: the step is then called Input Monitoring, says so, and its button opens that page.

### 7.3 The Fn key setting

macOS opens the emoji picker on Fn unless System Settings > Keyboard > "Press 🌐 key to" is set to "Do Nothing". The set-up window's button opens Keyboard settings.

### 7.4 Open at login

The first time Vesper runs from Applications, it turns on Open at Login. After that the tick in the menu is up to you. A copy that opened at login as Murmur is signed up again once under the name Vesper, so it keeps opening at login.

### 7.5 The set-up window

Added for 0.2 (1 Dec 2026), so a new copy explains itself instead of macOS asking three questions at once.

- Opens by itself when Vesper starts without the microphone or Accessibility (7.1, 7.2), as it can't work without them, and from "⚠️ Finish setting up Vesper…" in the menu whenever something needs you. The Fn key setting alone (7.3) doesn't open it at launch, as some people keep 🌐 for something else, and nor does the speech model's download: the menu shows those.
- Title "Talk. Vesper types.", a line saying how many things are left ("Three things to set up, then double-tap Fn and talk."), then four numbered steps: Microphone, Accessibility, The 🌐 Fn key, Tuning in (the speech model). From macOS 27 the second is called Device Control and Data Access, as System Settings calls it there (9 Dec 2026). Each says why it's needed in a sentence and has one button (Allow, Open System Settings, Open Keyboard Settings, or Try Again for a failed download). A step gets a green tick once done. The button of the step to do next is blue; the others grey.
- While the speech model gets ready, its step says "Getting ready. A few minutes the first time, as it includes a download." over a moving bar. No percentage: the speech library counts each of the model's files from 0 to 100 in turn, so its number would jump back again and again. It never says "downloading", as after an update nothing downloads; the model only gets ready for the chip.
- The box takes a dictation like any other app: Vesper has a hidden Edit menu, so ⌘V, ⌘C, ⌘A and ⌘Z work in its windows.
- It checks every second, as macOS doesn't say when a permission or setting changes.
- Once everything is done: "You're in! Try it in the box below.", and a box to try a first dictation in. The button at the bottom says Start talking (Not now until then). Closing it is fine: the menu brings it back while something is left.

## 8. Privacy

- Audio stays in memory and is never sent anywhere. It's only saved to disk if you tick "Keep recordings for testing" (3.5): then the last 20, for 7 days, on the Mac.
- To spot corrections (4.2) and to undo (2.11), Vesper reads the text box a dictation went into, for up to two minutes and as the next one starts. Nothing from it is logged, and nothing is saved but a word it learns, in the word list.
- As its menu opens, Vesper reads what's selected in the app in front, to offer adding a word to your dictionary (4.2). It isn't logged or kept.
- The internet is used only to download the speech models (the one that listens for dictionary words included, 4.2) and, about once a day, to check GitHub for a newer version of Vesper (10.1). That check sends nothing about you: GitHub sees a download request saying which version of Vesper asked, as with any download. It can be turned off in Settings.
- Recent dictations are kept in Vesper's settings on this Mac only. So are the statistics (6.4), which are only numbers.
- Vesper's log (in the Mac's system log) holds Fn timings, modifier key codes and what Vesper did, such as "Wrote 84 characters". Never the words, and never ordinary typed keys.
- On iPhone the same holds: audio stays in memory, and the internet is only used to download the models. The last dictation's text is kept in the app and keyboard's shared folder until the next one, so the keyboard can type it (and type it again). Command Mode's selected text goes through that folder too, and only Apple Intelligence on the phone sees it. Recent dictations stay in the app on the phone, and so does the word list, apart from the copy the keyboard uses for autocorrect. To learn from corrections (4.2), the keyboard holds the last few dictations and their text box in memory, for up to 5 minutes and never once it's closed; opened again within that time, it reads the last dictation from the shared folder. Words you've told it not to learn are kept in that folder too.

## 9. On iPhone

Two parts: the Vesper app, which listens and writes, and the Vesper keyboard, which types the text into any app. iOS doesn't let a keyboard use the microphone, so the keyboard asks the app to (9.8 is a test of doing without). The speech model, tidying, UK or US English and word list rules are the same as on the Mac (3, 4.1 to 4.3), and long dictations are tidied while you talk (4.11). Going out through TestFlight and then the App Store (10.2); until then, installed from a Mac with your own Apple developer account (README, "Building it yourself").

### 9.1 The Vesper app

Four pages, with tabs along the bottom (8 Dec 2026; before that, one long list). Each has the logo's sunset along the top, and they're light or dark as the iPhone is:

- **Home**: "Good morning", "Good afternoon" or "Good evening" over the Milky Way, and in the corner "Ready", "Downloading" while the speech model downloads, "Tuning in" while it gets ready for the iPhone's chip, or "Needs a hand" if something's wrong. Below it:
  - A big round mic: tap to start, tap to stop. The stars move with your voice. The text shows underneath and is copied, ready to paste anywhere. If no keyboard session was on, the microphone goes off again once the text is written.
  - While a session is on (9.3), "Mic ready in the keyboard until 10 minutes after you last talk." (or "an hour after", or "until you turn it off.", as chosen in Settings), with "Turn off". It only shows once the model is ready, as the card and the keyboard say to wait until the app says Ready.
  - Anything that's wrong, such as no microphone.
  - **Try again** (18 Dec 2026): when a dictation doesn't come through (the speech model fails on it, or iOS stops Vesper while it's writing, for a call or low memory), its recording is kept and a card says "Your last dictation didn't come through" and "Vesper kept the recording. Try again, and the words are copied for you to paste.", with Delete and Try again. Try again writes it as usual (the AI tidy-up and the "no wait" fix included, with nothing before the cursor), puts it in Recent and copies it; if it still doesn't work, "Still couldn't make that out." and the card stays. Only the newest is kept: each dictation's recording is saved as it starts being written and deleted once its text is out, so one that works takes an older one with it. Kept for a day, in the app's own folder (not shared with the keyboard, not backed up), then deleted. Not for Command Mode, whose instruction is short and whose selection may have changed. Not yet for the test build's keyboard listening by itself (9.8).
  - When Apple Intelligence can't tidy the writing, a card says why (9 Dec 2026), so an older iPhone isn't taken for Vesper doing badly:
    - The iPhone can't run it (older than an iPhone 15 Pro): "No Apple Intelligence on this iPhone. Vesper still types everything you say. The extra polish needs an iPhone 15 Pro or newer." "What works without it" opens a list of what works on every iPhone (speech to text, punctuation said out loud, numbers, the dictionary and snippets, tones and the keyboard) and what needs it (the tidy-up, the "no wait, I mean" fix and rewriting text by voice), and says nothing is sent online to make up for it.
    - It's turned off: "Turn on Apple Intelligence for extra polish", with the three steps in the Settings app.
    - The iPhone could run it but has iOS 18: "Update iOS for extra polish", as Vesper needs iOS 26 to use it. Before iOS 26 the iPhone's model decides which card shows.
    - It's still downloading: "Apple Intelligence is downloading", which needs about 7 GB free; this card goes by itself.
    - "Got it" hides the first three until the reason changes. The app checks when it opens, when it comes back on screen and during a keyboard session; while Apple Intelligence downloads, the app checks every 10 seconds.
  - Once there's been a dictation, how much you've dictated (6.4).
  - Dictionary: how many words are in it (tap for the page), the newest three, and Add.
  - Recent: the last 10 dictations. Tap one to copy it.
  - Whenever the keyboard opens the app, it shows Home.
- **Dictionary**: the words (4.2) and the snippets (4.5), with a button to add one, "Fix a word from a recent dictation", and a search box once there are more than five. Tap one to change or delete it. Changes work from the next dictation.
- **Tone**: the four tones (4.7), each described the way it writes, with a message at the top as the chosen one would write it.
- **Settings**:
  - How it writes: Tidy speech, on to start with: Ultra (3.1), with "um" and "er" taken out; off, it's word for word (Bark 3.0). AI tidy-up, on to start with (4.11). Fix “no wait, I mean”, on to start with (4.8). Those two are off and greyed out while Apple Intelligence can't be used, with the reason under each ("Needs an iPhone 15 Pro or newer", "Turn on Apple Intelligence first" and so on), and on an older iPhone a line under the card: "Apple Intelligence needs an iPhone 15 Pro or newer. Everything else works the same." The choice itself is kept for when it can be used. Spoken edits, on to start with (4.13); without Apple Intelligence only the clear ones are spotted. Listen for your dictionary words, on to start with (4.2). Keep recordings for testing, off to start with (3.5). Whisper mode: Automatic, Always or Off, Automatic to start with, with a line under it that changes with the choice (3.4). Languages: a list with a tick for each language you speak (4.14), with English (UK) or English (US), from the phone's region to start with (4.1).
  - Keyboard: Autocorrect, on to start with (9.2). Feel the keys, off to start with (9.2). Type as I speak, off to start with (9.4): turning it on turns AI tidy-up off, and the other way round. Sounds, on to start with (9.2). Keep the mic ready: 10 minutes (to start with), 1 hour, or Until I turn it off (9.3).
  - Set up the keyboard: "Walk me through it" (the first run again, 9.5), the same steps in words, and a button that opens Vesper's page in Settings.
  - Feedback: "Ideas or problems? They go to the person who makes Vesper." "Send feedback" (10.3), and "Copy timings" (9.6).

The first time it opens, the speech model downloads (Ultra, about 600 MB, best on Wi-Fi; Bark 3.0 Clean before 7 Dec 2026, which is removed once Ultra is ready, and used until then if Ultra can't be downloaded), then gets ready for the iPhone's chip. That takes one to a few minutes, and again after every update, because iOS throws away the prepared copy when the app is reinstalled. After that it is ready in under a second each time the app opens.
While it gets ready, a card on Home (21 Dec 2026, in place of the 17 Dec one) shows the whole wait, made so the wait feels shorter: a wait feels longer when it's uncertain, unexplained, idle, or stalls near the end (Maister, "The Psychology of Waiting Lines", 1985), and a bar that slows near the end feels slower than one that keeps going (Harrison and others, "Rethinking the progress bar", 2007). The old card sat at 99% for minutes.

- **No card for the first second**, as a normal open takes half a second.
- **The title**: "Downloading the voice model", then "Tuning in" (getting it ready for the iPhone's chip), with a spinner.
- **One bar for the whole wait**: the download is the first 85% (counted from the files on the phone, never full before the last file is in), tuning in the rest. Tuning in moves by time: steadily to 90% of its part at the time expected, then ever more slowly, never still and never full until it's ready. The bar glides between its once-a-second places, so it never stands still, and it never goes back.
- **The time left**, under the bar: "Working out how long…" for the first few seconds, then "About 3 minutes left", "About a minute left", "Less than a minute left", "Almost ready" in the last 15 seconds of tuning in, and "Taking longer than usual" once tuning in is 15 seconds past the time expected. It errs long so it's done early: the download's time is what's left at the speed of about the last ten seconds, rounded up to the minute, and tuning in is expected to take half as long again as it did last time on this phone (at least 10 seconds; 20 the first time; Hebrew's kept apart).
- **The steps**: "Download, Tune in, Ready", each ticked once done ("Tune in, Ready" when nothing downloads).
- **Why**, in a line: "Once only, about 600 MB, so Vesper works offline. Wi-Fi is best. Keep Vesper open." (900 MB for Hebrew), or "Your iPhone gets the voice model ready for its chip, the first time and after updates. Keep Vesper open."
- **Ready**: after a wait of 5 seconds or more, the card says "Ready" with a tick and a full bar for a moment, with a soft three-note sound (if Sounds is on) and a tap, so nobody has to watch it. The first run's line shows the time left while it downloads.
- When the keyboard opened the app, both add "When it says Ready, tap ◀ at the top left." The screen stays awake by itself until then, and while the app's own mic is listening or writing (1 Dec 2026).

A download that stops is tried again by itself, carrying on from where it stopped, after 5, 15 and 30 seconds (the card says "The download paused. Trying again…"). Only then does it ask for help: "The download is stuck. Try another Wi-Fi, then tap Try again.", or, if the download is all there and getting ready is what failed, "Vesper couldn’t get ready. Tap Try again." (On 17 Dec 2026 one stopped at 91% and the app only said it had.) Pieces left by a stopped download are deleted once the model is all there.

**Downloaded once** (19 Dec 2026): once the model is on the phone, it's loaded from the phone's own files, and a load that fails leaves them as they are and is tried again as above. A model not all there has only its missing files downloaded (21 Dec 2026): the speech library's own download got each part ready for the chip as it went, which held the card near 99% for minutes after the biggest file, and deleted any part that failed. Only the last try checks the files and downloads again any that won't load (the trace says "checking the model's files"); only then, if that fails too, is Bark 3.0 Clean used if it's still there. Before, a load that failed once on a busy iPhone deleted good files, so every so often the card said "Downloading the voice model" again.

**Ready straight away** (17 Dec 2026): getting the model ready for the iPhone's chip (the Neural Engine) takes minutes after every install. So as soon as the app opens, or the download is there, the same model is first loaded on the iPhone's main processor, with one practice reading, which takes a few seconds, and Vesper says Ready and writes with that; only then does the Neural Engine's copy start loading. (Until 31 Dec 2026 it was the other way round, with the main processor's 3 seconds later. But an app loads one model at a time, so the quick copy waited for the slow one to finish.) Once the Neural Engine's copy is ready, it's used from the next dictation and the other let go. Dictionary words are listened for (4.2) only once the Neural Engine's copy is ready, as getting that small model ready too would hold it up. On a Mac mini the main processor got ready in 3.2 seconds and then wrote 7.5 seconds of speech in 0.13 seconds, using about 12 MB more memory; the phone's trace (9.6) says "read in … on the main processor" for each dictation written that way, to check it's quick enough on a phone. If the Neural Engine's copy fails, the main processor's carries on and the Neural Engine is tried again the next time the app opens.

**Old copies cleared** (31 Dec 2026): iOS keeps the model prepared for the phone inside Vesper's own storage, over 1 GB, and after an update to Vesper or iOS prepares it again without deleting the last. So the first time a new version opens, before it loads the model, Vesper deletes the prepared copies, and keeps the one it makes next. The downloaded models, the dictionary, settings and recordings are never touched. If prepared copies ever pass 5 GB in one version, they're cleared too. With one language model Vesper should take about 2 GB; Hebrew's is another 0.9 GB.

**Talk while it gets ready** (31 Dec 2026): iOS closes the app some time after a session ends, so the next tap on the keyboard's mic loads the model again, 5 to 10 seconds at times. Nobody has to wait for that now. If the model's files were all on the phone when the app opened, it says "Ready" and "You’re live" at once, with no card and no sound, and the keyboard's mic works straight away: the recording waits for the model, which is usually there before you've finished talking. After a very short dictation the keyboard shows "Writing" for a few seconds more. If loading fails, the recording waits while Vesper tries again, and is written once that works. The card, and the keyboard's "Warming up", show only when the words really would wait: while the model downloads, in Hebrew alone (its model has no copy for the main processor), or after a load that failed.

### 9.2 The Vesper keyboard

- Switch to it with 🌐 in any app. Tap 🌐 again to go back to Apple's keyboard.
- It looks like the iPhone's own keyboard, in light and dark (8 Dec 2026): the same keys in the same places, so there's nothing to get used to. Only the bar along the top differs.
- **The bar** (56 points tall, 44 sideways), from the left:
  - **Three places** for words, as on the iPhone's own (below). Straight after a dictation, while it can still be taken back out, the first is Undo (9.4). With text selected, they give way to "✨ Change it with your voice" (9.7).
  - The **mic**: a big round button in the sunset's colours, 50 points across (40 sideways). Tap it to talk.
  - **Hold the mic** (0.4 seconds) for what's used now and then, in place of the keys: "Tell Vesper what to write" (Command Mode, 9.7; only when Apple Intelligence is on and a dictation could start), "Type my last dictation" (9.4), "Turn off the mic" (only while a session is on and nothing is being said or written), and "Tone", with the four tones by name (4.7). "Back to the keys" goes back.
- **The pages**:
  - **Letters**, shown each time the keyboard opens (numbers, in a box that asks for them): q to p, a to l, then shift, z to m and delete (hold to repeat); then 123, emoji, space and return. Shift gives one capital; two quick taps (within 0.35 seconds) turn on caps lock, until shift is tapped again. A capital comes by itself at the start of a text box, after a new line, and after . ? or ! and a space, unless the text box asks otherwise (none in email and web address boxes; every word in name boxes). The letters on the keys show as capitals when the next one will be.
  - **123** and **#+=**, with the iPhone's own numbers and marks. UK English has £ on the first and $ on the second; US English the other way round. Space or ' goes back to the letters by itself.
  - **Emoji** (8 Dec 2026), as keyboards can't open the iPhone's own: by kind, with the last 24 you used first. ABC goes back.
  - Return is blue, with a picture of what it does, where the text box says: search, go, send and so on. A 🌐 key is added on iPhones that don't show their own below the keyboard. iOS's own mic, which it draws below the keyboard on iPhones with Face ID, is left out so that only one mic shows, unless Full Access is off, when Vesper's can't listen and iOS's is the way to dictate (11 Dec 2026). Keys, the words above them and the emoji page's keys give a light tap you can feel only with "Feel the keys" on in the app, as on Apple's keyboard (off to start with since 11 Dec 2026); Vesper's own buttons (the mic, holding it, the tones, ✓ and ✕) always do. They also click, as Apple's keys do, when Keyboard Clicks is on in the iPhone's own settings (Sounds & Haptics, Keyboard Feedback); delete clicks again each time it repeats while held (17 Dec 2026). iOS plays the click only for a keyboard with Full Access.
  - What's typed on the keys is never kept or traced. Only the word being typed, the last correction, the last swiped word (with what else it could have been) and the last few dictations, watched for a word to learn (4.2), are held, in memory, until the keyboard closes. The emoji used lately are kept, in the keyboard's own settings, and so is where fingers tend to land (below): only numbers.
  - **Touches** (7 Dec 2026). A letter or mark shows above the finger as it's touched and is typed as the finger lifts, so a slip can be put right by sliding to the right key first, after holding still for 0.3 seconds (sliding straight away is a swipe, below; where swiping is off, no wait is needed). Before then, a finger must move half a key to slide: a quick tap whose finger rolls onto the next key as it lifts types the key it landed on (11 Dec 2026). And any tap lifted within 0.15 seconds types the key it landed on, however far the thumb rolled, unless it crossed two keys or more (a quick swipe): fast thumbs roll as far as a key, which dropped letters at the start of words ("Mary" came out "Ary") and typed keys next door ("eatibv") (17 Dec 2026). The pop-up and the pressed key fade as the finger lifts, so a quick tap can still be seen. When a second finger lands, the first one's letter is typed straight away, so fast typing keeps its order; a first finger that had moved far enough to look like a swipe was a tap, as nobody swipes while the other thumb taps. Space, return and the rest also act on lifting, unless the finger has moved well away; shift, delete and the page keys act the moment they're touched. There are no gaps between keys: a tap between two keys types the nearer one, as on Apple's keyboard (until 17 Dec 2026 it typed nothing, which lost letters when typing fast). iOS's delay on touches near the screen edges (for its own swipes) is turned off, so q, a, p and l are as quick as the rest (1 Dec 2026, after the letters were found slower than Apple's keyboard in testing).
  - **Holding space moves the cursor** (11 Dec 2026), as on Apple's keyboard. Hold space for 0.4 seconds: a light tap, the keys go blank, and the cursor follows the finger, a letter for every 9 points across and a line for every 28 up or down, even once the finger leaves the space bar. Lifting brings the keys back and types nothing; other fingers type nothing meanwhile. iOS only tells a keyboard the text either side of the cursor, not where a long paragraph wraps onto the next line, so up and down go to the same place on the line above or below where the text has new lines, and within one long paragraph move by about a line's worth of letters (the keyboard's width over 9.5, at least 20). iOS often gives a keyboard only part of the text, so past what it can see a line is that many letters too, and the text box stops the cursor at its start and end. The text is read when the cursor starts moving and then moved along with it, as iOS can be a move behind; it's read again past what was seen, and after the first move when text was selected. An emoji counts as one letter. A finger iOS loses without saying is let go when the next one lands, so the keys can't stay blank. Works on the letters, 123 and #+= pages.
  - **Smart keys** (7 Dec 2026). The letter likely to come next gets a bigger touch area, which can't be seen: after "th", a touch on the edge between r and e types e. Since 17 Dec 2026 the word or two before count too, for a word's first letter as well: after "The quick brown fo", a touch on the edge between x and c types x, and after "Thank", one between t and y types y. The middle of a key always types that key's letter. Not in email and web address boxes.
  - **Where fingers land** (11 Dec 2026). Most people tap a little below what they aim for, and thumbs a little towards the middle, by an amount that differs from person to person. As on Apple's keyboard, the keys learn it: each word typed right on the keys (a listed word, left as typed) shows how far each touch was from its key's middle, and touches are then moved back by that much, at most a quarter of a key, for each of nine parts of the keys (three rows, each left, middle and right). It counts in full after 60 touches in a part. Only those averages are kept, in the keyboard's own settings: never a letter or a word. Only touches that land on a letter are moved, and only onto another letter, so space, return and delete never are. Only on the letters page with the iPhone upright, and only where autocorrect is on, as that's where it goes on learning.
  - **Autocorrect** (7 Dec 2026). At a space, return or a mark, a mistyped word becomes the one most likely meant ("hte" to "the", "im" to "I'm"), going by which keys are close together and how common each word is, and, since 17 Dec 2026, how often each word comes after the word or two before ("around the woeld" becomes "world", not "would", and "The quick nrown" becomes "brown"). Delete straight afterwards puts back what was typed, that once, and the bar asks whether to add it to your dictionary (4.2); typed again later, it's corrected again unless you added it (17 Dec 2026: before, one delete, often only meant for the space, left "cant" uncorrected until the keyboard was closed). Tapping what was typed, in quotes on the bar, keeps that word as it is while the keyboard is open. It only changes a word typed entirely on these keys, never a dictated one, nor one with a capital in the middle of a sentence unless it's very sure. Real words are left alone, as are the word list, names in Contacts and words the iPhone's own spelling checker knows; the iPhone's text replacements ("omw") work. UK or US spelling follows the app's choice. Rude words are never offered or corrected to. Off where the text box asks for none, in email and web address boxes, and with "Autocorrect (keyboard)" off in the app.
    - Since 17 Dec 2026, as Apple's keyboard does: two letters swapped round in a short word ("ot" to "to", "fo" to "of", "si" to "is", "ti" to "it", "ni" to "in"), and two of the commonest words run together, the space missed or a key beside it hit instead ("thisis" and "thisnis" to "this is", "Iwant" to "I want"). Only pairs people really write are split, so a slip in one word stays one word ("theit" to "their", not "the it"), and names and words of their own aren't ("tobias", "audiobook").
    - **Contractions from the words around them** (17 Dec 2026). "ill", "id", "lets", "were", "well", "its", "hell", "shell", "wed" and "shed" are real words, so they're never changed by themselves. Once the next word is typed, the two words either side decide: "ill be there" becomes "I'll be there" and "I think its going" "I think it's going", while "I feel ill." and "its name" stay. Each is changed only when the contraction is at least 40 times likelier beside those words, from how often each is written in Tatoeba's sentences. Delete straight afterwards puts both words back as typed, and the word is then left alone. While a word like this is typed, the bar offers the contraction to tap.
    - **A text box a moment behind** (17 Dec 2026). A quick typist can be a letter or two ahead of what the app shows; the keyboard goes by the letters it typed itself, so a word is still corrected ("cant" to "can't") and a picked suggestion replaces the whole word.
  - **Swiping** (7 Dec 2026). Slide one finger through a word's letters and lift: the word is typed with a space after it, and one in front if it needs one. A blue line follows the finger. A double letter needs only one pass ("helo" for "hello"). The bar then shows up to three other words it could have been; tapping one swaps it. Delete straight afterwards takes the whole word out, and a full stop or comma takes the space back. A word half typed on the keys is finished first, corrected if need be. Shift gives the swiped word a capital, caps lock writes it all in capitals, and the start of a sentence gets its capital as usual. It knows the keyboard's own words, the word list and names in Contacts, in UK or US spelling, and never types rude words. A swipe that spells no word types the letter it started on, rather than nothing. It works with "Autocorrect (keyboard)" off too, but not in email, web address and password boxes.
  - **Word suggestions** (7 Dec 2026). While you type, the bar shows up to three words, laid out as Apple's are since 17 Dec 2026: what was typed in quotes on the left (tap it to keep it), the likeliest word in the middle (the correction, highlighted, when one is coming), and the next likeliest on the right. Tapping one types it and a space; a full stop or comma next takes that space back. Two quick spaces after a word make a full stop. All are off wherever autocorrect is, apart from the other words after a swipe.
  - **Next words** (8 Dec 2026). Between words, the bar offers the three likeliest to come next: "How are" offers "you". At the start of a sentence, it's words that start one. They go by the last word or two, the same for everyone: nothing is learnt from what you type.
- **What the bar says** instead of words:
  - Until you type, where there are no words to offer: "Tap the mic to start" with no session, and "Tap the mic to talk. Hold it for more." with one.
  - Until you type, while the model is still getting ready: "Warming up. Keep Vesper open for a minute" Talking still works; the text comes once the model is ready.
  - Writing, if the speech model is still getting ready: a spinner and "Got it. Open Vesper to finish warming up and it’ll type"
  - For a few seconds after a dictation: "Didn't catch that. Try again?" or what went wrong.
  - Without Full Access: "Turn on Full Access to talk. Open Vesper to see how"
- **Listening** (8 Dec 2026). While you talk, the bar and keys give way to this, the same size and straight on the keyboard's own background, so nothing on screen moves:
  - Across the middle, below the buttons, 31 bars in the sunset's colours. Each sound you make runs out from the middle to both ends as you make it, and silence is a flat row of dots. Loud means for this voice in this room, so a quiet voice moves them as much as a loud one, and a fan or traffic doesn't. While Whisper is on they turn a soft lilac.
  - ✕ at the top left throws the recording away, ✓ at the top right finishes, both as big as the mic.
  - **Whisper** (17 Dec 2026) is between them, at the top in the middle: a capsule with the wind symbol, like a switch in Control Centre. Off, it's white (dark grey at night) and says "Whisper", the symbol in plum (lilac at night). On, it's filled with the dusk colours, violet to plum, and says "Whispering" in white (at night, lilac with night-blue words), with a soft shadow. Tapping it turns Whisper on or off until the mic goes off, and Automatic can fill it in by itself, with "Heard you whisper" under it for 2 seconds (3.4).
  - In Command Mode, "Say what to do" with ✨ is there instead, as a whisper button would get in the way of the instruction. A message that comes up while you talk (such as what went wrong) also takes its place for its few seconds, so it can be read.
  - Under the bars, the last few words you said, a second or two behind; until then, "Tap ✓ when you're done". They're only to look at: nothing is typed until you finish, and the finished text can differ. None in Command Mode, or with Type as I speak, which types them.
  - Below them, the four tones by name (4.7). Tap one at any point while you talk and the whole dictation is written that way. Not in Command Mode.
  - At the bottom, small and grey after a glowing dot, what Vesper's doing: "Listening" (in Command Mode too). It's in the middle of the row with the globe, on iPhones that show one there.
  - While it's written out, the bars settle and the line at the bottom says "Writing" (or "Thinking" in Command Mode). ✕, ✓ and Whisper go, as there's nothing to tap. Then the keys come back.
  - With Reduce Motion on in iOS, the bars grow and shrink where they are, and the change is a fade.
  - The dots are there from the first moment, and the bars start moving again each time the keyboard is back on screen (after Vesper opened, or the phone was locked). Once they go, the keyboard's trace notes how often they were drawn ("the bars moved: drawn 180 times in 3.0 s", or "the bars didn’t move"), only as numbers, so a time they didn't show can be looked into (9 Dec 2026).
- **Sounds** (8 Dec 2026): two soft notes going up as it starts listening, and down as you finish. None when a recording is thrown away, or while Whisper is on (3.4), where they would drown out the voice: never on Always, and on Automatic the start sound plays until a whisper's been heard in the session, but not the finishing one once it has. Tapping Whisper on part way through also leaves out the finishing one. "Sounds" in the app turns them off. Your finished words land with a tap you can feel.

### 9.3 Keyboard sessions

- A session means Vesper's microphone is on, so Talk works straight from the keyboard. iOS shows the orange dot at the top of the screen while it's on.
- Starting one: tap the mic when there's no session. The Vesper app opens, turns the microphone on and says "You’re live. Tap ◀ at the top left to jump back." Back in your app, tap the mic.
- Sound heard during a session is thrown away straight away, unless Talk was tapped.
- It ends by itself 10 minutes after the last dictation, never in the middle of one. "Keep the mic ready" in the app's Settings (9 Dec 2026) makes that 1 hour, or never by itself, so the mic opens the app less often; the orange dot shows all the while, and it uses a little more battery. A change counts from the last dictation, so a shorter choice can end a session straight away. "Turn off the mic" on the keyboard (hold the mic, 9.2), or "Turn off" in the app, ends it straight away; the keyboard then says "Mic off. Tap it to start again". A phone call, or anything else that takes the microphone, also ends it; a dictation in progress is written out first.
- If the microphone stops without warning, the app starts it again within 2 seconds, or ends the session so the keyboard knows.
- iOS can close the app in the background (more likely in Low Power Mode). The keyboard notices within 6 seconds and goes back to "Tap the mic to start".
- Music and podcasts keep playing during a session, so they can end up in a dictation.
- **The Dynamic Island and Lock Screen** (8 Dec 2026) show a session while it's on: a few of the stars with a microphone, or how long it's been listening. Press and hold the island, or look at the Lock Screen, for when the microphone goes off by itself ("On until you turn it off" if it doesn't) and a button: turn it off, or ✓ to finish while it's listening. Never any words. If iOS closes the app, it says "Vesper is off", within 15 minutes however long the mic is kept ready: while the app runs it tells the island again before then. iOS ends these after 8 hours; the microphone stays ready. They can be turned off in Settings, Vesper, Live Activities.

### 9.4 Talking from the keyboard

- Tap the mic to start and ✓ to finish; the text is typed where the cursor is. ✕ throws the recording away.
- Undo (the first place in the keyboard's bar, straight after a dictation) takes the last dictation back out, as long as the cursor is still straight after it; otherwise it says "Nothing to undo". After Command Mode it also puts back the text that was selected.
- "Type my last dictation" (hold the mic, 9.2) types it where the cursor is now (with the same spacing as a dictation), for when it landed in the wrong place; "No dictation yet" if there's none. Undo can take it back out.
- Snippets, "new line", "new paragraph" and the tones (4.5 to 4.7) work as on the Mac. "Press enter" at the end types a Return after the text, which sends in apps where Return sends; that dictation can't be undone.
- A space goes after the text, and before it too if it would otherwise join the word or punctuation in front. No space after an opening bracket or quote, @, # or /.
- Only the keyboard that started a dictation types it, once. If the keyboard closes before the text is ready, the text isn't typed anywhere; it's in Recent in the app.
- If the keyboard closes while listening, Vesper keeps listening. The next time the keyboard opens it shows Listening; tap ✓ and the text is typed there.
- A recording stops by itself after 15 minutes and is written out as usual.
- The screen stays on while the keyboard shows "Listening" or "Writing" (added 1 Dec 2026), as you don't touch it while you talk and Auto-Lock would turn it off mid-sentence. iOS gives keyboards no proper way to do this, so the keyboard tries two: the idle timer, through the app object (as for opening the app), and a tiny silent video, too small and faint to see, as playing video keeps the screen on. It's silent and mixes with other sound, so music and the microphone carry on. The trace says which started. On an iPhone 16 (iOS 27) both started and the screen stayed on through a minute's dictation with Auto-Lock at 30 seconds (1 Dec 2026); it stayed on with an iPhone 15 (iOS 26) too. If the screen does turn off, Vesper keeps listening: unlock, and tap ✓.
- **Type as I speak** (added 18 Nov 2026, off to start with, in the app's Settings): the keyboard types your words while you talk, a second or two behind, as on the Mac (2.9). The app reads the whole recording again about once a second and the keyboard types new words and corrects the last few. When you tap ✓, the keyboard makes what it typed match the finished text. If you move the cursor or type while it's going, it stops typing for that dictation, leaves what's there, and says the whole dictation is in Recent in the app. Not for the app's own Talk button or Command Mode. It needs the whole dictation for the AI tidy-up, so ticking it unticks AI tidy-up, and the "no wait, I mean" fix is off while it's on, as on the Mac. If the keyboard is closed and opened again while you talk, the new one doesn't type live; at ✓ it says the whole dictation is in Recent in the app, rather than type it on top of the part already typed. Whisper mode works with it: once a whisper's heard, the readings after it are made louder.

### 9.5 Setting up on iPhone

The **first run** (8 Dec 2026) fills the screen the first time Vesper opens, in the logo's dusk colours with the Milky Way moving. One thing on each screen, a line along the top for how far you've got, and a way back. Since 9 Dec 2026 the keyboard is its heart and there's no Skip in the corner: the set-up screens move on by themselves once done, so Skip only let people leave without a working keyboard. The screens where someone may want to stop have a quiet "Not now" under the main button instead, as Apple's review expects a way into the app without them:

- **Welcome**: "Talk. Vesper types.", and Let's go. The speech model starts downloading here, and until it's ready a line at the bottom of the first screens says "Downloading in the background. Wi-Fi is best for this bit."
- **First, your mic**: Continue, then iOS's own question (Apple's review prefers "Continue" to "Allow" before it). If it was refused, Open Settings. Not now.
- **Add the Vesper keyboard**: three steps (open Settings and tap Keyboards, turn on Vesper, turn on Allow Full Access) that tick once Vesper is on, and Open Settings. Not now.
- Each of those ticks itself once done and the next screen comes; either is left out if it's done already.
- **Switch to Vesper**: a text box with the keyboard up, and "Hold 🌐 under the keys and pick Vesper." It ticks itself when the keyboard comes up with Full Access, which iOS only reveals then. The microphone session (9.3) starts here, so the mic listens straight away. Not now.
- **Tuning in**: only if the speech model still isn't ready by now, with a timer, or "Downloading the voice model: About 3 minutes left" while it downloads (21 Dec 2026). If it can't be downloaded, it says so, with Try again. Not now.
- **Practice**: a message, an email (saying "new paragraph") and a whisper (made louder whatever the setting, just for that screen; on Automatic it then says Vesper notices when you whisper from now on). Each shows a sentence to say. "Next" comes once there's anything in the box; what it says isn't checked. The cross in the top corner leaves it. Without the keyboard or the speech model there's no practice.
- **You're in!**: "Anywhere you type: hold 🌐, pick Vesper, tap the mic and talk.", how long the mic stays ready, and Start talking. If the microphone or keyboard wasn't finished, it's **Almost there**, says to finish from Home, and the button is Got it.

Until the microphone is allowed and the keyboard has opened with Full Access, Home has a "Finish setting up" card ("Add the Vesper keyboard to talk in any app.", with Add the keyboard, or Turn on the mic first). It carries on with the first run at the first thing still to do.

Closing the app midway carries on from the same screen (from "Switch to Vesper", if it was in the practice). If the keyboard in another app opens Vesper, the first run gets out of the way until the app next starts. People who had Vesper before it existed don't get it; "Walk me through it" in the app's Settings runs it again. Started from the app like this, or from Home's card, it has a cross in the top corner that closes it from any screen, so going through it again never holds anyone in (9 Dec 2026). The run that opens by itself has the cross only on the practice, as the keyboard works by then; its set-up screens have Not now. Closing counts as finished, so it doesn't open by itself again, and turns off the mic session if the first run started it; Home's card stays until the keyboard works.

By hand, or for a build of your own:

1. Install from a Mac with `./scripts/install-phone.sh`, with the iPhone plugged in or on the same Wi-Fi. For another iPhone, pass its id: `./scripts/install-phone.sh <id>`. The first time, that phone taps Trust for the Mac and turns on Developer Mode (Settings, Privacy & Security), and the install adds it to the Apple team. An iPhone without Apple Intelligence (an iPhone 15, say) dictates as usual, without the AI tidy-up, Command Mode or the "no wait" fix. (First done for an iPhone 15 on 1 Dec 2026.)
2. Open Vesper, allow the microphone, and wait for "Ready".
3. In the app, tap Settings, then "Open Settings", then Keyboards, and turn on Vesper and Allow Full Access. Full Access lets the keyboard and app share a few small files; Vesper's keyboard sends nothing online.

### 9.6 The phone's trace

The app and the keyboard each keep a list of their last 200 events with times ("sent start", "typed 84 characters"), never the words. It lives in their shared folder on the phone, so it can be read from the Mac when something goes wrong.

**Copy timings** (31 Dec 2026), under Feedback in the app's Settings, copies both lists, with Vesper's version, the iOS version, the free space and how much Vesper uses, to paste into a message: a TestFlight or App Store copy's files can't be read from a Mac. Nothing is sent by itself, and it never has your words.

### 9.7 Command Mode from the keyboard

- Select some text and the keyboard's bar says "✨ Change it with your voice": tap it. With nothing selected, hold the mic and tap "Tell Vesper what to write" (9.2). Then say what to do ("make this friendlier", "write a polite no thanks"), tap ✓. ✕ throws it away.
- The Vesper app turns what you said into the instruction and asks Apple Intelligence on the iPhone, with the same prompts, checks and 20 second limit as the Mac (2.7). While it works the keyboard says "Thinking".
- With text selected, the answer is typed in its place exactly as it comes (no spaces added); Undo puts the selected text back. If something else is selected by the time the answer comes (the cursor moved), it isn't typed: the keyboard says so and the answer is in Recent in the app. With nothing selected, the answer is typed like a dictation.
- The selected text is what iOS shares with the keyboard; some apps share none, and then it's treated as nothing selected (the answer is typed over the real selection, and Undo can't bring it back).
- The app is usually in the background while this happens. iOS limits how much a background app may ask Apple Intelligence; if it says no, the keyboard says "Apple Intelligence is busy. Try again in a moment." (On 3 Nov 2026 it answered in the background every time it was tried.)
- Answers go into Recent in the app, like dictations.

### 9.8 Listening in the keyboard (a test)

Stopped on 18 Dec 2026: on an iPhone 16, iOS closed the keyboard each time it got the speech model ready, as it needs more memory than iOS lets a keyboard use (69 MB at its peak on a Mac, the usual way; 143 MB on the main processor only, so that's no way round it). Wispr Flow opens its app once for the same reason. Instead the mic opens the app once and then stays ready (9.3); "until you turn it off" means no more jumps. The test build is left as it was, should a smaller model or a later iOS change this.

Only in a test build (`./scripts/install-phone.sh --test`), never in the one that goes to the App Store or TestFlight, as Apple could take against it. It tries doing without the jump to the Vesper app.

- With no session on, tap the mic and the keyboard itself listens, then turns the speech into text and types it. ✕, ✓, the listening view, the tones, the word list, snippets, the AI tidy-up and the "no wait" fix are as usual. No Type as I speak, Command Mode or listening for the dictionary's words (4.2).
- Whisper (3.4) works too. With no session, its button's choice and a whisper heard last until the keyboard is put away. Automatic judges each reading of the recording (the ones that show your words as you talk, and the last at ✓) rather than twice a second, so the button fills in once a reading has heard a whisper.
- With a session on (9.3), the app listens as usual, and the keyboard doesn't get itself ready, as it has little memory.
- The speech model has to get ready in the keyboard too, once after each install, and only once the app has got it ready. Until then the mic opens the app, and the bar says to keep the keyboard open for a few minutes. Before that, while the app hasn't finished getting the model ready (it says Ready sooner, as it uses the main processor meanwhile, 9.1), the bar says "Not ready to listen here yet. Leave the Vesper app open for a few minutes, then come back." (18 Dec 2026: the mic kept opening the app with nothing saying why).
- The microphone is on only between tapping the mic and ✓ or ✕, and iOS shows the orange dot. Nothing is sent online.
- A recording is 3 minutes at most. If the keyboard closes while listening, the recording is thrown away; if it closes while writing, the text is in Recent if it was finished in time. Everything written goes in Recent the next time the app is opened.
- If anything goes wrong, the mic goes back to opening the app, until iOS next closes the keyboard. iOS closes a keyboard that uses too much memory, so it only tries with enough free. After two closings without a dictation that worked, it leaves an hour before trying again, then four, 16 and a day.
- "Listen in the keyboard, without opening Vesper (a test)" in the app turns it off. On to start with.

## 10. Getting Vesper

Open source under the MIT licence since 30 Nov 2026, at github.com/JudeLewis/vesper. Called Murmur until then; at least four other Mac dictation apps had that name.

### 10.1 Download (Mac)

- Each release on GitHub has Vesper-<version>.dmg: open it and drag Vesper into Applications. It is signed with a Developer ID and checked by Apple (notarised), so there is no warning: macOS asks once whether to open an app from the internet and says Apple checked it and found nothing harmful. The first release, 0.1, came out on 1 Dec 2026, and 0.2, the first that updates itself, on 9 Dec 2026.
- Needs a Mac with Apple silicon and macOS 15 or later. The AI tidy-up, Command Mode and the "no wait" fix need macOS 26 or later with Apple Intelligence on; without it, dictation still works with the fixed rules.
- On first open, the set-up window (7.5) walks through allowing the microphone and Accessibility (7.1, 7.2), setting the 🌐 key to Do Nothing (7.3), and the speech model's download (Ultra, about 600 MB, once).
- The README's "Download for Mac" button always gets the newest release: each release also has a copy named plain Vesper.dmg, at github.com/JudeLewis/vesper/releases/latest/download/Vesper.dmg.
- **Automatic updates, from 0.2** (with Sparkle, the updater most Mac apps from outside the App Store use). About once a day Vesper reads appcast.xml from the latest GitHub release. When there's a newer version, "Install Vesper 0.3…" appears at the top of the menu (it doesn't open a window in the middle of your work; only when Vesper has just opened). Clicking it shows what's new, with Install, and Vesper restarts as the new version. Settings, the word list and the permissions are kept. "Check for updates…" checks straight away; "Check for updates automatically" in Settings turns the daily check off. Each update is signed with Vesper's own update key and must be signed with the same Developer ID, or it isn't installed. Once 0.3 is installed, each update is checked before it's unpacked, and appcast.xml itself (the list of versions and what's new) must be signed with the same key, or it's ignored (11 Dec 2026). 0.2 still takes the update to 0.3 the old way. 0.1 has no updater: it's replaced by downloading 0.2 by hand.
- Made with `./scripts/release.sh` (docs/architecture.md, "Signed with a Developer ID, and released the same way").

### 10.2 iPhone

- Free, through Apple's App Store. Decided 1 Dec 2026, so that nobody needs a Mac or Xcode. 1.0 came out on 9 Dec 2026, as Vesper Dictation (App Store id 6844033408), and is released by hand after Apple's review. TestFlight (Apple's app for trying things early) has no public link: the App Store is simpler (8 Dec 2026).
- `./scripts/release-phone.sh` builds the app and keyboard, signs them for the App Store and uploads them; TestFlight has the build a few minutes later. Builds on TestFlight last 90 days. What goes into App Store Connect (the description, the privacy answers, the notes for Apple's review) is in docs/app-store.md.
- The privacy policy Apple asks for is PRIVACY.md. Both targets carry a privacy manifest (PrivacyInfo.xcprivacy): no tracking, no data collected, and the reasons for the system calls Apple asks about (settings, file dates, free space before the model download).
- Anyone can still build it themselves with Xcode and their own Apple account (README).

### 10.3 Problems and ideas

- **Send feedback** (11 Dec 2026, a form since 17 Dec 2026): at the bottom of the iPhone app's Settings, and in the Mac's menu. It opens Vesper's feedback form (a Google Form) in the web browser, with three boxes: "What's on your mind?" (needed), "Your email, if you'd like a reply" (not needed) and "Details (Vesper fills this in on a Mac)". On the Mac, Vesper fills in the details, one a line: Vesper's version and build, the system's version and the device's model ("iOS: 27.0.1, iPhone17,3"), whether Apple Intelligence can be used, and the speech, AI tidy-up and English settings, and the languages ticked, unless English alone (4.14). Nothing else, and the person sees all of it, can delete any of it, and sends it themselves. On the iPhone the form opens with nothing filled in, a plain link to a web page, so the App Store's "Data Not Collected" stays true (decided 17 Dec 2026). No account is needed. If the Mac's browser doesn't open, the pill says "Couldn't open your web browser". From iPhone 1.2 and Mac 0.3. The form is one made for Vesper, so no one's own email address is in the app or its code.
- Reported on GitHub (Issues, "Something's wrong" form: what happened, what you expected, Mac and macOS). Shared as is: no promises of fixes or replies.
- The monthly rivals check also lists new issues.
