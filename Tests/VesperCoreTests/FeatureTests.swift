import Foundation
import Testing
@testable import VesperCore

@Suite("4.5 Snippets")
struct SnippetTests {
    let email = Snippet(trigger: "my email", text: "sam@example.com")
    let sign = Snippet(trigger: "sign off", text: "Thanks,\nSam")

    @Test func aWholeDictationBecomesTheSavedTextExactly() {
        #expect(Snippets.apply([email], to: "My email.") == "sam@example.com")
        #expect(Snippets.apply([sign], to: "Sign off!") == "Thanks,\nSam")
        #expect(Snippets.apply([email], to: "my e-mail") == "my e-mail")
    }

    @Test func insideASentenceOnlyTheTriggerIsSwapped() {
        #expect(Snippets.apply([email], to: "Send it to my email, please.") == "Send it to sam@example.com, please.")
        #expect(Snippets.apply([email], to: "My emails are full.") == "My emails are full.")
    }

    @Test func emptyOnesAreIgnored() {
        #expect(Snippets.apply([Snippet(trigger: "", text: "x"), Snippet(trigger: "hi", text: "")], to: "Hi.") == "Hi.")
    }

    @Test func savedTextIsNotChangedByTidying() {
        let address = Snippet(trigger: "my address", text: "1 color street")
        let dictation = Tidy.dictation("my address", words: [], snippets: [address], british: true)
        #expect(dictation.text == "1 color street")
    }

    @Test func triggersWithAmericanSpellingStillMatch() {
        let colour = Snippet(trigger: "my favorite color", text: "blue")
        #expect(Tidy.dictation("my favorite color", words: [], snippets: [colour], british: true).text == "blue")
    }

    @Test func apostrophesAndSymbolsMatchInsideASentence() {
        let sams = Snippet(trigger: "Sam's email", text: "sam@example.com")
        #expect(Snippets.apply([sams], to: "Send it to Sam\u{2019}s email please.") == "Send it to sam@example.com please.")
        let code = Snippet(trigger: "c++ code", text: "C++")
        #expect(Snippets.apply([code], to: "Write the c++ code now.") == "Write the C++ now.")
    }

    @Test func oneSnippetNeverChangesAnothersText() {
        let email = Snippet(trigger: "my email", text: "sam@example.com")
        let example = Snippet(trigger: "example", text: "EX")
        #expect(Snippets.apply([email, example], to: "Send to my email, for example.") == "Send to sam@example.com, for EX.")
    }

    @Test func roundTripsAsData() {
        #expect(Snippets.decode(Snippets.encode([email, sign])) == [email, sign])
        #expect(Snippets.decode(Data("nonsense".utf8)) == [])
        #expect(Snippets.decode(nil) == [])
    }
}

@Suite("4.6 Spoken commands")
struct SpokenCommandTests {
    @Test func newLineAndNewParagraph() {
        #expect(SpokenCommands.lineBreaks(in: "Hello. New line. How are you?") == "Hello.\nHow are you?")
        #expect(SpokenCommands.lineBreaks(in: "Dear Sam, new paragraph, thanks for this.") == "Dear Sam,\n\nThanks for this.")
        #expect(SpokenCommands.lineBreaks(in: "Shopping. New line. Milk, new line, eggs") == "Shopping.\nMilk,\nEggs")
        #expect(SpokenCommands.lineBreaks(in: "Thanks new line") == "Thanks\n")
    }

    @Test func notInTheMiddleOfAnOrdinarySentence() {
        #expect(SpokenCommands.lineBreaks(in: "We are launching a new line of shoes.") == "We are launching a new line of shoes.")
        #expect(SpokenCommands.lineBreaks(in: "My new line manager starts today.") == "My new line manager starts today.")
    }

    @Test func capitalsInsideWordsAreKeptAfterABreak() {
        #expect(SpokenCommands.lineBreaks(in: "Hello. New line. eBay is great.") == "Hello.\neBay is great.")
        #expect(SpokenCommands.lineBreaks(in: "Hello, new line, iPhone time.") == "Hello,\niPhone time.")
    }

    @Test func onlyTheWholeCommand() {
        #expect(SpokenCommands.lineBreaks(in: "The new lines look good.") == "The new lines look good.")
        #expect(SpokenCommands.lineBreaks(in: "A renewed linen order.") == "A renewed linen order.")
    }

