import Foundation
import Testing
@testable import VesperCore

private actor EditSeen {
    private(set) var text: String?
    func set(_ value: String) { text = value }
}

@Suite("4.13 Spoken edits: on the iPhone")
struct PhoneSpokenEditTests {
    private let said = "Hi Sam, lunch on Monday? Change Monday to Tuesday."
    private let change = SpokenEdit.Proposal(question: "Change \u{201C}Monday\u{201D} to \u{201C}Tuesday\u{201D}?", text: "Hi Sam, lunch on Tuesday?")

    @Test func writtenBothWays() async {
        let (yes, no) = await SpokenEdit.bothWays(
            said, change: change, words: [], snippets: [], british: true, style: .normal, before: nil,
            fix: { _ in nil }, tidy: { _ in nil })
        #expect(yes.text == "Hi Sam, lunch on Tuesday?")
        #expect(no.text == "Hi Sam, lunch on Monday? Change Monday to Tuesday.")
    }

    /// After a no every word is typed: a tidy-up that drops one isn't used for it, as on the Mac.
    @Test func aNoKeepsEveryWord() async {
        let (yes, no) = await SpokenEdit.bothWays(
            said, change: change, words: [], snippets: [], british: true, style: .normal, before: nil,
            fix: { _ in nil },
            tidy: { text in
                text.replacingOccurrences(of: " Change Monday to Tuesday.", with: "").replacingOccurrences(of: "Hi Sam,", with: "Hi, Sam,")
            })
        #expect(no.text == "Hi Sam, lunch on Monday? Change Monday to Tuesday.")
        #expect(yes.text == "Hi, Sam, lunch on Tuesday?")
        // A tidy-up that only adds marks is used both ways.
        let (_, marked) = await SpokenEdit.bothWays(
            said, change: change, words: [], snippets: [], british: true, style: .normal, before: nil,
            fix: { _ in nil }, tidy: { $0.replacingOccurrences(of: "Hi Sam,", with: "Hi, Sam,") })
        #expect(marked.text == "Hi, Sam, lunch on Monday? Change Monday to Tuesday.")
    }

    /// The "no wait" fix goes after the change for a yes, and not at all for a no.
    @Test func theFixOnlyAfterAYes() async {
        let seen = EditSeen()
        let (yes, no) = await SpokenEdit.bothWays(
            said, change: change, words: [], snippets: [], british: true, style: .normal, before: nil,
            fix: { text in await seen.set(text); return nil }, tidy: { _ in nil })
        #expect(await seen.text == "Hi Sam, lunch on Tuesday?")
        #expect(yes.text == "Hi Sam, lunch on Tuesday?")
        #expect(no.text.contains("Monday"))
    }

    @Test func askedAboutWhatTheFixWouldSee() async {
        let raw = "hi sam lunch on monday. no, scratch that. lunch on friday. change friday to tuesday"
        let seen = EditSeen()
        _ = await Tidy.dictation(raw, words: [], british: true, fix: { await seen.set($0); return nil })
        let asked = SpokenEdit.askedAbout(raw, words: [], british: true)
        #expect(asked == (await seen.text))
    }

    @Test func theKeyboardAsksFirst() throws {
        let result = PhoneResult(id: 7, text: said, edit: PhoneEdit(question: change.question, text: change.text, pressEnter: false))
        let question = EditQuestion(edit: try #require(result.edit), said: said, saidPressEnter: false)
        #expect(KeyboardLink.delivery(of: result, waitingFor: 7) == .ask(question))
        #expect(question.answer(true) == (change.text, false))
        #expect(question.answer(false) == (said, false))
        // Only the keyboard that asked for it.
        #expect(KeyboardLink.delivery(of: result, waitingFor: 8) == .nothing)
        // Without an edit, typed as before.
        #expect(KeyboardLink.delivery(of: PhoneResult(id: 7, text: said), waitingFor: 7) == .type(said, pressEnter: false))
        // It survives the trip between app and keyboard.
        let back = try JSONDecoder().decode(PhoneResult.self, from: JSONEncoder().encode(result))
        #expect(back == result)
    }

    @Test func anotherKeyIsANo() {
        for key in [KeyKind.letter("a"), .character("."), .space, .newLine, .delete] { #expect(EditQuestion.answersNo(key)) }
        for key in [KeyKind.shift, .globe, .page(.numbers)] { #expect(!EditQuestion.answersNo(key)) }
    }

    @Test func nothingToAskWhenBothCameOutTheSame() {
        let no = Dictation(text: "Lunch on Monday.", pressEnter: false)
        let yes = Dictation(text: "Lunch on Tuesday.", pressEnter: false)
        #expect(PhoneEdit.asking("Change?", yes: yes, no: no) == PhoneEdit(question: "Change?", text: "Lunch on Tuesday.", pressEnter: false))
        #expect(PhoneEdit.asking("Change?", yes: no, no: no) == nil)
        // A Return taken out is a difference too.
        #expect(PhoneEdit.asking("Change?", yes: no, no: Dictation(text: no.text, pressEnter: true)) != nil)
    }
}
