import Testing
@testable import VesperCore

@Suite("2.10 Pause")
struct PauseTests {
    @Test func aLoneTapIsReportedOnceTheGapHasPassed() {
        var watcher = FnWatcher()
        _ = watcher.handle(.modifiersChanged(keyCode: 63, fnHeld: true), at: 10)
        _ = watcher.handle(.modifiersChanged(keyCode: 63, fnHeld: false), at: 10.1)
        #expect(watcher.tick(at: 10.3) == .nothing)
        #expect(watcher.tick(at: 10.52) == .singleTap)
        #expect(watcher.tick(at: 10.6) == .nothing)
    }

    @Test func aDoubleTapIsNotAlsoTwoSingleTaps() {
        var watcher = FnWatcher()
        _ = watcher.handle(.modifiersChanged(keyCode: 63, fnHeld: true), at: 10)
        _ = watcher.handle(.modifiersChanged(keyCode: 63, fnHeld: false), at: 10.1)
        _ = watcher.handle(.modifiersChanged(keyCode: 63, fnHeld: true), at: 10.3)
        #expect(watcher.handle(.modifiersChanged(keyCode: 63, fnHeld: false), at: 10.4) == .doubleTap)
        #expect(watcher.tick(at: 10.52) == .nothing)
        #expect(watcher.tick(at: 10.82) == .nothing)
    }

    @Test func fnUsedWithAnotherKeyIsNotATap() {
        var watcher = FnWatcher()
        _ = watcher.handle(.modifiersChanged(keyCode: 63, fnHeld: true), at: 10)
        _ = watcher.handle(.keyDown(keyCode: 123), at: 10.05)
        _ = watcher.handle(.modifiersChanged(keyCode: 63, fnHeld: false), at: 10.1)
        #expect(watcher.tick(at: 10.52) == .nothing)
    }

    @Test func aBounceStraightAfterTheDoubleTapIsNotAPause() {
        var watcher = FnWatcher()
        _ = watcher.handle(.modifiersChanged(keyCode: 63, fnHeld: true), at: 10)
        _ = watcher.handle(.modifiersChanged(keyCode: 63, fnHeld: false), at: 10.1)
        _ = watcher.handle(.modifiersChanged(keyCode: 63, fnHeld: true), at: 10.2)
        #expect(watcher.handle(.modifiersChanged(keyCode: 63, fnHeld: false), at: 10.3) == .doubleTap)
        _ = watcher.handle(.modifiersChanged(keyCode: 63, fnHeld: true), at: 10.45)
        _ = watcher.handle(.modifiersChanged(keyCode: 63, fnHeld: false), at: 10.5)
        #expect(watcher.tick(at: 10.95) == .nothing)
    }

    @Test func aLoneTapStillCountsIfFnIsPressedAgainJustAfter() {
        var watcher = FnWatcher()
        _ = watcher.handle(.modifiersChanged(keyCode: 63, fnHeld: true), at: 10)
        _ = watcher.handle(.modifiersChanged(keyCode: 63, fnHeld: false), at: 10.1)
        #expect(watcher.handle(.modifiersChanged(keyCode: 63, fnHeld: true), at: 10.51) == .singleTap)
    }

    @Test func pausesOnlyWhileListeningAfterADoubleTap() {
        var flow = DictationFlow()
        var paused = flow.singleTap()
        #expect(!paused)
        _ = flow.toggle()
        paused = flow.singleTap()
        #expect(paused && flow.paused)
        let carriedOn = flow.singleTap()
        #expect(carriedOn && !flow.paused)
        _ = flow.singleTap()
        _ = flow.toggle()
        #expect(!flow.paused)
        let whileWriting = flow.singleTap()
        #expect(!whileWriting)

        var held = DictationFlow()
        _ = held.holdStarted()
        let whileHolding = held.singleTap()
        #expect(!whileHolding)
    }

