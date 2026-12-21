import Foundation
import Testing
@testable import VesperCore

@Suite("2.7 Command Mode")
struct CommandModeTests {
    private func fn(_ down: Bool, control: Bool = false) -> KeyEvent { .modifiersChanged(keyCode: 63, fnHeld: down, controlHeld: control) }
    private func control(_ down: Bool, fn: Bool) -> KeyEvent { .modifiersChanged(keyCode: 59, fnHeld: fn, controlHeld: down) }

    @Test func fnThenControlHeldStartsCommandMode() {
        var watcher = FnWatcher()
        _ = watcher.handle(fn(true), at: 10)
        #expect(watcher.handle(control(true, fn: true), at: 10.1) == .nothing)
        #expect(watcher.tick(at: 10.6) == .commandHoldStarted)
        #expect(watcher.handle(control(false, fn: true), at: 11) == .nothing)
        #expect(watcher.handle(fn(false), at: 12) == .holdEnded)
    }

    @Test func controlThenFnHeldStartsCommandModeToo() {
        var watcher = FnWatcher()
        _ = watcher.handle(control(true, fn: false), at: 10)
        _ = watcher.handle(fn(true, control: true), at: 10.1)
        #expect(watcher.tick(at: 10.7) == .commandHoldStarted)
    }

    @Test func controlFnTapsNeverDoubleTap() {
        var watcher = FnWatcher()
        _ = watcher.handle(fn(true, control: true), at: 10)
        _ = watcher.handle(fn(false, control: true), at: 10.1)
        _ = watcher.handle(fn(true), at: 10.3)
        #expect(watcher.handle(fn(false), at: 10.4) == .nothing)
    }

    @Test func otherKeysStillCancel() {
        var watcher = FnWatcher()
        _ = watcher.handle(fn(true, control: true), at: 10)
        #expect(watcher.tick(at: 10.6) == .commandHoldStarted)
        #expect(watcher.handle(.keyDown(keyCode: 0), at: 11) == .holdCancelled)
    }

    @Test func controlDuringAnOrdinaryHoldThrowsItAway() {
        var watcher = FnWatcher()
        _ = watcher.handle(fn(true), at: 10)
        #expect(watcher.tick(at: 10.6) == .holdStarted)
        #expect(watcher.handle(control(true, fn: true), at: 11) == .holdCancelled)
    }

    @Test func canBeTurnedOffWithoutAffectingHoldToTalk() {
        var watcher = FnWatcher()
        watcher.commandMode = false
        _ = watcher.handle(fn(true, control: true), at: 10)
        #expect(watcher.tick(at: 10.6) == .nothing)
        _ = watcher.handle(fn(false), at: 11)
        _ = watcher.handle(fn(true), at: 20)
        #expect(watcher.tick(at: 20.6) == .holdStarted)
    }

    @Test func promptWithAndWithoutSelectedText() {
        #expect(CommandMode.prompt(instruction: "Make this friendlier.", selection: "Send it.") == "Instruction: Make this friendlier.\n\nText:\nSend it.")
        #expect(CommandMode.prompt(instruction: "A polite no thanks.", selection: nil) == "Write this: A polite no thanks.")
        #expect(CommandMode.prompt(instruction: "A polite no thanks.", selection: "  \n") == "Write this: A polite no thanks.")
    }

    @Test func britishSpellingOnlyWhenTicked() {
        #expect(CommandMode.instructions(british: true).contains("British"))
        #expect(!CommandMode.instructions(british: false).contains("British"))
        let reply = "My favorite color is gray."
        #expect(CommandMode.finish(reply: reply, words: [], british: true, replacingSelection: true) == "My favourite colour is grey.")
        #expect(CommandMode.finish(reply: reply, words: [], british: false, replacingSelection: true) == reply)
    }

    @Test func newTextGetsASpaceAfterIt() {
        #expect(CommandMode.finish(reply: "Thanks, but I'll pass.", words: [], british: true, replacingSelection: false) == "Thanks, but I'll pass. ")
        #expect(CommandMode.finish(reply: "Thanks.", words: [], british: true, replacingSelection: true) == "Thanks.")
        let words = [WordEntry(heard: "wisper flow", written: "Wispr Flow")]
        #expect(CommandMode.finish(reply: "\"I use wisper flow.\"", words: words, british: true, replacingSelection: true) == "I use Wispr Flow.")
    }

    @Test func extrasAroundTheReplyAreTakenOff() {
        #expect(CommandMode.clean("Here is the friendlier version:\nCould you send it?") == "Could you send it?")
        #expect(CommandMode.clean("\"Could you send it?\"") == "Could you send it?")
        #expect(CommandMode.clean("```text\nline one\nline two\n```") == "line one\nline two")
        #expect(CommandMode.clean("He said \"hi\" and \"bye\"") == "He said \"hi\" and \"bye\"")
        #expect(CommandMode.clean("Here is why: it works.") == "Here is why: it works.")
        #expect(CommandMode.clean("Dear [Name],\n\nI can't come.\n\nKind regards,\n\n[Your Name]") == "I can't come.\n\nKind regards,")
        #expect(CommandMode.clean("See section [2] of the long document for the details.") == "See section [2] of the long document for the details.")
    }
}

