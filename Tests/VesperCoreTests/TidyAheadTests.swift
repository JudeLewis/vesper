import Foundation
import Testing
@testable import VesperCore

@Suite("4.11 AI tidy-up: in pieces")
struct TidyPiecesTests {
    private let long = "So the main thing I wanted to say is that the trip went really well. We got there on Friday evening. "
        + "We walked along the coast and had fish and chips on the beach and it was lovely all weekend. Thanks."

    @Test func piecesAreWholeSentencesAndJoinBackTogether() {
        let pieces = TidyPieces.split(long)
        #expect(pieces.joined() == long)
        #expect(pieces.count == 3)
        #expect(pieces.first?.hasSuffix("Friday evening. ") == true)
        #expect(pieces.last == "Thanks.")
    }

    @Test func sayingMoreOnlyChangesTheLastPiece() {
        let words = long.split(separator: " ")
        for count in 1..<words.count {
            let soFar = TidyPieces.split(words.prefix(count).joined(separator: " "))
            #expect(TidyPieces.split(long).starts(with: soFar.dropLast()))
        }
    }

    @Test func aBracketOrQuoteIsNeverSplit() {
        let text = "I told them that the plan (which we all agreed on last week after a very long meeting. It went on.) was fine. See you."
        #expect(TidyPieces.split(text).first?.contains("It went on.) was fine.") == true)
        let quoted = "And then they said \"we have all had quite enough of this for one day thank you very much. Goodbye.\" It was odd."
        #expect(TidyPieces.split(quoted).first?.contains("Goodbye.\"") == true)
    }

    @Test func shortOrUnpunctuatedTextIsOnePiece() {
        #expect(TidyPieces.split("See you at nine.") == ["See you at nine."])
        #expect(TidyPieces.split("") == [])
        let runOn = Array(repeating: "and then we went on", count: 12).joined(separator: " ")
        #expect(TidyPieces.split(runOn) == [runOn])
    }

    @Test func aCorrectionTakesItsNeighboursWithIt() {
        let text = "The report is done. Can we meet Monday? No, wait. Tuesday is better. I'll bring the costs. See you."
        let parts = TidyPieces.corrections(in: text)
        #expect(parts.map(\.text).joined() == text)
        #expect(parts.filter(\.mightCorrect).map(\.text) == ["Can we meet Monday? No, wait. Tuesday is better. "])
        #expect(TidyPieces.corrections(in: "All fine here. See you.").allSatisfy { !$0.mightCorrect })
    }

    @Test func aPieceKeepsItsSpaceAndItsFullStop() {
        #expect(TidyPieces.putBack("Hi, Sam.", for: "Hi Sam. ", isLast: false) == "Hi, Sam. ")
        #expect(TidyPieces.putBack("He said \"hi.\"", for: "He said \"hi.\" ", isLast: false) == "He said \"hi.\" ")
        // Without its full stop it would run into the next piece.
        #expect(TidyPieces.putBack("Hi, Sam", for: "Hi Sam. ", isLast: false) == nil)
        #expect(TidyPieces.putBack("Hi, Sam", for: "Hi Sam.", isLast: true) == "Hi, Sam")
    }
}

@Suite("4.11 AI tidy-up: while you talk")
struct TidyAheadTests {
    /// Stands in for Apple's model: writes down what it was asked, and shouts.
    private actor Model {
        private(set) var asked: [String] = []
        var problem: Error?
        func fail(_ error: Error?) { problem = error }
        func answer(_ text: String, slow: Bool = false) async throws -> String? {
            asked.append(text)
            if let problem { throw problem }
            if slow { try await Task.sleep(for: .seconds(60)) }
            return text.uppercased()
        }
    }

    /// Holds one question until the test lets it go.
    private actor Gate {
        private var count = 0
        private var opened = false
        private var waiting = false
        func isFirst() -> Bool { count += 1; return count == 1 }
        func open() { opened = true }
        func wait() async { waiting = true; while !opened { try? await Task.sleep(for: .milliseconds(5)) } }
        func reached() async { while !waiting { try? await Task.sleep(for: .milliseconds(5)) } }
    }