    @Test func cancellingForgetsThePause() {
        var flow = DictationFlow()
        _ = flow.toggle()
        _ = flow.singleTap()
        _ = flow.cancel()
        #expect(!flow.paused)
    }
}

@Suite("4.9 Emails")
struct EmailTests {
    @Test func mailAppsAndWebmailCount() {
        #expect(EmailLayout.isEmail(app: "com.apple.mail", windowTitle: nil))
        #expect(EmailLayout.isEmail(app: "com.google.Chrome", windowTitle: "Inbox (3) - sam@gmail.com - Gmail"))
        #expect(EmailLayout.isEmail(app: "com.apple.Safari", windowTitle: "Mail - Sam Lee - Outlook"))
        #expect(!EmailLayout.isEmail(app: "com.google.Chrome", windowTitle: "Gmail tips and tricks - YouTube"))
        #expect(!EmailLayout.isEmail(app: "com.apple.Notes", windowTitle: nil))
        #expect(!EmailLayout.isEmail(app: "com.apple.Notes", windowTitle: "Ideas for Gmail"))
        // Browsers add their own name or a profile to the title.
        #expect(EmailLayout.isEmail(app: "org.mozilla.firefox", windowTitle: "Inbox - sam@gmail.com - Gmail \u{2014} Mozilla Firefox"))
        #expect(EmailLayout.isEmail(app: "com.microsoft.edgemac", windowTitle: "Mail - Sam Lee - Outlook - Personal - Microsoft Edge"))
    }

    @Test func aListBeforeTheSignOffLeavesOneBlankLine() {
        #expect(Tidy.dictation("Hi Alex, thanks for today. New paragraph. For Friday, colon, one, book the room. Two, send the slides. Three, order lunch. Thanks, Jude.",
                               words: [], british: true, email: true).text
            == "Hi Alex,\n\nThanks for today.\n\nFor Friday:\n1. Book the room.\n2. Send the slides.\n3. Order lunch.\n\nThanks,\nJude")
    }

    @Test func greetingAndSignOffGetTheirOwnLines() {
        #expect(EmailLayout.apply("Hi Sam. Thanks for sending the report. Best, Alex.")
            == "Hi Sam,\n\nThanks for sending the report.\n\nBest,\nAlex")
        #expect(EmailLayout.apply("Dear Mr Smith, please find the invoice attached. Kind regards.")
            == "Dear Mr Smith,\n\nPlease find the invoice attached.\n\nKind regards,")
        #expect(EmailLayout.apply("Hey, can you send it today? Thanks Alex.") == "Hey,\n\nCan you send it today?\n\nThanks,\nAlex")
    }

    @Test func aGreetingOnItsOwnLeavesTheCursorReadyForTheMessage() {
        #expect(EmailLayout.apply("Hi Sam.") == "Hi Sam,\n\n")
        #expect(EmailLayout.apply("Good morning everyone,") == "Good morning everyone,\n\n")
    }

    @Test func iIsNeverWhoItsTo() {
        #expect(EmailLayout.apply("Hi I wanted to ask about Friday.") == "Hi I wanted to ask about Friday.")
        #expect(EmailLayout.apply("Hi, I wanted to ask about Friday.") == "Hi,\n\nI wanted to ask about Friday.")
        #expect(EmailLayout.apply("Dear John I hope you're well.") == "Dear John,\n\nI hope you're well.")
    }

    @Test func ordinarySentencesAreLeftAlone() {
        #expect(EmailLayout.apply("Hiking is fun. I'll see you there.") == "Hiking is fun. I'll see you there.")
        #expect(EmailLayout.apply("hello world is the first program") == "hello world is the first program")
        #expect(EmailLayout.apply("Can you send it today? Thanks.") == "Can you send it today? Thanks.")
        #expect(EmailLayout.apply("Thanks for the report.") == "Thanks for the report.")
        #expect(EmailLayout.apply("It was the best, honestly, the very best.") == "It was the best, honestly, the very best.")
    }

    @Test func onlyLineBreaksAndPunctuationChange() {
        let said = "Hi Sam and Tom. The meeting is moved to Friday. See you then. Cheers, Alex Morgan."
        let laidOut = EmailLayout.apply(said)
        let words = { (text: String) in text.lowercased().split { !$0.isLetter }.map(String.init) }
        #expect(words(laidOut) == words(said))
        #expect(laidOut.hasSuffix("See you then.\n\nCheers,\nAlex Morgan"))
    }

    @Test func itsPartOfTheWholeOrderOnlyForEmails() {
        let said = "hi sam. new paragraph. the report is great. thanks, alex."
        let email = Tidy.dictation("Hi Sam. The report is great. Thanks, Alex.", words: [], british: true, email: true).text
        #expect(email == "Hi Sam,\n\nThe report is great.\n\nThanks,\nAlex")
        let notEmail = Tidy.dictation("Hi Sam. The report is great. Thanks, Alex.", words: [], british: true).text
        #expect(notEmail == "Hi Sam. The report is great. Thanks, Alex.")
        _ = said
    }
}

