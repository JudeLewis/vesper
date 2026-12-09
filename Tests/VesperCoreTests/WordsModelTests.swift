import Foundation
import VesperCore
import Testing
@testable import VesperUI

@Suite("4.2 Word list: the screen")
@MainActor
struct WordsModelTests {
    final class Saved {
        var words: [WordEntry]?
        var snippets: [Snippet]?
    }

    private func model(_ words: [WordEntry] = [], _ snippets: [Snippet] = []) -> (WordsModel, Saved) {
        let saved = Saved()
        let model = WordsModel(
            words: words, snippets: snippets, recent: { ["Hello."] },
            saveWords: { saved.words = $0 }, saveSnippets: { saved.snippets = $0 })
        return (model, saved)
    }

    @Test func removalEntriesShowAndSurviveSavingOthers() {
        let (model, saved) = model([WordEntry(heard: "basically", written: "")])
        #expect(model.rows.first?.heard == "basically")
        model.save(WordRow(written: "Clocked In"))
        #expect(saved.words == [WordEntry(heard: "basically", written: ""), WordEntry(heard: "Clocked In", written: "Clocked In")])
    }

    @Test func changingAndDeleting() {
        let (model, saved) = model([WordEntry(heard: "Clocked In", written: "Clocked In")])
        var row = model.rows[0]
        row.heard = "clock din"
        model.save(row)
        #expect(saved.words == [WordEntry(heard: "clock din", written: "Clocked In")])
        model.delete(row)
        #expect(saved.words == [])
    }

    @Test func emptyRowsAreDeletedNotSaved() {
        let (model, saved) = model([WordEntry(heard: "Sam", written: "Sam")])
        var row = model.rows[0]
        row.written = ""
        model.save(row)
        #expect(model.rows.isEmpty)
        #expect(saved.words == [])
    }

    @Test func fixesAreAddedOnce() {
        let (model, saved) = model([WordEntry(heard: "Sam", written: "Sam")])
        model.add([WordEntry(heard: "Sam", written: "Sam"), WordEntry(heard: "sham", written: "Sam")])
        #expect(saved.words == [WordEntry(heard: "Sam", written: "Sam"), WordEntry(heard: "sham", written: "Sam")])
    }

    @Test func oneWordFromTheMacsAddRowIsAddedOnce() {
        let (model, saved) = model([WordEntry(heard: "Sam", written: "Sam")])
        #expect(model.add(WordEntry(heard: "shiv on", written: "Siobhan")))
        #expect(model.rows.last?.written == "Siobhan" && model.rows.last?.heard == "shiv on")
        #expect(!model.add(WordEntry(heard: "Sam", written: "Sam")), "already there")
        #expect(saved.words == [WordEntry(heard: "Sam", written: "Sam"), WordEntry(heard: "shiv on", written: "Siobhan")])
    }

    @Test func snippetsAreTrimmedAndEmptyOnesRemoved() {
        let (model, saved) = model()
        var snippet = Snippet(trigger: "  my email ", text: "sam@example.com")
        model.save(snippet)
        #expect(saved.snippets?.first?.trigger == "my email")
        snippet.text = ""
        model.save(snippet)
        #expect(saved.snippets == [])
    }
}

@Suite("4.2 Word list: adding a selected word on the Mac")
struct SelectedWordTests {
    @Test func aSelectedNameIsTidiedUp() {
        #expect(WordEntry.fromSelection("Siobhan") == WordEntry(heard: "Siobhan", written: "Siobhan"))
        #expect(WordEntry.fromSelection("  \u{201C}Siobhan,\u{201D} \n")?.written == "Siobhan")
        #expect(WordEntry.fromSelection("(Wispr   Flow).")?.written == "Wispr Flow")
        #expect(WordEntry.fromSelection("O\u{2019}Neill")?.written == "O\u{2019}Neill", "an apostrophe inside stays")
        #expect(WordEntry.fromSelection("iPhone 16")?.written == "iPhone 16")
    }

    @Test func moreThanANameIsNotOffered() {
        for text in ["", "   ", "...", "2026", "Lunch on Friday works for me.", "Siobhan\nKelly",
                     String(repeating: "a", count: 41), "a -> b", "#hashtag"] {
            #expect(WordEntry.fromSelection(text) == nil, "\(text)")
        }
        #expect(WordEntry.fromSelection("Hi there Sam Taylor")?.written == "Hi there Sam Taylor", "four words is fine")
    }

    @Test func theMenuSaysWhetherItsThereAlready() {
        let list = [WordEntry(heard: "shiv on", written: "Siobhan")]
        #expect(SelectedWord("Siobhan.", list: list) == .known("Siobhan"))
        #expect(SelectedWord("Siobhan.", list: list)?.title == "\u{201C}Siobhan\u{201D} is in your dictionary")
        #expect(SelectedWord("payslip", list: list) == .add(WordEntry(heard: "payslip", written: "payslip")))
        #expect(SelectedWord("payslip", list: list)?.title == "Add \u{201C}payslip\u{201D} to your dictionary")
        #expect(SelectedWord("siobhan", list: list) == .add(WordEntry(heard: "siobhan", written: "siobhan")), "small letters are a different spelling")
        #expect(SelectedWord(nil, list: list) == nil)
        #expect(SelectedWord("Two whole sentences here. And another one.", list: list) == nil)
    }
}
