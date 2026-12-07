import Testing
@testable import VesperCore

@Suite("4.13 Spoken edits: clear ones")
struct ClearSpokenEditTests {
    private func edit(_ text: String) -> SpokenEdit.Proposal? { SpokenEdit.clearProposal(in: text) }

    @Test func startingAgainKeepsOnlyWhatComesAfter() {
        let found = edit("Hi Sam, can we meet on Monday at 3? Wait, delete everything I've said beforehand. Let's start again. Hi Sam, are you free for lunch on Thursday?")
        #expect(found?.text == "Hi Sam, are you free for lunch on Thursday?")
        #expect(found?.question == "Delete everything before \u{201C}Hi Sam, are you free for lunch\u{2026}\u{201D}?")
    }

    /// Said without pauses, the speech model leaves out every full stop (7 Dec 2026).
    @Test func startingAgainWithNoPunctuation() {
        #expect(edit("Hi Sam can we meet on Monday at 3 wait delete everything I've said beforehand let's start again hi Sam are you free for lunch on Thursday?")?.text
            == "Hi Sam are you free for lunch on Thursday?")
    }

    @Test(arguments: [
        "The printer is broken. Oh no, scrap that whole thing. The new one works.",
        "The printer is broken. Actually let me start over. The new one works.",
        "The printer is broken. Um, start from scratch. The new one works.",
        "The printer is broken. Okay can you restart that. The new one works.",
        "The printer is broken. Delete all of the text. The new one works.",
        "The printer is broken. Can you clear all that please. The new one works.",
        "The printer is broken. No, get rid of all of that and begin from here. The new one works.",
        "The printer is broken. Forget what I just said. The new one works.",
        "The printer is broken. Wait, no, can you just delete everything I\u{2019}ve said so far? The new one works.",
    ])
    func waysToStartAgain(_ text: String) {
        #expect(edit(text)?.text == "The new one works.")
    }

    @Test func startingAgainAtTheEndLeavesNothing() {
        let found = edit("We need paper and pens. Delete everything I just said.")
        #expect(found?.text == "")
        #expect(found?.question == "Delete everything you just said?")
    }

    @Test func takingOutTheLastSentence() {
        let found = edit("The meeting is at two. Bring your laptop. Actually, take out the last sentence. See you there.")
        #expect(found?.text == "The meeting is at two. See you there.")
        #expect(found?.question == "Take out \u{201C}Bring your laptop\u{201D}?")
        #expect(edit("We had a great time. The food was awful. Don't write that. See you soon.")?.text == "We had a great time. See you soon.")
    }

    @Test func takingOutTheBitAboutSomething() {
        #expect(edit("Dinner is at seven. Bring a coat. Remove the bit about dinner. See you there.")?.text == "Bring a coat. See you there.")
        // Nothing was said about a uniform.
        #expect(edit("Welcome to the new term. Please take out the line about the uniform. Homework is due.") == nil)
    }

    @Test func inTheMiddleOfASentenceOnlyTheLastFewWordsGo() {
        #expect(edit("The party is at seven, bring a bottle, and my brother might come too, hang on, take out the part about my brother, and there's parking")?.text
            == "The party is at seven, bring a bottle, and there's parking")
    }

    @Test func changingAWord() {
        let found = edit("Let's meet on Monday at the cafe. Oh change Monday to Tuesday. I'll bring the plans.")
        #expect(found?.text == "Let's meet on Tuesday at the cafe. I'll bring the plans.")
        #expect(found?.question == "Change \u{201C}Monday\u{201D} to \u{201C}Tuesday\u{201D}?")
        #expect(edit("The flight leaves at nine, sorry, change nine to ten, and we land at noon.")?.text == "The flight leaves at ten, and we land at noon.")
        #expect(edit("Send it to Claire in accounts. Replace Claire with Deepa please. She needs it today.")?.text == "Send it to Deepa in accounts. She needs it today.")
    }

    @Test func onlyTheLastOneSaidIsChanged() {
        #expect(edit("Monday is busy. Let's say Monday night. Change Monday to Tuesday.")?.text == "Monday is busy. Let's say Tuesday night.")
    }

    @Test func wholeWordsOnly() {
        #expect(edit("The category is art. Change cat to dog. Thanks.") == nil)
    }

    @Test func aNewFirstWordGetsACapital() {
        #expect(edit("Lunch is at one. Change lunch to dinner. See you.")?.text == "Dinner is at one. See you.")
    }

    /// Found in review: everything past the colon, point or comma was lost.
    @Test func changingATimeOrANumber() {
        #expect(edit("The train is at 3:30. Change 3:30 to 4:45.")?.text == "The train is at 4:45.")
        #expect(edit("It costs £500. Change £500 to £1,000. Thanks.")?.text == "It costs £1,000. Thanks.")
        #expect(edit("It scored 2.5 last time. Change 2.5 to 3.5.")?.text == "It scored 3.5 last time.")
    }

    @Test func wordsThatJoinInsideWhatIsChanged() {
        #expect(edit("I loved the trip to Rome. Replace the trip to Rome with the week in Paris.")?.text == "I loved the week in Paris.")
        #expect(edit("I loved the trip to Rome. Change the trip to Rome to the week in Paris.")?.text == "I loved the week in Paris.")
        #expect(edit("See you on Monday. Change it from Monday to Tuesday.")?.text == "See you on Tuesday.")
        #expect(edit("Send it to Claire in accounts. Swap Deepa in for Claire. She needs it today.")?.text == "Send it to Deepa in accounts. She needs it today.")
        #expect(edit("Send it to Claire in accounts. Swap Claire out for Deepa. She needs it today.")?.text == "Send it to Deepa in accounts. She needs it today.")
    }

    /// Only what the question says goes: the sentences around the instruction stay.
    @Test func theSentencesAroundItStay() {
        #expect(edit("Let's meet on Monday. Change Monday to Tuesday. Don't forget. Bring cake.")?.text == "Let's meet on Tuesday. Don't forget. Bring cake.")
        #expect(edit("Let's meet on Monday. Change Monday to Tuesday. Please don't cancel.")?.text == "Let's meet on Tuesday. Please don't cancel.")
        #expect(edit("Are you free on Monday? No. Change Monday to Tuesday.")?.text == "Are you free on Tuesday? No.")
        #expect(edit("Bring a coat. It's cold. Delete the last sentence. Never mind. See you.")?.text == "Bring a coat. Never mind. See you.")
        // "Wait." can't be anything else.
        #expect(edit("Bring a coat. It's cold. Wait. Delete the last sentence. See you.")?.text == "Bring a coat. See you.")
    }

    @Test func twoInstructionsAreTwoQuestions() {
        let first = edit("Let's meet on Monday. It's cold. Change Monday to Tuesday. And delete the last sentence. See you.")
        #expect(first?.text == "Let's meet on Tuesday. It's cold. And delete the last sentence. See you.")
        #expect(edit(first?.text ?? "")?.text == "Let's meet on Tuesday. See you.")
        #expect(edit("Let's meet on Monday. Change Monday to Tuesday and delete the last sentence.") == nil)
    }

    @Test func takingOutOneWord() {
        let found = edit("Bring your new laptop. Delete the last word. Thanks.")
        #expect(found?.question == "Take out \u{201C}laptop\u{201D}?")
        #expect(found?.text == "Bring your new. Thanks.")
        #expect(SpokenEdit.proposal(for: .init(part: 2, kind: .takeOut), in: "I really like it. Delete the word really.")?.text == "I like it.")
    }

    @Test func takingOutTheFirstSentence() {
        #expect(edit("We fly to Rome. The food is good. Delete the first sentence.")?.text == "The food is good.")
    }

    /// Rather nothing than the wrong thing.
    @Test func somethingElseByNameIsNotTheLastSentence() {
        #expect(SpokenEdit.proposal(for: .init(part: 2, kind: .takeOut), in: "We need milk, eggs and bread. Take out the eggs.") == nil)
        #expect(edit("One is here. Two is here. Delete the last two sentences.") == nil)
        #expect(edit("One is here. Two is here. Delete the last paragraph.") == nil)
    }

    @Test func aFullStopInsideASentence() {
        #expect(edit("Thanks for coming. Call Dr. Smith. Delete the last sentence. Bye.")?.text == "Thanks for coming. Bye.")
        #expect(edit("It's cold. Meet me at 5 p.m. tomorrow. Take out the last sentence.")?.text == "It's cold.")
        #expect(edit("It's cold. Meet me at 5 p.m. Take out the last sentence. Bye.")?.text == "It's cold. Bye.")
    }

    /// "Scratch that" has its own rule, which doesn't ask.
    @Test func scratchThatIsLeftToItsOwnRule() {
        #expect(edit("Let's meet at three. Scratch that. Let's meet at four.") == nil)
        #expect(SpokenEdit.proposal(for: .init(part: 2, kind: .takeOut), in: "Let's meet at three. Scratch that. Let's meet at four.") == nil)
        #expect(!SpokenEdit.worthAsking("Let's meet at three. Scratch that. Let's meet at four."))
        #expect(!SpokenEdit.worthAsking("Let's meet at three, no, scratch that, let's meet at four."))
    }
}

