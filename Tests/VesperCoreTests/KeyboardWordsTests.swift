import Foundation
import Testing
@testable import VesperCore

private func keyboardFile(_ name: String) -> Data {
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    return (try? Data(contentsOf: root.appending(path: "iPhone/Keyboard/\(name)"))) ?? Data()
}

private let words = TypingWords(keyboardFile("words.txt"))
private let next = NextWords(keyboardFile("next-words.txt"))
private let now = Date(timeIntervalSince1970: 1_800_000_000)

@Suite("9.2 The Vesper keyboard: the next word")
struct NextWordsTests {
    @Test func looksAtTheLastTwoWords() {
        #expect(NextWords.contexts("How are ") == ["how are", "are", "*"])
        #expect(NextWords.contexts("Yes. How ") == ["^ how", "how", "*"])
        #expect(NextWords.contexts("How ") == ["^ how", "how", "*"])
        #expect(NextWords.contexts("I don\u{2019}t ") == ["i don't", "don't", "*"])
    }

    @Test func startsASentence() {
        for before in ["", "Hello. ", "Really? ", "Wow!\n", "Hello\n"] { #expect(NextWords.contexts(before) == ["^"], "after \(before)") }
    }

    @Test func nothingPartwayThroughAWord() {
        #expect(NextWords.contexts("Hel") == [])
        #expect(NextWords.contexts("Hello.") == [])
        #expect(next.words(after: "Hel", british: true) == [])
    }

    @Test func afterCommasAndNumbers() {
        #expect(NextWords.contexts("Well, ") == [",", "*"])
        #expect(NextWords.contexts("At 6 ") == ["#"])
        #expect(NextWords.contexts("(hi) ") == ["*"])
    }

    @Test func theRealList() {
        #expect(next.words(after: "How are ", british: true).first == "you")
        #expect(next.words(after: "Thank ", british: true).first == "you")
        #expect(next.words(after: "I am looking forward ", british: true).first == "to")
        #expect(next.words(after: "", british: true).contains("I"))
        for before in ["", "See you ", "I'm on my ", "Would you like ", "qzxv ", "At 6 "] {
            let found = next.words(after: before, british: true)
            #expect(found.count == 3, "after \(before)")
            #expect(Set(found).count == found.count)
        }
    }

    @Test func noListMeansNoWords() {
        #expect(NextWords(Data()).words(after: "How are ", british: true) == [])
    }

    @Test func findsEveryLine() throws {
        // Each first word found, from the first line to the last.
        let lines = String(decoding: keyboardFile("next-words.txt"), as: UTF8.self).split(separator: "\n")
        #expect(lines.count > 10_000)
        for place in stride(from: 0, to: lines.count, by: 97) + [lines.count - 1] {
            let parts = lines[place].split(separator: "\t"), context = parts[0].split(separator: " ")
            guard context.allSatisfy({ $0.first!.isLetter }), context.count < 3 else { continue }
            let before = (context.count == 2 ? "" : "6 ") + parts[0] + " "
            let expected = String(parts[1].split(separator: " ")[0])
            #expect(next.words(after: before, british: false, limit: 1) == [expected], "after \(before)")
        }
    }

    @Test func inTheBar() {
        let layout = KeyboardLayout(.letters, width: 393, globe: false)
        var help = KeyTyping.Help(autocorrect: Autocorrect(words: words), places: LetterPlaces(layout), nextWords: next)
        let typing = KeyTyping()
        #expect(typing.suggestions(before: "How are ", after: nil, help: help).first == Suggestion(text: "you", kind: .word))
        #expect(typing.suggestions(before: nil, after: nil, help: help).allSatisfy { $0.text.first!.isUppercase })
        #expect(typing.suggestions(before: "Hello. ", after: nil, help: help).allSatisfy { $0.text.first!.isUppercase })
        #expect(typing.suggestions(before: "How are ", after: "things", help: help).isEmpty, "in front of a word")
        #expect(typing.suggestions(before: "How are ", after: nil, help: nil).isEmpty)
        help.capitals = .all
        #expect(typing.suggestions(before: "HOW ARE ", after: nil, help: help).first?.text == "YOU")
    }

    @Test func pickingOneGoesOnToTheNext() {
        let layout = KeyboardLayout(.letters, width: 393, globe: false)
        let help = KeyTyping.Help(autocorrect: Autocorrect(words: words), places: LetterPlaces(layout), nextWords: next)
        var typing = KeyTyping()
        let first = typing.suggestions(before: nil, after: nil, help: help)[0]
        #expect(typing.pick(first, before: nil, after: nil) == LiveEdit(delete: 0, type: first.text + " "))
        #expect(!typing.suggestions(before: first.text + " ", after: nil, help: help).isEmpty)
        // A mark straight after takes the place of the space.
        #expect(typing.pick(Suggestion(text: "you", kind: .word), before: "How are ", after: nil) == LiveEdit(delete: 0, type: "you "))
        #expect(typing.mark("?", before: "How are you ", after: nil, at: now, help: help) == LiveEdit(delete: 1, type: "?"))
    }
}

@Suite("4.2 Word list: adding a word on the iPhone keyboard")
struct DictionaryOfferTests {
    private let known = DictionaryOffer.Known(words: words, own: ["Vesper"])

    /// What's offered once a dictation has become something else.
    private func offered(_ dictated: String, _ became: String, _ known: DictionaryOffer.Known? = nil) -> WordEntry? {
        var offer = DictionaryOffer()
        offer.dictated(dictated, at: now)
        _ = offer.changed(before: dictated, after: nil, at: now)
        _ = offer.changed(before: became, after: nil, at: now)
        return offer.look(known ?? self.known)
    }