@Suite("2.8 Paste again")
struct PasteAgainTests {
    @Test func controlCommandVOnly() {
        #expect(Shortcuts.isPasteAgain(keyCode: 9, command: true, control: true, option: false, shift: false))
        #expect(!Shortcuts.isPasteAgain(keyCode: 9, command: true, control: false, option: false, shift: false))
        #expect(!Shortcuts.isPasteAgain(keyCode: 9, command: true, control: true, option: true, shift: false))
        #expect(!Shortcuts.isPasteAgain(keyCode: 8, command: true, control: true, option: false, shift: false))
    }
}

@Suite("3.2 Getting ready: the model downloaded once")
struct ModelLoadTests {
    /// A downloaded model is loaded from its files, so a load that fails never deletes them and
    /// downloads 600 MB again (19 Dec 2026). Only the last try checks them and fetches any that
    /// won't load; a model not all there has only its missing files downloaded.
    @Test func aDownloadedModelIsLoadedFromItsFiles() {
        #expect(ModelLoad.way(downloaded: true, lastTry: false) == .fromFiles)
        #expect(ModelLoad.way(downloaded: true, lastTry: true) == .repair)
        // Not all there: only the missing files are downloaded, and none deleted (21 Dec 2026).
        #expect(ModelLoad.way(downloaded: false, lastTry: false) == .fetch)
        #expect(ModelLoad.way(downloaded: false, lastTry: true) == .fetch)
    }

    /// The Mac tries once more after a short wait, and only that try checks the files. Not after a
    /// load let go of on purpose, for another language.
    @Test func theMacTriesOnceMore() {
        #expect(!ModelLoad.isLastMacTry(0))
        #expect(ModelLoad.isLastMacTry(1))
        #expect(ModelLoad.macTriesAgain(after: 0, cancelled: false))
        #expect(!ModelLoad.macTriesAgain(after: 0, cancelled: true))
        #expect(!ModelLoad.macTriesAgain(after: 1, cancelled: false))
        #expect(ModelLoad.macRetryWait <= .seconds(10))
    }
}

@Suite("3.3 The microphone")
struct MicChoiceTests {
    let builtIn = Microphone(uid: "built-in", name: "MacBook Air Microphone", isBuiltIn: true)
    let usb = Microphone(uid: "usb", name: "Yeti", isBuiltIn: false)
    let zoom = Microphone(uid: "zoom", name: "ZoomAudioDevice", isBuiltIn: false, isVirtual: true)

    @Test func theChosenMicWhenItIsThere() {
        #expect(MicChoice.pick(from: [builtIn, usb], chosen: "usb", lidClosed: false, defaultIsBuiltIn: true) == usb)
        #expect(MicChoice.pick(from: [builtIn, usb], chosen: "built-in", lidClosed: true, defaultIsBuiltIn: true) == builtIn)
    }

    @Test func automaticLeavesItToTheMac() {
        #expect(MicChoice.pick(from: [builtIn, usb], chosen: nil, lidClosed: false, defaultIsBuiltIn: true) == nil)
    }

    @Test func anUnpluggedChoiceFallsBack() {
        #expect(MicChoice.pick(from: [builtIn], chosen: "usb", lidClosed: false, defaultIsBuiltIn: true) == nil)
    }

    @Test func lidShutAvoidsTheBuiltInMic() {
        #expect(MicChoice.pick(from: [builtIn, usb], chosen: nil, lidClosed: true, defaultIsBuiltIn: true) == usb)
        #expect(MicChoice.pick(from: [builtIn], chosen: nil, lidClosed: true, defaultIsBuiltIn: true) == nil)
    }

    @Test func lidShutLeavesAGoodDefaultAlone() {
        // The Mac already uses AirPods or another external mic: keep it.
        #expect(MicChoice.pick(from: [builtIn, usb], chosen: nil, lidClosed: true, defaultIsBuiltIn: false) == nil)
    }

    @Test func softwareMicsAreNeverPickedAutomatically() {
        #expect(MicChoice.pick(from: [builtIn, zoom, usb], chosen: nil, lidClosed: true, defaultIsBuiltIn: true) == usb)
        #expect(MicChoice.pick(from: [builtIn, zoom], chosen: nil, lidClosed: true, defaultIsBuiltIn: true) == nil)
        // Chosen by hand, it's used.
        #expect(MicChoice.pick(from: [builtIn, zoom], chosen: "zoom", lidClosed: false, defaultIsBuiltIn: true) == zoom)
    }
}