@Suite("4.6 Spoken commands: scratch that")
struct ScratchThatTests {
    @Test func takesOutTheSentenceBefore() {
        #expect(ScratchThat.apply("Let's meet at three. Scratch that. Let's meet at four.") == "Let's meet at four.")
        #expect(ScratchThat.apply("Hello Sam. Let's meet at three, scratch that, let's meet at four.")
            == "Hello Sam. Let's meet at four.")
        #expect(ScratchThat.apply("First thing. Wrong thing. Scratch that.") == "First thing.")
        // A question too, which it used to keep (17 Dec 2026).
        #expect(ScratchThat.apply("Hi. Can you come at six? Scratch that. Hello.") == "Hi. Hello.")
    }

    @Test func stopsAtALineBreak() {
        #expect(ScratchThat.apply("Hi Sam,\nWrong line. Scratch that. Right line.") == "Hi Sam,\nRight line.")
    }

    @Test func onlyWhenItStandsAlone() {
        #expect(ScratchThat.apply("I need to scratch that itch.") == "I need to scratch that itch.")
        #expect(ScratchThat.apply("Can you scratch that off the list?") == "Can you scratch that off the list?")
    }

    @Test func withoutPunctuationItMustStartTheSentenceAgain() {
        // As the speech model wrote them, 3 Nov 2026.
        #expect(ScratchThat.apply("Send it to tom no scratch that send it to Sarah") == "Send it to Sarah")
        #expect(ScratchThat.apply("The total is fifty pounds scratch that the total is sixty pounds")
            == "The total is sixty pounds")
        #expect(ScratchThat.apply("Hello Sam. Let's meet at three scratch that let's meet at four")
            == "Hello Sam. Let's meet at four")
        #expect(ScratchThat.apply("I need to scratch that itch on my back") == "I need to scratch that itch on my back")
    }

    @Test func withNothingBeforeItOrSplitInTwo() {
        // As the speech model wrote them, 10 Dec 2026.
        #expect(ScratchThat.apply("Hey Priya, I hope you're doing well. I've just been speaking to Alex about scratch that. I've just been speaking to Alex and he mentioned it.")
            == "Hey Priya, I hope you're doing well. I've just been speaking to Alex and he mentioned it.")
        #expect(ScratchThat.apply("I've just been speaking to Alex about Scratch. That I've just been speaking to Tom about it.")
            == "I've just been speaking to Tom about it.")
        // Ordinary sentences stay.
        #expect(ScratchThat.apply("My leg itches but I mustn't scratch. That would make it worse.")
            == "My leg itches but I mustn't scratch. That would make it worse.")
        #expect(ScratchThat.apply("Scratch that idea.") == "Scratch that idea.")
        #expect(ScratchThat.apply("Can you scratch that? Can you also call Sam?") == "Can you scratch that? Can you also call Sam?")
        #expect(ScratchThat.apply("I'm going to scratch that. I'm going to paint it.") == "I'm going to scratch that. I'm going to paint it.")
        #expect(ScratchThat.apply("We backscratch that. We backscratch it.") == "We backscratch that. We backscratch it.")
        // Split, with punctuation round it, it's the command as usual.
        #expect(ScratchThat.apply("Let's meet at three. Scratch. That. Let's meet at four.") == "Let's meet at four.")
        #expect(ScratchThat.apply("The cat will scratch that sofa, scratch that, the cat will scratch the chair")
            == "The cat will scratch the chair")
    }

    @Test func atTheStartThereIsNothingToTakeOut() {
        #expect(ScratchThat.apply("Scratch that. Hello.") == "Hello.")
        #expect(ScratchThat.apply("Scratch that.") == "")
    }

    @Test func twiceTakesOutTwoSentences() {
        #expect(ScratchThat.apply("One. Two. Scratch that. Three. Scratch that. Four.") == "One. Four.")
    }

    @Test func worksWithTheWholeOrder() {
        #expect(Tidy.dictation("Let's meet at three. Scratch that. Let's meet at four.", words: [], british: true).text
            == "Let's meet at four.")
    }

    /// "No, scratch that" kept the "no", or kept the sentence before it (17 Dec 2026).
    @Test func aNoOrSorryNextToItGoesWithIt() {
        #expect(ScratchThat.apply("Let's meet at three. No, scratch that. Let's meet at four.") == "Let's meet at four.")
        #expect(ScratchThat.apply("Let's meet at three. No. Scratch that. Let's meet at four.") == "Let's meet at four.")
        #expect(ScratchThat.apply("I'll call you tomorrow. Scratch that. No, I'll call you tonight.") == "I'll call you tonight.")
        #expect(ScratchThat.apply("Tell him to wait. No, scratch that. Tell him to go.") == "Tell him to go.")
        #expect(ScratchThat.apply("The answer is no. No, scratch that. Yes.") == "Yes.")
        #expect(ScratchThat.apply("Book it for Friday. Hang on, scratch that. Book it for Monday.") == "Book it for Monday.")
        #expect(ScratchThat.apply("Book it for Friday. Oh no! Scratch that. Book it for Monday.") == "Book it for Monday.")
        #expect(ScratchThat.apply("Book it for Friday. No... scratch that. Book it for Monday.") == "Book it for Monday.")
        #expect(ScratchThat.apply("Let's go on Friday. Scratch that, no, Monday.") == "Monday.")
        #expect(ScratchThat.apply("Let's go on Friday. Oh no, scratch that. Monday.") == "Monday.")
        #expect(ScratchThat.apply("Hello Sam. Book it for nine. Sorry, scratch that. Book it for ten.") == "Hello Sam. Book it for ten.")
        #expect(ScratchThat.apply("Can you book a table for six? No, scratch that, for eight.") == "For eight.")
        // Without a comma, with marks round it.
        #expect(ScratchThat.apply("The deadline is Friday. No scratch that. It's Monday.") == "It's Monday.")
        #expect(ScratchThat.apply("Let's meet at three, no scratch that, four.") == "Four.")
    }

    /// When the AI's fix wasn't used, the rule took out the whole of a long sentence, leaving
    /// "Based on the letters being typed, is chosen." (17 Dec 2026).
    @Test func inTheMiddleOfASentenceLessGoes() async {
        let said = "Is there currently something that if, for example, you tap in between two keys, the one that's more probable based on the word, no, scratch that, based on the letters being typed is chosen"
        let meant = "Is there currently something that if, for example, you tap in between two keys, the one that's more probable based on the letters being typed is chosen"
        #expect(ScratchThat.apply(said) == meant)
        let dictation = await Tidy.dictation(said, words: [], british: true, fix: { _ in nil })
        #expect(dictation.text.hasPrefix("Is there currently something"))
        #expect(!dictation.text.lowercased().contains("scratch"))
        #expect(ScratchThat.apply("I went to the shop to buy milk, no, scratch that, to buy bread.") == "I went to the shop to buy bread.")
        // Nothing said again: back to the last comma.
        #expect(ScratchThat.apply("If it rains, we'll stay in, scratch that, we'll go to the cinema.") == "If it rains, we'll go to the cinema.")
        #expect(ScratchThat.apply("Hello Sam. If it rains, we'll stay in; scratch that, we'll go out.") == "Hello Sam. If it rains, we'll go out.")
        // Not a comma inside a number.
        #expect(ScratchThat.apply("We need 1,000 chairs, no, scratch that, 2,000 chairs.") == "2,000 chairs.")
        #expect(ScratchThat.apply("Hi Sam, we need 1,000 chairs, scratch that, 2,000 chairs.") == "Hi Sam, 2,000 chairs.")
        // No comma before it: the sentence, as before.
        #expect(ScratchThat.apply("The deadline is Friday, no, scratch that, Monday.") == "Monday.")
        // After a full stop, still the whole sentence before it.
        #expect(ScratchThat.apply("Hi Sam, it's at six. Scratch that, at seven.") == "At seven.")
    }

    @Test func otherNosStay() {
        // "No." after a question is the answer being changed (Apple's model kept it, 17 Dec 2026).
        #expect(ScratchThat.apply("Are you coming tonight? No. Scratch that. Yes, I'll be there.") == "Are you coming tonight? Yes, I'll be there.")
        // Words like "sorry" after it start the next sentence, unless a comma joins them to it.
        #expect(ScratchThat.apply("I'll be there at six. Scratch that. Sorry, I can't make it tonight.") == "Sorry, I can't make it tonight.")
        #expect(ScratchThat.apply("Scratch that. No one came.") == "No one came.")
        #expect(ScratchThat.apply("There was no scratch that I could see.") == "There was no scratch that I could see.")
        #expect(ScratchThat.apply("There was no scratch that.") == "There was no scratch that.")
        #expect(ScratchThat.apply("Bring the piano, scratch that, the guitar.") == "The guitar.")
        #expect(ScratchThat.apply("I said no. Scratch that, I said yes.") == "I said yes.")
    }

    @Test func notAfterLiteral() async {
        #expect(ScratchThat.apply("Type literal scratch that, then stop.") == "Type literal scratch that, then stop.")
        #expect(Tidy.dictation("Type literal scratch that, then stop.", words: [], british: true).text == "Type scratch that, then stop.")
        let withTheAI = await Tidy.dictation("Type literal scratch that. Then stop.", words: [], british: true, fix: { _ in nil })
        #expect(withTheAI.text == "Type scratch that. Then stop.")
    }

    @Test func capitalsAndLineBreaksAfterIt() {
        #expect(ScratchThat.apply("Let's meet. Scratch that, no, iPhone time.") == "iPhone time.")
        #expect(ScratchThat.apply("Hi.\nScratch that.\nBye.") == "Hi.\nBye.")
        #expect(ScratchThat.apply("One. Two. Scratch that.\nThree.") == "One.\nThree.")
    }

    /// Asked first, Apple's model kept the sentence "scratch that" should have taken out (17 Dec 2026).
    @Test func beforeTheAIIsAsked() async {
        let dictation = await Tidy.dictation(
            "Book the train for Monday. No, scratch that. Book it for Friday.", words: [], british: true,
            fix: { $0.lowercased().contains("scratch") ? "Book the train for Monday. Book it for Friday." : nil })
        #expect(dictation.text == "Book it for Friday.")
        #expect(ScratchThat.apply("Book the train for nine. No, scratch that. Book it for ten.", sentencesOnly: true) == "Book it for ten.")
        // Not a sentence of its own: the AI is asked first, as it keeps the rest of the sentence.
        for text in [
            "The deadline is Friday, no, scratch that, Monday.", "The deadline is Friday, no, scratch that. Monday.",
            "Let's go on Friday. Scratch that, no, Monday.",
        ] {
            #expect(ScratchThat.apply(text, sentencesOnly: true) == text)
        }
        #expect(ScratchThat.apply("Send it to tom no scratch that send it to Sarah", sentencesOnly: true)
            == "Send it to tom no scratch that send it to Sarah")
        let midSentence = await Tidy.dictation(
            "The deadline is Friday, no, scratch that, Monday.", words: [], british: true,
            fix: { $0.contains("scratch") ? "The deadline is Monday." : nil })
        #expect(midSentence.text == "The deadline is Monday.")
    }
}