@Suite("4.13 Spoken edits: ordinary words")
struct OrdinaryWordsTests {
    /// Meant for whoever reads the message. The AI alone took most of these for instructions.
    @Test(arguments: [
        "Hi Sam, please delete everything on the old laptop before you sell it. Then we can start again with the new one.",
        "The draft isn't working. Can you scrap the whole thing and write a new one by Friday? Thanks.",
        "I spoke to Mia. She told me to ignore everything I'd heard. So I did.",
        "I'm away on Monday. Please change Monday's meeting to Tuesday.",
        "We lost the match. Never mind, we go again next week. Good effort everyone.",
        "If the app crashes, delete it and start again. That fixed it for me.",
        "My phone was slow. I had to wipe it and start from scratch. It's fine now.",
        "It was a hard year. We lost everything and had to begin again. But we're all right now.",
        "Sorry about earlier. Please ignore my last message. I sent it to the wrong person.",
        "I've booked Friday. Can we change it to Saturday? I've got a wedding.",
        "I want to start over in a new city. Maybe Lisbon. What do you think?",
        "I've read the contract. Remove clause four and I'll sign it.",
        "Thanks for the cake. It was lovely. See you soon.",
        "The deck has errors. I need to redo it. Can you help?",
        "The deck has errors. We should redo the whole thing. Can you help?",
        "I'm sorry. I don't say that. You know me.",
        "The old app is still on your phone. Delete it.",
        "The bins are full. Can you take the bin out?",
        "The dog needs a walk. Can you take it out?",
        "I'm sorry about the row. Can we start again?",
    ])
    func areNeverAskedAboutByTheRulesAlone(_ text: String) {
        #expect(SpokenEdit.clearProposal(in: text) == nil)
    }