    private struct Busy: Error {}
    private struct Refused: Error {}
    private struct Slow: Error {}

    private let one = "This is the first thing I wanted to say and it goes on for quite a while before it stops. "
    private let two = "This is the second thing I wanted to say and it goes on for just as long as the other one. "
    private let end = "That's all."

    private func ahead(_ model: Model, fix: @escaping TidyAhead.Ask = { _, _ in nil }) -> TidyAhead {
        TidyAhead(fix: fix, tidy: { text, _ in try await model.answer(text) }, trouble: { $0 is Refused ? .words : $0 is Slow ? .slow : .model })
    }

    @Test func aPieceIsAskedAboutOnceItHasSettled() async {
        let model = Model()
        let ahead = ahead(model)
        await ahead.tidySoFar(one + "This is")
        #expect(await model.asked.isEmpty)
        await ahead.tidySoFar(one + "This is the second")
        #expect(await model.asked == [one.trimmingCharacters(in: .whitespaces)])
    }

    @Test func onlyWhatIsLeftIsAskedAtTheEnd() async {
        let model = Model()
        let ahead = ahead(model)
        for _ in 1...3 { await ahead.tidySoFar(one + two + "That's") }
        #expect(await model.asked.count == 2)
        await ahead.stopped(one + two + end)
        #expect(await ahead.tidied(one + two + end) == (one + two + end).uppercased())
        #expect(await model.asked.count == 3)
        let report = await ahead.report
        #expect(report.pieces == 3 && report.early == 2 && report.changed == 3 && report.late == 0 && report.problem == nil)
    }

    @Test func anAnswerOnlyCountsForTheWordsItWasAskedAbout() async {
        let model = Model()
        let ahead = ahead(model)
        for _ in 1...2 { await ahead.tidySoFar(one + "This") }
        await ahead.stopped(one + end)
        // The last reading heard it differently.
        let heard = one.replacingOccurrences(of: "first", with: "worst")
        #expect(await ahead.tidied(heard + end) == (heard + end).uppercased())
    }

    @Test func theFinishedTextIsTheSameWithoutReadingAlong() async {
        let (early, late) = (ahead(Model()), ahead(Model()))
        for _ in 1...2 { await early.tidySoFar(one + two) }
        #expect(await early.tidied(one + two + end) == late.tidied(one + two + end))
    }

    @Test func oneBadPieceLosesOnlyItself() async {
        let two = two
        let ahead = TidyAhead(fix: { _, _ in nil }, tidy: { text, _ in text.hasPrefix("This is the second") ? nil : text.uppercased() })
        #expect(await ahead.tidied(one + two + end) == one.uppercased() + two + end.uppercased())
    }

    @Test func aModelThatIsTooBusyIsNotAskedAgain() async {
        let model = Model()
        await model.fail(Busy())
        let ahead = ahead(model)
        #expect(await ahead.tidied(one + two + end) == nil)
        #expect(await model.asked.count == 1)
        #expect(await ahead.report.problem == "Busy()")
        #expect(await ahead.report.late == 3)
    }

    @Test func aModelThatWasTooBusyIsTriedOnceMoreAtTheEnd() async {
        let model = Model()
        await model.fail(Busy())
        let ahead = ahead(model)
        for _ in 1...3 { await ahead.tidySoFar(one + two + "That's") }
        #expect(await model.asked.count == 1)
        await model.fail(nil)
        await ahead.stopped(one + two + end)
        #expect(await ahead.tidied(one + two + end) == (one + two + end).uppercased())
    }

    @Test func aRefusalIsOnlyAboutThosePieces() async {
        let model = Model()
        await model.fail(Refused())
        let ahead = ahead(model)
        _ = await ahead.tidied(one + two + end)
        #expect(await model.asked.count == 3)
    }