    @Test func aNamePutRightIsOffered() {
        #expect(offered("Lunch with Shivorn tomorrow.", "Lunch with Siobhan tomorrow.") == WordEntry(heard: "shivorn", written: "Siobhan"))
        #expect(offered("I'm meeting Kieron.", "I'm meeting Ciar\u{E1}n.")?.written == "Ciar\u{E1}n")
        #expect(offered("Ask Shivorn.", "Ask Siobhan.")?.written == "Siobhan", "even in a short one")
    }

    @Test func realWordsAreNotChangedEveryTime() {
        // "Shove" is a word in its own right, so only the name itself is added.
        #expect(offered("Lunch with Shove tomorrow.", "Lunch with Siobhan tomorrow.") == WordEntry(heard: "Siobhan", written: "Siobhan"))
    }

    @Test func changesOfMindAreNot() {
        #expect(offered("Lunch on Monday then.", "Lunch on Tuesday then.") == nil)
        #expect(offered("It was very good today.", "It was really good today.") == nil)
        #expect(offered("Come at six today.", "Come at 6.30 today.") == nil)
        #expect(offered("Lunch with Sam tomorrow.", "Lunch with Sam tomorrow.") == nil)
        #expect(offered("Lunch with Sam tomorrow.", "Something else altogether, written again.") == nil)
    }

    @Test func wordsAlreadyThereAreNot() {
        #expect(offered("I like Vespa a lot.", "I like Vesper a lot.") == nil)
    }

    @Test func eachIsOfferedOnce() {
        var offer = DictionaryOffer()
        for _ in 0..<2 {
            offer.dictated("Lunch with Shivorn tomorrow.", at: now)
            _ = offer.changed(before: "Lunch with Siobhan tomorrow.", after: nil, at: now)
        }
        #expect(offer.look(known) != nil)
        #expect(offer.look(known) == nil)
    }

    @Test func evenOnceTheMessageIsSent() {
        var offer = DictionaryOffer()
        offer.dictated("Lunch with Shivorn tomorrow.", at: now)
        #expect(offer.changed(before: "Lunch with Siobhan", after: " tomorrow.", at: now) == false)
        #expect(offer.changed(before: nil, after: nil, at: now) == true, "emptied")
        #expect(offer.look(known)?.written == "Siobhan")
    }

    @Test func notForEver() {
        var offer = DictionaryOffer()
        offer.dictated("Lunch with Shivorn tomorrow.", at: now)
        _ = offer.changed(before: "Lunch with Siobhan tomorrow.", after: nil, at: now.addingTimeInterval(DictionaryOffer.watched + 1))
        #expect(offer.look(known) == nil)
        offer.dictated("Lunch with Shivorn tomorrow.", at: now)
        _ = offer.changed(before: "Lunch with Siobhan tomorrow.", after: nil, at: now)
        offer.forget()
        #expect(offer.look(known) == nil)
    }

    @Test func aWordAutocorrectShouldHaveLeft() {
        var offer = DictionaryOffer()
        #expect(offer.kept("Siobhan", known)?.written == "Siobhan")
        #expect(offer.kept("Siobhan", known) == nil, "once")
        #expect(offer.kept("their", known) == nil)
        #expect(offer.kept("Vesper", known) == nil)
        #expect(offer.kept("hm", known) == nil)
    }

    @Test func typingSaysWhichWasKept() {
        let layout = KeyboardLayout(.letters, width: 393, globe: false)
        let help = KeyTyping.Help(autocorrect: Autocorrect(words: words), places: LetterPlaces(layout))
        var typing = KeyTyping()
        for letter in "teh" { _ = typing.letter(String(letter), at: layout.key(.letter(String(letter))).map { CGPoint(x: $0.face.midX, y: $0.face.midY) }) }
        #expect(typing.mark(" ", before: "teh", after: nil, at: now, help: help) == LiveEdit(delete: 2, type: "he "))
        #expect(typing.takeKept() == nil)
        _ = typing.delete(before: "the ")
        #expect(typing.takeKept() == "teh")
        #expect(typing.takeKept() == nil, "once")
    }

    @Test func waitsForTheApp() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "vesper-added-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = LinkStore(folder: folder), word = WordEntry(heard: "shivorn", written: "Siobhan")
        #expect(store.addedWords().isEmpty)
        store.add(word)
        store.add(word)
        store.add(WordEntry(heard: "Vesper", written: "Vesper"))
        #expect(store.addedWords().count == 2)
        #expect(store.takeAddedWords().first == word)
        #expect(store.takeAddedWords().isEmpty)
    }
}

@Suite("9.2 The Vesper keyboard: emoji")
struct EmojiTests {
    private let list = EmojiList(String(decoding: keyboardFile("emoji.txt"), as: UTF8.self))

    @Test func theGroupsAreTheIPhonesOwn() {
        #expect(list.groups.count == 8)
        #expect(list.groups.first?.name == "Smileys & People")
        #expect(list.groups.last?.name == "Flags")
        #expect(list.groups[0].emoji.first == "\u{1F600}")
    }

    @Test func eachIsOneCharacterAndThereOnce() {
        let all = list.groups.flatMap(\.emoji)
        #expect(all.count > 1_500)
        #expect(Set(all).count == all.count)
        #expect(all.allSatisfy { $0.count == 1 })
    }

    @Test func theOnesUsedLatelyComeFirst() {
        #expect(list.with(recent: []) == list.groups)
        #expect(list.with(recent: ["\u{1F600}"]).first?.emoji == ["\u{1F600}"])
        #expect(EmojiList.recent(["a", "b", "c"], adding: "c") == ["c", "a", "b"])
        #expect(EmojiList.recent((0..<40).map(String.init), adding: "x").count == EmojiList.mostRecent)
    }
}