@Suite("3.4 Whisper mode")
struct WhisperModeTests {
    @Test func quietRecordingsAreMadeLouder() {
        let quiet: [Float] = [0.01, -0.03, 0.02]
        let boosted = Loudness.boosted(quiet, maxGain: Loudness.whisperGain)
        #expect(abs(boosted.map(abs).max()! - 0.6) < 0.001)  // capped at 20 times
        let louder = Loudness.boosted([0.1, -0.3], maxGain: 20)
        #expect(abs(louder[0] - 0.3) < 0.0001 && abs(louder[1] + 0.9) < 0.0001)
    }

    @Test func loudAndSilentRecordingsAreLeftAlone() {
        #expect(Loudness.boosted([0.5, -0.95], maxGain: 20) == [0.5, -0.95])
        #expect(Loudness.boosted([0.0005, -0.0002], maxGain: 20) == [0.0005, -0.0002])
        #expect(Loudness.boosted([], maxGain: 20) == [])
    }
}

@Suite("4.8 Self-corrections")
struct SelfCorrectionTests {
    @Test func emphasisIsNotACorrection() {
        #expect(SelfCorrection.accept(original: "The flat is actually bigger than I thought.",
                                      fixed: "The flat is bigger than I thought.") == nil)
        #expect(SelfCorrection.accept(original: "Sorry I'm late, the train was delayed.", fixed: "I'm late, the train was delayed.") == nil)
        #expect(SelfCorrection.accept(original: "Let's meet at five, actually make it six.", fixed: "Let's meet at six.") != nil)
        #expect(SelfCorrection.accept(original: "Call Tom, no wait, I mean Sarah, about it.", fixed: "Call Sarah, about it.") != nil)
        #expect(SelfCorrection.accept(original: "I, no wait, we should go.", fixed: "We should go.") != nil)
    }

    /// What comes after the correction words is what was meant (17 Dec 2026: Apple's model kept the
    /// mistake and took out the correction).
    @Test func whatWasMeantIsKept() {
        let said = "Is there something where the one that's more probable based on the word, no, scratch that, based on the letters being typed is chosen?"
        #expect(SelfCorrection.accept(original: said, fixed: "Is there something where the one that's more probable based on the word, no, is chosen?") == nil)
        #expect(SelfCorrection.accept(original: said, fixed: "Is there something where the one that's more probable based on the letters being typed is chosen?") != nil)
        #expect(SelfCorrection.accept(original: "Meet at five, no wait, at six by the station.", fixed: "Meet at five by the station.") == nil)
        #expect(SelfCorrection.accept(original: "Meet at five, no wait, I meant six.", fixed: "Meet at six.") != nil, "a lead-in can go")
        #expect(SelfCorrection.afterLastCue("Five, sorry, six. No wait, seven o'clock") == ["seven", "o'clock"])
        #expect(SelfCorrection.afterLastCue("Nothing to see here.").isEmpty)
    }

    /// The mistake comes before the correction words, so a fix takes something out from there.
    @Test func theMistakeGoes() {
        let said = "The one based on the word, no, scratch that, based on the letters is chosen."
        #expect(SelfCorrection.accept(original: said, fixed: "The one based on the word, no, based on the letters is chosen.") == nil)
        #expect(SelfCorrection.accept(original: said, fixed: "The one based on the word, based on the letters is chosen.") == nil)
        #expect(SelfCorrection.accept(original: said, fixed: "The one based on the letters is chosen.") != nil)
        let long = "Is there something that if, for example, you tap between two keys, the one that's more probable based on the word, no, scratch that, based on the letters is chosen"
        #expect(SelfCorrection.accept(original: long, fixed: "Based on the letters, is chosen.") == nil, "not half the sentence")
        #expect(SelfCorrection.beforeLastCues(said) == ["the", "one", "based", "on", "the", "word"])
        #expect(SelfCorrection.beforeLastCues("Hi Sam. Lunch Monday, no wait, Tuesday.") == ["hi", "sam", "lunch", "monday"])
        #expect(SelfCorrection.beforeLastCues("No cues here.") == nil)
        // A later cue word used as an ordinary word doesn't stop the fix of an earlier one.
        #expect(SelfCorrection.accept(original: "Let's meet Monday, no wait, Tuesday, I'd rather go early.", fixed: "Let's meet Tuesday, I'd rather go early.")
            == "Let's meet Tuesday, I'd rather go early.")
    }

    @Test func theFixComesAfterSpellingAndBeforeSnippets() async {
        let snippet = Snippet(trigger: "my email", text: "sam@example.com")
        let seen = Box()
        let dictation = await Tidy.dictation(
            "my favorite color is red, no wait, I mean my email", words: [], snippets: [snippet], british: true
        ) { finished in
            await seen.set(finished)
            return "My favourite colour is my email."
        }
        // The AI saw British spelling, and the snippet was swapped after its fix.
        #expect(await seen.text == "My favourite colour is red, no wait, I mean my email")
        #expect(dictation.text == "My favourite colour is sam@example.com.")
    }

    /// Found 11 Dec 2026: an emoji's name after the correction stopped the fix.
    @Test func theFixSeesEmojiAsPictures() async {
        #expect(SelfCorrection.shown("Lunch on Monday. No wait, Tuesday. Laughing face emoji.") == "Lunch on Monday. No wait, Tuesday. 😂.")
        // "Literal" keeps the name as words, for the rules after the fix.
        #expect(SelfCorrection.shown("Tuesday, literal fire emoji") == "Tuesday, literal fire emoji")
        // Spoken edits, asked about in the same step, still see the names ("change fire emoji to heart emoji").
        let seen = Box()
        _ = await Tidy.dictation("That's great fire emoji. Change fire emoji to heart emoji.", words: [], british: true) { text in
            await seen.set(text)
            return nil
        }
        #expect(await seen.text == "That's great fire emoji. Change fire emoji to heart emoji.")
    }

    @Test func anEmojiTheFixLeftOutGoesBack() {
        // As Apple's model answered on 17 Dec 2026.
        #expect(SelfCorrection.accept(original: "Lunch on Monday. No wait, Tuesday. 😆", fixed: "Lunch on Tuesday.") == "Lunch on Tuesday. 😆")
        #expect(SelfCorrection.accept(original: "The 🍕 place on Monday, no wait, Tuesday.", fixed: "The place on Tuesday.")
            == "The 🍕 place on Tuesday.")
        #expect(SelfCorrection.accept(original: "Lunch on Monday, no wait, Tuesday 😆", fixed: "Lunch on Tuesday 😆") == "Lunch on Tuesday 😆")
        // One that went with the mistake stays out, even when the same emoji was said again.
        #expect(SelfCorrection.accept(original: "Pizza 🍕, no wait, pasta 🍝.", fixed: "Pasta 🍝.") == "Pasta 🍝.")
        #expect(SelfCorrection.accept(original: "See you Monday 🙂, no wait, see you Tuesday 🙂", fixed: "See you Tuesday 🙂")
            == "See you Tuesday 🙂")
    }

    @Test func anEmojiTheFixAddedOrSwappedStopsIt() {
        #expect(SelfCorrection.accept(original: "Pizza 🍕, no wait, pasta.", fixed: "Pasta 🍝.") == nil)
        #expect(SelfCorrection.accept(original: "Lunch on Monday. No wait, Tuesday. 😂", fixed: "Lunch on Tuesday. 😆") == nil)
        #expect(SelfCorrection.accept(original: "Lunch on Monday, no wait, Tuesday.", fixed: "Lunch on Tuesday 🎉.") == nil)
    }

    @Test func withNoFixTheDictationIsAsBefore() async {
        let dictation = await Tidy.dictation("hello there new line how are you", words: [], british: true) { _ in nil }
        #expect(dictation == Tidy.dictation("hello there new line how are you", words: [], british: true))
    }

    @Test func onlyAskedWhenSomeoneMightHaveCorrectedThemselves() {
        #expect(SelfCorrection.mightCorrect("Monday, no wait, I mean Tuesday."))
        #expect(SelfCorrection.mightCorrect("Send it to Sarah, actually Tom."))
        #expect(SelfCorrection.mightCorrect("In London, no, Manchester."))
        #expect(!SelfCorrection.mightCorrect("I think the plan is good."))
        #expect(!SelfCorrection.mightCorrect("I'm sorrowful about the meaning."))
        #expect(!SelfCorrection.mightCorrect("There's no way."))
    }

    @Test func aFixThatOnlyTakesWordsOutIsUsed() {
        let said = "Let's meet on Monday, no wait, I mean Tuesday at three."
        #expect(SelfCorrection.accept(original: said, fixed: "Let's meet on Tuesday at three.") == "Let's meet on Tuesday at three.")
        #expect(SelfCorrection.accept(original: said, fixed: "Output: Let's meet on Tuesday at three.") == "Let's meet on Tuesday at three.")
    }

    @Test func aFixMustKeepTheOrderAndTheLastWord() {
        // "five, sorry, six" can't become "five": the correction comes last.
        #expect(SelfCorrection.accept(original: "Five, sorry, six.", fixed: "Five.") == nil)
        #expect(SelfCorrection.accept(original: "Five, sorry, six.", fixed: "Six.") == "Six.")
        #expect(SelfCorrection.accept(original: "Five, sorry, six o'clock.", fixed: "six o'clock.") == "Six o'clock.")
        #expect(SelfCorrection.accept(original: "Five, sorry, iPhone.", fixed: "iPhone.") == "iPhone.")
        // Words moved around are not just words taken out.
        #expect(SelfCorrection.accept(original: "Ask Tom then Sarah, I mean, Sarah.", fixed: "Ask Sarah then Sarah.") == nil)
    }

    @Test func aFixMustKeepEveryNot() {
        #expect(SelfCorrection.accept(original: "We should go Monday, no wait, I don't think we should go.", fixed: "I think we should go.") == nil)
        #expect(SelfCorrection.accept(original: "We should go Monday, no wait, I don't think we should go.", fixed: "I don't think we should go.")
            == "I don't think we should go.")
    }

    @Test func aFixMustKeepCommandsAndSnippetPhrases() {
        let said = "Tell Sam Monday, no wait, Tuesday. Press enter."
        #expect(SelfCorrection.accept(original: said, fixed: "Tell Sam Tuesday.") == nil)
        #expect(SelfCorrection.accept(original: said, fixed: "Tell Sam Tuesday. Press enter.") == "Tell Sam Tuesday. Press enter.")
        let withSnippet = "Send my email, sorry, my address."
        #expect(SelfCorrection.accept(original: withSnippet, fixed: "Send address.", keeping: ["my address"]) == nil)
        #expect(SelfCorrection.accept(original: withSnippet, fixed: "Send my address.", keeping: ["my address"]) == "Send my address.")
    }

    @Test func aFixThatAddsOrRewordsIsIgnored() {
        let said = "Send it to Sarah, actually Tom."
        #expect(SelfCorrection.accept(original: said, fixed: "Please send it to Tom.") == nil)
        #expect(SelfCorrection.accept(original: said, fixed: "") == nil)
        #expect(SelfCorrection.accept(original: "Hi.", fixed: "Hi there, how are you doing today?") == nil)
    }

    @Test func thePromptAndTheFinishedTextJoinUp() {
        #expect(SelfCorrection.prompt("Call me at five.") == "Input: Call me at five.\nOutput:")
        let dictation = Tidy.dictation(finished: "Hello. New line. Bye.", words: [], british: true)
        #expect(dictation.text == "Hello.\nBye.")
    }
}