    @Test(arguments: [
        "Thanks for the cake. It was lovely. See you soon.",
        "Delete everything and start again.",
        "Wait, start again.",
        "Hi Sam, please delete everything on the old laptop before you sell it.",
        "She's fine. He told me to forget everything I said.",
        "",
    ])
    func areNotSentToTheAI(_ text: String) {
        #expect(!SpokenEdit.worthAsking(text))
    }

    @Test func theAIIsNotBelievedAboutThem() {
        let text = "The draft isn't working. Can you scrap the whole thing and write a new one by Friday? Thanks."
        #expect(SpokenEdit.proposal(for: .init(part: 2, kind: .startAgain), in: text) == nil)
        #expect(SpokenEdit.proposal(for: .init(part: 0, kind: .startAgain), in: text) == nil)
        #expect(SpokenEdit.proposal(for: .init(part: 99, kind: .startAgain), in: text) == nil)
    }
}

@Suite("4.13 Spoken edits: what the AI says")
struct AISpokenEditTests {
    private func edit(_ text: String, _ kind: SpokenEdit.Kind, part: Int, old: String = "", new: String = "") -> SpokenEdit.Proposal? {
        SpokenEdit.proposal(for: .init(part: part, kind: kind, oldWords: old, newWords: new), in: text)
    }

    @Test func aChangeSaidInOtherWords() {
        let text = "The flight lands at six. Make that eight. Can you collect me?"
        #expect(edit(text, .changeWords, part: 2, old: "six", new: "eight")?.text == "The flight lands at eight. Can you collect me?")
        // Words nobody said, or that aren't there to change.
        #expect(edit(text, .changeWords, part: 2, old: "six", new: "nine") == nil)
        #expect(edit(text, .changeWords, part: 2, old: "seven", new: "eight") == nil)
        #expect(edit(text, .changeWords, part: 2) == nil)
    }