    @Test func pressEnterAtTheEnd() {
        #expect(SpokenCommands.pressEnter(in: "See you soon. Press enter.") == ("See you soon.", true))
        #expect(SpokenCommands.pressEnter(in: "See you soon, press return") == ("See you soon", true))
        #expect(SpokenCommands.pressEnter(in: "Press enter.") == ("", true))
        #expect(SpokenCommands.pressEnter(in: "Press enter to continue.") == ("Press enter to continue.", false))
    }

    @Test func theWholeOrder() {
        let dictation = Tidy.dictation("hi sam. new line. see you at six. press enter.", words: [], british: true)
        #expect(dictation == Dictation(text: "Hi sam.\nSee you at six.", pressEnter: true))
        #expect(Tidy.dictation("Press enter.", words: [], british: true) == Dictation(text: "", pressEnter: true))
    }

    @Test func noSpaceAfterALineBreakOrBeforeReturn() {
        #expect(Tidy.forInsertion("Hello.\n") == "Hello.\n")
        #expect(Tidy.forInsertion("Hello.", pressEnter: true) == "Hello.")
        #expect(Tidy.forInsertion("\nHello.", after: "Hi.") == "\nHello. ")
    }
}

@Suite("4.7 Tones: casual")
struct CasualTests {
    @Test func noCapitalAtTheStartAndNoFullStopAtTheEnd() {
        #expect(Tidy.casual("Sounds good to me.") == "sounds good to me")
        #expect(Tidy.casual("Are you coming?") == "are you coming?")
        #expect(Tidy.casual("Wait...") == "wait...")
    }

    @Test func someCapitalsStay() {
        #expect(Tidy.casual("I think so.") == "I think so")
        #expect(Tidy.casual("I'm on my way.") == "I'm on my way")
        #expect(Tidy.casual("NASA called.") == "NASA called")
        let words = [WordEntry(heard: "Sam", written: "Sam")]
        #expect(Tidy.casual("Sam is here.", keeping: words) == "Sam is here")
    }

    @Test func aListedNameMustBeTheWholeWord() {
        let words = [WordEntry(heard: "Jo", written: "Jo")]
        #expect(Tidy.casual("Joking aside, it works.", keeping: words) == "joking aside, it works")
        #expect(Tidy.casual("Jo, it works.", keeping: words) == "Jo, it works")
    }

    @Test func onlyWhenAskedFor() {
        #expect(Tidy.dictation("sounds good", words: [], british: true, style: .code).text == "sounds good")
        #expect(Tidy.dictation("sounds good.", words: [], british: true).text == "Sounds good.")
    }
}

@Suite("4.2 Word list: fixes and saving")
struct WordFixTests {
    @Test func aChangedNameBecomesAFix() {
        let fixes = WordFix.suggest(original: "I use wisper flow every day.", edited: "I use Wispr Flow every day.")
        #expect(fixes == [WordEntry(heard: "wisper flow", written: "Wispr Flow")])
    }

    @Test func capitalsOnlyBecomesAlwaysWriteItLikeThis() {
        let fixes = WordFix.suggest(original: "Open clocked in now.", edited: "Open Clocked In now.")
        #expect(fixes == [WordEntry(heard: "Clocked In", written: "Clocked In")])
    }

    @Test func punctuationAndBigRewritesAreIgnored() {
        #expect(WordFix.suggest(original: "Hello, there.", edited: "Hello there!").isEmpty)
        #expect(WordFix.suggest(original: "One two three four five.", edited: "Six seven eight nine ten.").isEmpty)
        #expect(WordFix.suggest(original: "Same.", edited: "Same.").isEmpty)
    }

    @Test func severalFixesOnceEach() {
        let fixes = WordFix.suggest(original: "Ask shevorn about the clockt in app.", edited: "Ask Siobhan about the Clocked In app.")
        #expect(fixes.contains(WordEntry(heard: "shevorn", written: "Siobhan")))
        #expect(fixes.contains(WordEntry(heard: "clockt in", written: "Clocked In")))
    }