    @Test func aStuckModelIsNotWaitedForLong() async {
        let model = Model()
        let ahead = TidyAhead(fix: { _, _ in nil }, tidy: { text, _ in try await model.answer(text, slow: !text.hasPrefix("This is the first")) })
        await ahead.stopped(one + two + end)
        let began = ContinuousClock.now
        #expect(await ahead.tidied(one + two + end) == one.uppercased() + two + end)
        // It's stuck for a minute. A few seconds is usual, but a busy test machine can take far longer.
        #expect(ContinuousClock.now - began < .seconds(45))
        #expect(await ahead.report.late == 2)
    }

    @Test func theWaitIsShorterWhenSomeWasDoneEarly() {
        func words(_ count: Int) -> String { Array(repeating: "word", count: count).joined(separator: " ") }
        #expect(TidyAhead.limit(for: words(5), doneEarly: true) == 2.5)
        #expect(TidyAhead.limit(for: words(200), doneEarly: true) == 5)
        #expect(TidyAhead.limit(for: words(2000), doneEarly: true) == 8)
        #expect(TidyAhead.limit(for: words(40), doneEarly: false) == AITidy.timeLimit(for: words(40)))
    }

    @Test func aSlowAnswerIsTriedOnceMoreAtTheEndButNotBefore() async {
        let model = Model()
        await model.fail(Slow())
        let ahead = ahead(model)
        for _ in 1...4 { await ahead.tidySoFar(one + "This") }
        #expect(await model.asked.count == 1)
        await model.fail(nil)
        await ahead.stopped(one + end)
        #expect(await ahead.tidied(one + end) == (one + end).uppercased())
    }

    /// A question under way when you stop, which then fails, doesn't use up the last try.
    @Test func aQuestionUnderWayAtTheEndGetsOneMoreTry() async {
        let model = Model()
        let (two, gate) = (two, Gate())
        let ahead = TidyAhead(fix: { _, _ in nil }, tidy: { text, _ in
            if text.hasPrefix("This is the second"), await gate.isFirst() {
                await gate.wait()
                throw Busy()
            }
            return try await model.answer(text)
        })
        await ahead.tidySoFar(one + two + "That")
        async let asking: Void = ahead.tidySoFar(one + two + "That's")
        await gate.reached()
        await ahead.stopped(one + two + end)
        await gate.open()
        await asking
        #expect(await ahead.tidied(one + two + end) == (one + two + end).uppercased())
    }

    @Test func anEarlyAnswerIsUsedEvenOnceTimeIsUp() async {
        let model = Model()
        let ahead = TidyAhead(fix: { _, _ in nil }, tidy: { text, _ in try await model.answer(text, slow: text.hasPrefix("This is the worst")) })
        for _ in 1...2 { await ahead.tidySoFar(one + two + "That") }
        let heard = one.replacingOccurrences(of: "first", with: "worst")
        await ahead.stopped(heard + two + end)
        #expect(await ahead.tidied(heard + two + end) == heard + two.uppercased() + end)
    }

    @Test func onlyTheStartCarriesOnFromTheTextBefore() async {
        let ahead = TidyAhead(fix: { _, _ in nil }, tidy: { text, first in first ? "first: " + text : text })
        #expect(await ahead.tidied(one + two) == "first: " + one + two)
    }

    @Test func aCorrectionIsFixedOnceSomethingElseHasBeenSaid() async {
        let model = Model()
        let ahead = ahead(model, fix: { text, _ in _ = try await model.answer(text); return "Can we meet Tuesday?" })
        let said = "It's done. Can we meet Monday? No wait, Tuesday. I'll bring the costs."
        // The sentence after a correction may still be part of it.
        #expect(await ahead.fixSoFar(said) == "It's done. ")
        #expect(await ahead.fixSoFar("Hi there. " + said + " See you.") == "Hi there. It's done. Can we meet Tuesday? See you.")
        #expect(await ahead.fixed("Hi there. " + said + " See you.") == "Hi there. It's done. Can we meet Tuesday? See you.")
        #expect(await model.asked.count == 1)
        #expect(await ahead.fixed("All fine here.") == nil)
    }
}