/// Holds what the fix was given, for checking.
private actor Box {
    var text: String?
    func set(_ text: String) { self.text = text }
}

@Suite("3.1 The models: fillers taken out for Ultra")
struct FillerTests {
    @Test func fillersAndTheirCommasGo() {
        #expect(Fillers.remove(from: "So, um, I realised it was late.") == "So, I realised it was late.")
        #expect(Fillers.remove(from: "Hi Sam, um, how are you?") == "Hi Sam, how are you?")
        #expect(Fillers.remove(from: "Um, so I think we should go.") == "So I think we should go.")
        #expect(Fillers.remove(from: "Can you send the uh report by Friday?") == "Can you send the report by Friday?")
        #expect(Fillers.remove(from: "It was erm. Then we left.") == "It was. Then we left.")
        #expect(Fillers.remove(from: "Um, iPhone sales are up.") == "iPhone sales are up.")
    }

    @Test func wordsThatAreOftenMeantStay() {
        #expect(Fillers.remove(from: "Ah, I see. Hmm, let me think.") == "Ah, I see. Hmm, let me think.")
        #expect(Fillers.remove(from: "To err is human.") == "To err is human.")
        #expect(Fillers.remove(from: "The umbrella is under the bed.") == "The umbrella is under the bed.")
        #expect(Fillers.remove(from: "Take him to the ER.") == "Take him to the ER.")
    }