    @Test func theScreensTwoBoxes() {
        #expect(WordEntry.fromForm(written: "Wispr Flow", heard: "wisper flow") == WordEntry(heard: "wisper flow", written: "Wispr Flow"))
        #expect(WordEntry.fromForm(written: " Clocked In ", heard: "") == WordEntry(heard: "Clocked In", written: "Clocked In"))
        // Write it as empty: remove the word.
        #expect(WordEntry.fromForm(written: "", heard: "basically") == WordEntry(heard: "basically", written: ""))
        #expect(WordEntry.fromForm(written: "", heard: "") == nil)
        // Wouldn't read back from words.txt.
        #expect(WordEntry.fromForm(written: "#random", heard: "") == nil)
        #expect(WordEntry.fromForm(written: "a -> b", heard: "") == nil)
    }

    @Test func removalsSurviveSaving() {
        let entries = [WordEntry(heard: "basically", written: "")]
        #expect(WordList.parse(WordList.text(for: entries)) == entries)
    }

    @Test func savingRoundTrips() {
        let entries = [WordEntry(heard: "Clocked In", written: "Clocked In"), WordEntry(heard: "wisper flow", written: "Wispr Flow")]
        #expect(WordList.parse(WordList.text(for: entries)) == entries)
        #expect(WordList.parse(WordList.text(for: [])) == [])
    }
}

@Suite("2.5 Hold Fn to talk")
struct HoldFnTests {
    private func fn(_ down: Bool) -> KeyEvent { .modifiersChanged(keyCode: 63, fnHeld: down) }

    @Test func holdStartsAndLettingGoStops() {
        var watcher = FnWatcher()
        #expect(watcher.handle(fn(true), at: 10) == .nothing)
        #expect(watcher.tick(at: 10.3) == .nothing)
        #expect(watcher.tick(at: 10.5) == .holdStarted)
        #expect(watcher.tick(at: 10.8) == .nothing)
        #expect(watcher.handle(fn(false), at: 12) == .holdEnded)
    }

    @Test func anotherKeyCancelsAHold() {
        var watcher = FnWatcher()
        _ = watcher.handle(fn(true), at: 10)
        #expect(watcher.tick(at: 10.6) == .holdStarted)
        #expect(watcher.handle(.keyDown(keyCode: 123), at: 11) == .holdCancelled)
        #expect(watcher.handle(fn(false), at: 11.2) == .nothing)
    }

    @Test func fnUsedWithAnotherKeyNeverStartsAHold() {
        var watcher = FnWatcher()
        _ = watcher.handle(fn(true), at: 10)
        _ = watcher.handle(.keyDown(keyCode: 123), at: 10.2)
        #expect(watcher.tick(at: 10.6) == .nothing)
    }

    @Test func tapsStillWorkAndNeverHold() {
        var watcher = FnWatcher()
        _ = watcher.handle(fn(true), at: 10)
        _ = watcher.handle(fn(false), at: 10.1)
        #expect(watcher.tick(at: 10.3) == .nothing)
        _ = watcher.handle(fn(true), at: 10.35)
        #expect(watcher.tick(at: 10.4) == .nothing)
        #expect(watcher.handle(fn(false), at: 10.45) == .doubleTap)
        #expect(watcher.tick(at: 10.9) == .nothing)
    }

    @Test func canBeTurnedOff() {
        var watcher = FnWatcher()
        watcher.holdToTalk = false
        _ = watcher.handle(fn(true), at: 10)
        #expect(watcher.tick(at: 11) == .nothing)
        #expect(watcher.handle(fn(false), at: 12) == .nothing)
    }

    @Test func escapeIsAlwaysEscape() {
        var watcher = FnWatcher()
        _ = watcher.handle(fn(true), at: 10)
        #expect(watcher.tick(at: 10.6) == .holdStarted)
        #expect(watcher.handle(.keyDown(keyCode: 53), at: 11) == .escape)
    }

    @Test func holdRulesInTheFlow() {
        var flow = DictationFlow()
        #expect(flow.holdStarted() == .startRecording)
        #expect(flow.heldOpen)
        #expect(flow.holdEnded() == .stopAndTranscribe)
        #expect(!flow.heldOpen)
        flow.finished()

        // A hold during a double-tap dictation does nothing, and letting go doesn't stop it.
        #expect(flow.toggle() == .startRecording)
        #expect(flow.holdStarted() == .nothing)
        #expect(flow.holdEnded() == .nothing)
        #expect(flow.phase == .recording)

        // Escape or another key during a hold throws it away.
        _ = flow.cancel()
        #expect(flow.holdStarted() == .startRecording)
        #expect(flow.holdCancelled() == .cancelRecording)
        #expect(flow.phase == .idle)
        #expect(flow.holdEnded() == .nothing)
    }