@Suite("4.10 Other people's voices")
struct QuietVoicesTests {
    private func sentence(_ text: String, from start: Double, loudness: Float) -> [HeardWord] {
        text.split(separator: " ").enumerated().map { index, word in
            HeardWord(String(word), start: start + Double(index) * 0.4, end: start + Double(index) * 0.4 + 0.3, loudness: loudness)
        }
    }

    @Test func aMuchQuieterSentenceIsLeftOut() {
        let words = sentence("Thanks for the report.", from: 0, loudness: 0.2)
            + sentence("Yeah I'll be down in a minute.", from: 2, loudness: 0.04)
            + sentence("See you on Friday.", from: 5, loudness: 0.18)
        #expect(QuietVoices.keep(words).map(\.text).joined(separator: " ") == "Thanks for the report. See you on Friday.")
    }

    @Test func yourOwnQuieterMomentsStay() {
        let words = sentence("Thanks for the report.", from: 0, loudness: 0.2)
            + sentence("I think it's good.", from: 2, loudness: 0.1)
        #expect(QuietVoices.keep(words).count == words.count)
    }

    @Test func oneSentenceIsNeverLeftOut() {
        let words = sentence("Hello there.", from: 0, loudness: 0.01)
        #expect(QuietVoices.keep(words) == words)
    }