    @Test func aFillerAfterAFullStopLetsTheNextWordStartTheSentence() {
        #expect(Fillers.remove(from: "That's fine. Um, and then we left.") == "That's fine. And then we left.")
    }

    @Test func eachHeardWordCanBeChecked() {
        #expect(Fillers.isFiller("um,"))
        #expect(Fillers.isFiller("Uh"))
        #expect(!Fillers.isFiller("umbrella"))
        #expect(!Fillers.isFiller("hmm"))
    }
}

@Suite("4.6 Spoken commands: literal and the AI tidy-up")
struct LiteralWithAITests {
    @Test func theAIGetsPlainWordsAndTheProtectionGoesBackOn() async {
        let seen = Seen()
        let dictation = await Tidy.dictation(
            "put a literal comma here new line thanks", words: [], british: true,
            fix: { _ in nil },
            tidy: { text in
                await seen.set(text)
                return "Put a comma here new line thanks."
            })
        #expect(await seen.text?.contains("\u{2060}") == false)
        #expect(dictation.text == "Put a comma here new line thanks.")
    }

    @Test func anAnswerThatLostTheProtectedWordIsNotUsed() async {
        let dictation = await Tidy.dictation(
            "say literal new line please", words: [], british: true, fix: { _ in nil },
            tidy: { _ in "Say please." })
        #expect(dictation.text.contains("new line"))
        #expect(!dictation.text.contains("\n"))
    }

    @Test func phrasesAreFoundAndProtectedAgain() {
        let protected = Literal.protect("write literal new line and literal comma")
        #expect(Literal.phrases(in: protected) == ["new line", "comma"])
        let again = Literal.protectAgain(["new line", "comma"], in: "Write new line and comma.")
        #expect(again.map(Literal.release) == "Write new line and comma.")
        #expect(again?.contains("\u{2060}") == true)
        #expect(Literal.protectAgain(["comma"], in: "Write it.") == nil)
    }
}