    /// What was said isn't in the text, but the AI knows which word it means.
    @Test func aWordByAnotherName() {
        #expect(edit("Let's meet on Monday. Change the day to Tuesday. See you.", .changeWords, part: 2, old: "Monday", new: "Tuesday")?.text
            == "Let's meet on Tuesday. See you.")
        // But not a meeting nobody mentioned.
        #expect(edit("I'm away on Monday. Please change Monday's meeting to Tuesday.", .changeWords, part: 2, old: "Monday", new: "Tuesday") == nil)
    }

    @Test func aPartByAWordLikeTheOneSaid() {
        #expect(edit("Meet at the station. Then we walk to the market. Take out the walking part. Then lunch.", .takeOut, part: 3)?.text
            == "Meet at the station. Then lunch.")
    }

    @Test func aPrice() {
        #expect(edit("The cost is £400. Sorry go back and make that 500. It's due on Friday.", .changeWords, part: 2, old: "£400", new: "£500")?.text
            == "The cost is £500. It's due on Friday.")
    }

    @Test func aNameTheWrongWayRoundAndInTwoSentences() {
        #expect(edit("Hi Tom, hope you're well. Wait, his name's Tim. Fix that. Are you around?", .changeWords, part: 2, old: "Tim", new: "Tom")?.text
            == "Hi Tim, hope you're well. Are you around?")
    }

    @Test func onePartOut() {
        #expect(edit("The report is late. Ugh, that sounds bad, wipe that and I'll go again. It's on its way.", .startAgain, part: 2)?.text == "It's on its way.")
    }

    @Test func noneMeansNone() {
        #expect(edit("The flight lands at six. Make that eight.", .none, part: 2) == nil)
    }
}

@Suite("4.13 Spoken edits: the parts")
struct SpokenEditPartsTests {
    @Test(arguments: [
        "Hi Sam can we meet on Monday at 3 wait delete everything I've said beforehand let's start again hi Sam are you free",
        "One. Two! Three?\nFour, change four to five, six",
        "No full stop at all",
        " Spaces at the ends. Start again. ",
        "",
    ])
    func joinBackIntoTheDictation(_ text: String) {
        #expect(SpokenEdit.parts(of: text).joined() == text)
    }

    @Test func theInstructionIsAPartOfItsOwn() {
        #expect(SpokenEdit.parts(of: "Meet at two and bring a coat, take out that last bit, see you there.").map { $0.trimmingCharacters(in: .whitespaces) }
            == ["Meet at two and bring a coat,", "take out that last bit,", "see you there."])
    }

    @Test func theAISeesThemNumbered() {
        #expect(SpokenEdit.prompt("It's red. Change red to blue.") == "1. It's red.\n2. Change red to blue.")
    }
}

@Suite("4.13 Spoken edits: the answer")
struct SpokenEditAnswerTests {
    @Test func onlyATapOfFnIsAYes() {
        #expect(SpokenEdit.answer(to: .singleTap, after: 2) == true)
        #expect(SpokenEdit.answer(to: .escape, after: 2) == false)
        #expect(SpokenEdit.answer(to: .otherKeyOrClick, after: 2) == false)
        #expect(SpokenEdit.answer(to: .timeUp, after: SpokenEdit.patience) == false)
    }

    /// A lone tap is only known once a second one can't come, so it may be from before the question.
    @Test func aTapFromBeforeTheQuestionDoesNotCount() {
        #expect(SpokenEdit.answer(to: .singleTap, after: 0.1) == nil)
        #expect(SpokenEdit.tapDelay > DoubleTapDetector().maxGap + DoubleTapDetector().maxHold)
    }

    @Test func aNoKeepsEveryWord() {
        #expect(SpokenEdit.keepsEveryWord(of: "wait lets start again hi Sam", in: "Wait, let's start again. Hi, Sam."))
        #expect(!SpokenEdit.keepsEveryWord(of: "wait let's start again hi Sam", in: "Hi Sam."))
        #expect(!SpokenEdit.keepsEveryWord(of: "no no", in: "No."))
    }
}