    @Test func aSentenceThatTrailsOffStays() {
        // 30 Nov 2026: "yes, I agree with you" at the end, said more softly, was cut. Its average
        // was under 0.3 of the voice; its loudest word wasn't.
        var words = sentence("One yes I agree with you.", from: 0, loudness: 0.3)
            + sentence("Two yes I agree with you.", from: 3, loudness: 0.28)
            + sentence("Three yes I agree with you.", from: 6, loudness: 0.3)
        let soft: [Float] = [0.09, 0.05, 0.08, 0.04, 0.03]
        words += zip(["yes", "I", "agree", "with", "you."], soft).enumerated().map { index, pair in
            HeardWord(pair.0, start: 11 + Double(index) * 0.4, end: 11.3 + Double(index) * 0.4, loudness: pair.1)
        }
        #expect(QuietVoices.keep(words).count == words.count)
    }

    @Test func onForCopiesUsedBeforeOffForNewOnes() {
        // 30 Nov 2026: turning it off for new copies mustn't turn it off for copies that had it on.
        #expect(QuietVoices.startsOn(usedBefore: true))
        #expect(!QuietVoices.startsOn(usedBefore: false))
    }

    @Test func mostlyQuietMeansYouMovedAway() {
        let words = sentence("Right.", from: 0, loudness: 0.3)
            + sentence("So I was thinking we could go on Saturday instead.", from: 2, loudness: 0.05)
        #expect(QuietVoices.keep(words) == words)
    }

    @Test func aLongPauseEndsASentenceToo() {
        // Timings run on from one word to the next, as the model gives them: "that" ends where "dinner" starts.
        var words = sentence("thanks for that", from: 0, loudness: 0.2) + sentence("dinner is ready", from: 4, loudness: 0.03)
        words[2].end = 4
        #expect(QuietVoices.keep(words).map(\.text) == ["thanks", "for", "that"])
    }
}