    @Test func theGlobeKeysOwnPressDoesNotCancel() {
        var watcher = FnWatcher()
        _ = watcher.handle(fn(true), at: 10)
        _ = watcher.handle(.keyDown(keyCode: 179), at: 10.01)
        #expect(watcher.tick(at: 10.6) == .holdStarted)
    }
}

@Suite("2.6 Music down while listening")
struct DuckingTests {
    @Test func dropsToAQuarter() {
        #expect(Ducking.lowered(from: 0.8) == 0.2)
    }

    @Test func putsItBackOnlyIfUntouched() {
        #expect(Ducking.shouldRestore(current: 0.2, lowered: 0.2))
        #expect(Ducking.shouldRestore(current: 0.21, lowered: 0.2))
        #expect(!Ducking.shouldRestore(current: 0.5, lowered: 0.2))
    }
}

@Suite("9.4 Talking from the keyboard: undo and Return")
struct KeyboardExtrasTests {
    @Test func undoTakesTheLastDictationBackOut() {
        var last = LastTyped()
        last.typed("Hello there. ")
        #expect(last.undo(before: "Hi. Hello there. ") == LastTyped.Undo(delete: 13, retype: ""))
        #expect(last.undo(before: "Hi. Hello there. ") == nil)
    }

    @Test func undoWorksWhenIOSShowsOnlyTheEnd() {
        var last = LastTyped()
        last.typed("Hi Sam\nSee you at six. ")
        #expect(last.undo(before: "See you at six. ")?.delete == 23)
        last.typed("Hello there. ")
        #expect(last.undo(before: ". ") == nil)
    }

    @Test func undoDoesNothingIfTheTextChanged() {
        var last = LastTyped()
        last.typed("Hello there. ")
        #expect(last.undo(before: "Hello there. And more") == nil)
        #expect(last.undo(before: nil) == nil)
    }

    @Test func pressEnterIsPassedOn() {
        let result = PhoneResult(id: 3, text: "On my way.", pressEnter: true)
        #expect(KeyboardLink.delivery(of: result, waitingFor: 3) == .type("On my way.", pressEnter: true))
        let onlyEnter = PhoneResult(id: 4, text: "", pressEnter: true)
        #expect(KeyboardLink.delivery(of: onlyEnter, waitingFor: 4) == .type("", pressEnter: true))
    }

    @Test func olderFilesWithoutTheNewFieldsStillRead() throws {
        let old = #"{"id":5,"kind":"start"}"#
        let request = try JSONDecoder().decode(KeyboardRequest.self, from: Data(old.utf8))
        #expect(request == KeyboardRequest(id: 5, kind: .start))
    }
}

@Suite("4.7 Tones: on iPhone")
struct ToneTests {
    @Test(arguments: Tone.allCases)
    func eachIsDescribedInItsOwnTone(tone: Tone) {
        #expect(tone.write(tone.line) == tone.line)
        #expect(tone.write(tone.styledName) == tone.styledName)
    }

    @Test func theFour() {
        #expect(Tone.allCases.map(\.name) == ["Polished", "Relaxed", "Low-key", "Bright"])
        #expect(Tone.allCases.map(\.styledName) == ["Polished.", "Relaxed", "low-key", "Bright!"])
        #expect(Tone.allCases.map(\.shortSample) == ["See you at six.", "See you at six", "see you at six", "See you at six!"])
        #expect(Set(Tone.allCases.map(\.sample)).count == 4)
    }

    @Test func staysUntilItIsChanged() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "vesper-tone-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = LinkStore(folder: folder)
        #expect(store.tone() == .polished)
        store.save(.lowKey)
        #expect(LinkStore(folder: folder).tone() == .lowKey)
    }
}

@Suite("4.7 Tones: for each app on the Mac")
struct WritingStyleTests {
    @Test func messagesAndWhatsAppStartRelaxed() {
        let styles = AppStyles(saved: nil)
        #expect(styles.style(for: "com.apple.MobileSMS") == .relaxed)
        #expect(styles.style(for: "net.whatsapp.WhatsApp") == .relaxed)
        #expect(styles.style(for: "com.apple.Notes") == .normal)
        #expect(styles.style(for: nil) == .normal)
    }