actor Seen {
    var text: String?
    func set(_ value: String) { text = value }
}

@Suite("4.12 Text before the cursor: bullets and dashes")
struct BeforeCursorDashTests {
    @Test func aBulletIsNotMidSentence() {
        #expect(!BeforeCursor.isMidSentence("- "))
        #expect(!BeforeCursor.isMidSentence("Shopping\n- "))
        #expect(BeforeCursor.isMidSentence("It was late - "))
        #expect(BeforeCursor.continuing("Buy milk", after: "Shopping\n- ") == "Buy milk")
    }
}

@Suite("4.6 Spoken commands: lists that aren't lists")
struct ListFalseAlarmTests {
    @Test func twoPlainNumbersStartingClausesStay() {
        let said = "Sounds good. One thing though, two people can't come."
        #expect(Tidy.dictation(said, words: [], british: true).text == said)
    }

    @Test func veryCasualKeepsAListAndAbbreviations() {
        let text = Tidy.veryCasual("1. Buy milk\n2. Call Sam")
        #expect(text == "1. buy milk\n2. call sam")
        #expect(Tidy.veryCasual("Sounds good. See you at 6").hasPrefix("sounds good, see you"))
        #expect(Tidy.veryCasual("Bring snacks, e.g. crisps") == "bring snacks, e.g. crisps")
    }
}

@Suite("3.1 The models: words said twice taken out for Ultra")
struct RepeatsTests {
    @Test func slipsGo() {
        for (said, wanted) in [
            ("Compare it to this, to this version.", "Compare it to this version."),
            ("I went to the the shop.", "I went to the shop."),
            ("The the the car is here.", "The car is here."),
            ("I think, I think we should go.", "I think we should go."),
            ("I, I want to see it.", "I want to see it."),
            ("It comes with the, with a case.", "It comes with a case."),
            ("We need to, to leave now.", "We need to leave now."),
            ("If you, if you want it, say so.", "If you want it, say so."),
            ("In the end, it's about the, about the money.", "In the end, it's about the money."),
        ] { #expect(Repeats.remove(from: said) == wanted) }
    }

    @Test func whatIsMeantStays() {
        for said in [
            "I know, I know.", "Thank you, thank you.", "No, no, that's fine.", "It was very, very good.", "She had had enough.", "I know that that is right.",
            "Over and over and over again.", "It's fine, it's fine, don't worry.", "So did I, I think.", "What it is is hard to say.",
            "Call 0 2 0 2 now.", "I told her her mother rang.", "I like it. It works.", "Come in. In the morning we leave.", "It's for the best of the best.",
            "I love you you know.", "To be. To be or not.",
            // A clause can end in one of these, and the next start with it.
            "It's not where I want to be, to be honest.", "The one I spoke to, to be fair, was kind.", "That's where we're at at the moment.",
            "I know what it's for, for example.", "It was plan A, a good one.", "The one I work with, with luck, is in.", "Look at where it's from, from time to time.",
            "I do what I have to do to do it well.",
            // From two million ordinary sentences, in none of which Vesper should change much.
            "Young as he is, he is a good leader.", "What he does, he does well.", "Go where he will, he will be welcome.", "If it works, it works well.",
            "They call a spade a spade where I come from.", "When the sun hit the lake, the lake turned gold.", "It's from a friend of a friend of mine.",
            "Tom works harder than he used to to make ends meet.", "We'll have to have our house painted.", "The more you have, the more you have to lose.",
            "Those who live as they, they must know.", "My God, my God, it's late.",
        ] { #expect(Repeats.remove(from: said) == said) }
    }

    @Test func linesAreKept() {
        #expect(Repeats.remove(from: "To the the shop.\nThe end.") == "To the shop.\nThe end.")
        #expect(Repeats.remove(from: "") == "")
    }
}

@Suite("4.2 Word list: listening for its words")
struct ListenForTests {
    private func words(_ list: String) -> [String] {
        ListenFor.words(in: WordList.parse(list), isWord: { ["mark", "payslip", "well", "done"].contains($0) })
    }

    @Test func namesAndOwnWords() {
        #expect(words("Vesper\nshivorn -> Siobhan\nwisper flow -> Wispr Flow\npayslip") == ["Vesper", "Siobhan", "Wispr Flow", "payslip"])
    }

    @Test func notOnesThatSoundLikeTooMuch() {
        #expect(words("Eva\nmarc -> Mark\npay slip -> payslip\nwel dun -> Well Done\num ->\nA1 Motors\none two three four -> One Two Three Four") == [])
    }

    @Test func eachOnce() {
        #expect(words("shivorn -> Siobhan\nshavon -> Siobhan") == ["Siobhan"])
    }

    private func heard(_ words: String) -> [HeardWord] {
        words.split(separator: " ").enumerated().map { HeardWord(String($1), start: Double($0), end: Double($0) + 1, loudness: Float($0)) }
    }

    @Test func aBetterHeardWordKeepsItsTime() {
        let better = HeardWord.rewritten(heard("I like whisper a lot"), as: "I like Vesper a lot")
        #expect(better.map(\.text) == ["I", "like", "Vesper", "a", "lot"])
        #expect(better == heard("I like Vesper a lot"))
    }

    @Test func twoWordsThatWereOne() {
        let better = HeardWord.rewritten(heard("Put it on get hub tonight please."), as: "Put it on GitHub tonight please.")
        #expect(better.map(\.text) == ["Put", "it", "on", "GitHub", "tonight", "please."])
        #expect(better[3].start == 3 && better[3].end == 5 && better[3].loudness == 4)
        #expect(better[4].start == 5)
        let last = HeardWord.rewritten(heard("Put it on get hub."), as: "Put it on GitHub.")
        #expect(last.map(\.text) == ["Put", "it", "on", "GitHub."])
        #expect(last[3].end == 5)
    }

    @Test func oneThatWasTwo() {
        let better = HeardWord.rewritten(heard("I use wisperflow a lot"), as: "I use Wispr Flow a lot")
        #expect(better.map(\.text) == ["I", "use", "Wispr", "Flow", "a", "lot"])
        #expect(better[2].start == 2 && better[3].end == 3 && better[4].start == 3)
        #expect(HeardWord.rewritten([], as: "Hi") == [HeardWord("Hi", start: 0, end: 0)])
        #expect(HeardWord.rewritten(heard("a b"), as: "").isEmpty)
    }

    @Test func severalAtOnce() {
        let better = HeardWord.rewritten(heard("ask cloud whether whisper can hear shove on now"), as: "ask Claude whether Vesper can hear Siobhan now")
        #expect(better.map(\.text) == ["ask", "Claude", "whether", "Vesper", "can", "hear", "Siobhan", "now"])
        #expect(better.last?.start == 8)
        #expect(better[4].start == 4)
    }

    private func checked(_ said: String, _ new: String) -> String {
        ListenFor.checked(said, heard: new, listeningFor: ["Vesper", "Siobhan", "Niamh", "Wispr Flow", "Saoirse"])
    }

    @Test func aWordThatSoundsLikeOneBecomesIt() {
        #expect(checked("I like Vespa, a lot.", "I like Vesper, a lot.") == "I like Vesper, a lot.")
        #expect(checked("Is that Chavon\u{2019}s?", "Is that Siobhan?") == "Is that Siobhan\u{2019}s?")
        #expect(checked("I use whisperflow now", "I use Wispr Flow now") == "I use Wispr Flow now")
        #expect(checked("Ask shove on tonight", "Ask Siobhan tonight") == "Ask Siobhan tonight")
    }

    @Test func noOtherWordsAreLost() {
        #expect(checked("I spoke to Chavon about the launch, and she laughed.", "I spoke to Siobhan, and she laughed.")
            == "I spoke to Siobhan about the launch, and she laughed.")
        #expect(checked("I'm trying out Whisperflow at the moment.", "I'm trying out Wispr Flow the moment.") == "I'm trying out Wispr Flow at the moment.")
        #expect(checked("Send it to Chavon, please.", "Send it to Siobhan.") == "Send it to Siobhan, please.")
    }

    @Test func theOneItSoundsMostLike() {
        #expect(checked("Send it to Chavon, please.", "Send it to Niamh, please.") == "Send it to Siobhan, please.")
        #expect(checked("Vesta is the goddess of the hearth.", "Vesta is the goddess of the Saoirse.") == "Vesta is the goddess of the hearth.")
        #expect(checked("Nothing changed here.", "Nothing changed here.") == "Nothing changed here.")
    }

    @Test func onlyWordsLikeSomethingSaidAreListenedFor() {
        let words = ["Vesper", "Siobhan", "Wispr Flow", "Ottolenghi", "Aoife"]
        #expect(ListenFor.candidates(in: "I like Vespa.", from: words) == ["Vesper"])
        #expect(Set(ListenFor.candidates(in: "Ask shove on about whisper flow.", from: words)) == ["Siobhan", "Wispr Flow", "Vesper"])
        #expect(ListenFor.candidates(in: "What time is lunch tomorrow?", from: words).isEmpty)
        #expect(ListenFor.candidates(in: "Vesper is nearly ready.", from: words).isEmpty, "heard right already")
        #expect(ListenFor.candidates(in: "", from: words).isEmpty)
        #expect(ListenFor.candidates(in: "Vespa", from: (0..<30).map { "Vesper\($0)" }).count == 10)
    }

    @Test func littleWordsAreRarelyPartOfOne() {
        func checked(_ said: String, _ new: String) -> String { ListenFor.checked(said, heard: new, listeningFor: ["Sinead", "Eoghan", "Siobhan"]) }
        for (said, new) in [("I clocked in at 9 and left at 5", "I clocked in at Sinead left at 5"), ("Oliver and Chloe", "Oliver Sinead Chloe"),
                            ("Lunch with Eve on Friday", "Lunch with Siobhan Friday"), ("It's on Friday", "It's Eoghan Friday")] {
            #expect(checked(said, new) == said)
        }
        #expect(checked("Ask shove on tonight", "Ask Siobhan tonight") == "Ask Siobhan tonight")
    }

    @Test func whereTwoVersionsDiffer() {
        func between(_ old: String, _ new: String) -> [[Int]] {
            Changes.between(old.split(separator: " ").map(String.init), new.split(separator: " ").map(String.init))
                .map { [$0.old.lowerBound, $0.old.upperBound, $0.new.lowerBound, $0.new.upperBound] }
        }
        #expect(between("a b c d", "a x c d") == [[1, 2, 1, 2]])
        #expect(between("a b c d e f", "a x e f") == [[1, 4, 1, 2]])
        #expect(between("a b", "a b") == [])
        #expect(between("a b", "") == [[0, 2, 0, 0]])
        #expect(between("", "a") == [[0, 0, 0, 1]])
        #expect(between("a b c", "a b x") == [[2, 3, 2, 3]])
    }
}

@Suite("10.3 Problems and ideas: send feedback")
struct FeedbackTests {
    private let details = [("Vesper", "1.1 (202612112200)"), ("iOS", "27.0.1, iPhone17,3"), ("Apple Intelligence", "On")]