    @Test func savedStylesAndTheOldCasualListAreRead() {
        #expect(AppStyles(saved: ["com.apple.Notes": "asSaid"]).style(for: "com.apple.Notes") == .asSaid)
        #expect(AppStyles(saved: ["com.apple.Notes": "asSaid"]).style(for: "com.apple.MobileSMS") == .normal)
        #expect(AppStyles(saved: nil, casualApps: ["com.tinyspeck.slackmacgap"]).style(for: "com.tinyspeck.slackmacgap") == .veryCasual)
        // Casual went on 9 Dec 2026: it's Low-key now.
        #expect(AppStyles(saved: ["com.apple.MobileSMS": "casual"]).style(for: "com.apple.MobileSMS") == .veryCasual)
        var styles = AppStyles(saved: nil)
        styles.set(.normal, for: "com.apple.MobileSMS")
        #expect(styles.saved["com.apple.MobileSMS"] == nil)
        styles.set(.veryCasual, for: "com.apple.MobileSMS")
        #expect(styles.saved["com.apple.MobileSMS"] == "veryCasual")
    }

    @Test func veryCasualIsSmallLettersWithoutFullStops() {
        let names = [WordEntry(heard: "sam", written: "Sam")]
        #expect(Tidy.veryCasual("Sounds good. See you at 6 with Sam.", keeping: names) == "sounds good, see you at 6 with Sam")
        #expect(Tidy.veryCasual("I think the NHS app on my iPhone is fine. Are you coming?") == "I think the NHS app on my iPhone is fine, are you coming?")
        #expect(Tidy.veryCasual("I'm in. Great!") == "I'm in, great!")
    }

    @Test func relaxedOnlyLeavesOutTheLastFullStop() {
        #expect(Tidy.withoutLastStop("Sounds good. See you at 6.") == "Sounds good. See you at 6")
        #expect(Tidy.withoutLastStop("Are you coming?") == "Are you coming?")
        #expect(Tidy.withoutLastStop("Wait...") == "Wait...")
        #expect(Tidy.withoutLastStop("Wait\u{2026}") == "Wait\u{2026}")
        #expect(Tidy.withoutLastStop("") == "")
    }

    @Test func brightEndsWithAnExclamationMark() {
        #expect(Tidy.bright("Sounds good. See you at 6.") == "Sounds good. See you at 6!")
        #expect(Tidy.bright("Are you coming?") == "Are you coming?")
        #expect(Tidy.bright("and then") == "and then", "half a sentence")
        #expect(Tidy.bright("Great!") == "Great!")
    }

    @Test func theMacAndTheIPhoneShareNamesSymbolsAndLines() {
        #expect(WritingStyle.allCases.map(\.name) == ["Polished", "Relaxed", "Low-key", "Bright", "As said", "Code"])
        #expect(Set(WritingStyle.allCases.map(\.symbol)).count == WritingStyle.allCases.count)
        #expect(WritingStyle.allCases.filter(\.isMacOnly) == [.asSaid, .code])
        // The iPhone's four are the Mac's first four, word for word.
        #expect(Tone.allCases.map(\.style) == WritingStyle.allCases.filter { !$0.isMacOnly })
        for tone in Tone.allCases {
            #expect(tone.line == tone.style.line)
            #expect(tone.symbol == tone.style.symbol)
        }
    }

    @Test func theStyleIsUsedInTheWholeOrder() {
        #expect(Tidy.dictation("Sounds good. See you soon.", words: [], british: true, style: .veryCasual).text == "sounds good, see you soon")
        #expect(Tidy.dictation("Sounds good.", words: [], british: true, style: .code).text == "sounds good")
        #expect(Tidy.dictation("Sounds good. See you soon.", words: [], british: true, style: .relaxed).text == "Sounds good. See you soon")
        #expect(Tidy.dictation("Sounds good. See you soon.", words: [], british: true, style: .bright).text == "Sounds good. See you soon!")
        #expect(Tidy.dictation("Sounds good.", words: [], british: true, style: .normal).text == "Sounds good.")
        #expect(!WritingStyle.asSaid.usesAI && WritingStyle.veryCasual.usesAI)
    }
}