    private let sample = "https://docs.google.com/forms/d/e/abc/viewform?usp=pp_url&entry.123=DETAILS"

    @Test func theDetailsOneALine() {
        #expect(Feedback.text(details) == "Vesper: 1.1 (202612112200)\niOS: 27.0.1, iPhone17,3\nApple Intelligence: On")
    }

    @Test func theLinkOpensTheFormFilledIn() throws {
        let link = try #require(Feedback.link(details, form: sample))
        #expect(link.scheme == "https")
        let text = link.absoluteString
        #expect(text.hasPrefix("https://docs.google.com/forms/d/e/abc/viewform?usp=pp_url&entry.123=Vesper%3A%201.1%20"))
        #expect(text.contains("%0AiOS%3A%2027.0.1%2C%20iPhone17%2C3%0A"))
        #expect(!text.contains("DETAILS"))
    }

    @Test func theIPhoneOpensTheFormWithNothingFilledIn() {
        #expect(Feedback.page(form: sample)?.absoluteString == "https://docs.google.com/forms/d/e/abc/viewform")
        #expect(Feedback.page(form: "FEEDBACK_FORM") == nil)
    }

    @Test func noLinkWithoutTheBoxToFill() {
        #expect(Feedback.link(details, form: "https://docs.google.com/forms/d/e/abc/viewform") == nil)
    }

    @Test func marksThatWouldBreakTheLinkAreWrittenAsCodes() {
        #expect(Feedback.escaped("a+b & c=d?#") == "a%2Bb%20%26%20c%3Dd%3F%23")
        #expect(Feedback.escaped("you\u{2019}re") == "you%E2%80%99re")
    }

    @Test func theVersionAndBuild() {
        #expect(Feedback.version("1.1", build: "202612112200") == "1.1 (202612112200)")
        #expect(Feedback.version(nil, build: nil) == "?")
    }

    @Test func theDetailsAreVersionsAndSettingsOnly() {
        let lines = Feedback.details(app: "1.2 (202612120900)", system: "iOS", version: "27.0.1", model: "iPhone17,3",
                                     ai: .turnedOff, speech: "Tidy speech", aiTidy: true, british: false)
        #expect(lines.map { "\($0.0): \($0.1)" } == [
            "Vesper: 1.2 (202612120900)", "iOS: 27.0.1, iPhone17,3", "Apple Intelligence: Turned off",
            "Speech: Tidy speech", "AI tidy-up: On", "English: US",
        ])
    }

    @Test func appleIntelligenceInAFewWords() {
        #expect(Feedback.name(.on) == "On")
        #expect(Feedback.name(.cantRun) == "Not on this device")
        #expect(Set(AIState.allCases.map(Feedback.name)).count == AIState.allCases.count)
    }

    @Test func theDevicesModelFromItsSystemName() {
        #expect(Feedback.model(Array("iPhone17,3".utf8CString)) == "iPhone17,3")
        #expect(Feedback.model([]) == "")
    }

    /// Vesper's own Google Form, with the box for the details marked.
    @Test func itGoesToVespersForm() {
        #expect(Feedback.form.hasPrefix("https://docs.google.com/forms/d/e/"))
        #expect(Feedback.form.hasSuffix("=DETAILS"))
        #expect(Feedback.link([("Vesper", "1.2")]) != nil)
    }
}
