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

    @Test func forAutocorrect() {
        #expect(next.likely(after: "Around the ").isSuperset(of: ["world", "corner", "house"]))
        #expect(next.likely(after: "My favorite ").isSuperset(of: ["color", "colour"]), "either spelling")
        #expect(next.likely(after: "Qwzx ").isEmpty, "never the words for any word at all")
        #expect(next.likely(after: "Around the").isEmpty, "partway through a word")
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
        return offer.look(known ?? self.known)?.entry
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
        #expect(offered("I like Whisper a lot.", "I like Vesper a lot.") == nil)
        #expect(offered("I like Vespa a lot.", "I like Vesper a lot.") == WordEntry(heard: "vespa", written: "Vesper"), "but heard a new way")
    }

    @Test func aNoIsRemembered() {
        let no = DictionaryOffer.Known(words: words, own: [], never: ["Vesper", "Siobhan"])
        #expect(offered("I like Vespa a lot.", "I like Vesper a lot.", no) == nil)
        #expect(offered("Lunch with Shivorn tomorrow.", "Lunch with Siobhan tomorrow.", no) == nil)
        var offer = DictionaryOffer()
        #expect(offer.kept("Siobhan", no) == nil)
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
        #expect(offer.look(known)?.entry.written == "Siobhan")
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

@Suite("4.2 Word list: learning from what you put right")
struct LearningTests {
    private let known = DictionaryOffer.Known(words: words, own: [])

    private func found(_ dictated: String, _ became: String, known: DictionaryOffer.Known? = nil) -> DictionaryOffer.Found? {
        var offer = DictionaryOffer()
        offer.dictated(dictated, at: now)
        _ = offer.changed(before: became, after: nil, at: now)
        return offer.look(known ?? self.known)
    }

    /// The word learnt without asking.
    private func learnt(_ dictated: String, _ became: String) -> String? {
        let found = found(dictated, became)
        return found?.isLearnt == true ? found?.entry.written : nil
    }

    @Test func aWordThatSoundsTheSameIsLearnt() {
        #expect(learnt("I have been using Whisper all day.", "I have been using Vesper all day.") == "Vesper")
        #expect(learnt("I asked cloud about it.", "I asked Claude about it.") == "Claude")
        #expect(learnt("Put it on get hub tonight.", "Put it on GitHub tonight.") == "GitHub")
        #expect(learnt("I tried Whisper flow again.", "I tried Wispr Flow again.")?.hasPrefix("Wispr") == true)
        #expect(learnt("Lunch with Shivorn tomorrow.", "Lunch with Siobhan tomorrow.") == "Siobhan")
        #expect(learnt("It runs on parakeets.", "It runs on Parakeet.") != "Parakeets")
    }

    @Test func realWordsItWasHeardAsAreLeftAlone() {
        #expect(found("I have been using Whisper all day.", "I have been using Vesper all day.")?.entry == WordEntry(heard: "Vesper", written: "Vesper"))
    }

    @Test func theFirstAndLastWordsCount() {
        #expect(learnt("Whisper is working well today.", "Vesper is working well today.") == "Vesper")
        #expect(learnt("I really like using Whisper.", "I really like using Vesper.") == "Vesper")
        #expect(learnt("Whisper is great.", "Vesper is great. See you later on then.") == "Vesper")
    }

    @Test func commonWordsAreNotLearnt() {
        // Changes of mind, small slips and homophones: the model knows these words already.
        for (dictated, became) in [
            ("Lunch on Monday then.", "Lunch on Tuesday then."), ("It was very good today.", "It was really good today."),
            ("I will go to the shop.", "I'll go to the shop."), ("They left there coats here.", "They left their coats here."),
            ("I want to sea it soon.", "I want to see it soon."), ("The plan was good today.", "The plans were good today."),
            ("Ask mark about it soon.", "Ask Mark about it soon."), ("the rose was red today", "The Rose was red today"),
            ("Give it to him later.", "Give it to them later."), ("We went hole in on it.", "We went whole in on it."),
        ] { #expect(found(dictated, became) == nil, "\(became)") }
    }

    @Test func capitalsInsideAWordAre() {
        #expect(learnt("Send it on whatsapp tonight please.", "Send it on WhatsApp tonight please.") == "WhatsApp")
        #expect(found("see you at the park", "See you at the park") == nil)
        #expect(found("please stop doing that", "please STOP doing that") == nil)
    }

    @Test func onlyPartOfALongOneMayBeShown() {
        let long = "We should talk about the plan for next week. " + "It needs a bit more work before we show it to anyone else. " + "I have been using Whisper for most of my messages and it has been working well."
        // iOS gives keyboards only the last sentence or two.
        #expect(learnt(long, "I have been using Vesper for most of my messages and it has been working well.") == "Vesper")
        #expect(learnt(long, "anyone else. I have been using Vesper for most of my messages") == "Vesper")
    }

    @Test func amongOtherText() {
        #expect(learnt("I have been using Whisper all day.", "Hi Sam, hope you're well. I have been using Vesper all day. Speak soon!") == "Vesper")
    }

    @Test func severalAreLearntOneAfterAnother() {
        var offer = DictionaryOffer()
        offer.dictated("I asked cloud whether Whisper was any good.", at: now)
        _ = offer.changed(before: "I asked Claude whether Vesper was any good.", after: nil, at: now)
        #expect(Set([offer.look(known)?.entry.written, offer.look(known)?.entry.written]) == ["Claude", "Vesper"])
        #expect(offer.look(known) == nil)
    }

    @Test func earlierDictationsCountToo() {
        var offer = DictionaryOffer()
        offer.dictated("I have been using Whisper all day.", at: now)
        offer.dictated("It is going quite well so far.", at: now)
        _ = offer.changed(before: "I have been using Vesper all day. It is going quite well so far.", after: nil, at: now)
        #expect(offer.look(known)?.entry.written == "Vesper")
    }

    @Test func notAWordThatIsHalfTyped() {
        var offer = DictionaryOffer()
        offer.dictated("I have been using Whisper all day.", at: now)
        _ = offer.changed(before: "I have been using Vespe", after: " all day.", at: now)
        #expect(offer.look(known, finished: false) == nil)
        _ = offer.changed(before: "I have been using Vesper", after: " all day.", at: now)
        #expect(offer.look(known, finished: false) == nil)
        #expect(offer.look(known)?.entry.written == "Vesper")
    }

    @Test func aSlipIsReplaced() {
        var offer = DictionaryOffer()
        offer.dictated("I have been using Whisper all day.", at: now)
        _ = offer.changed(before: "I have been using Vespr all day.", after: nil, at: now)
        let slip = offer.look(known)
        #expect(slip?.entry.written == "Vespr" && slip?.replacing == nil)
        _ = offer.changed(before: "I have been using Vesper all day.", after: nil, at: now)
        let right = offer.look(known)
        #expect(right?.entry.written == "Vesper" && right?.replacing == slip?.entry)
    }

    @Test func whatHasComeUpDoesNotAgain() {
        var offer = DictionaryOffer()
        offer.dictated("Lunch with Shivorn is at one.", at: now)
        _ = offer.changed(before: "Lunch with Siobhan is at one.", after: nil, at: now)
        #expect(offer.look(known)?.entry == WordEntry(heard: "shivorn", written: "Siobhan"))
        // The keyboard is opened again, and then it's misheard another way.
        var next = DictionaryOffer(offered: offer.offered)
        let knows = DictionaryOffer.Known(words: words, own: ["Siobhan"])
        next.watchAgain("Lunch with Shivorn is at one.", from: now, at: now + 60)
        _ = next.changed(before: "Lunch with Siobhan is at one.", after: nil, at: now + 61)
        #expect(next.look(knows) == nil)
        next.dictated("Dinner with Chivorn is at eight.", at: now + 90)
        _ = next.changed(before: "Dinner with Siobhan is at eight.", after: nil, at: now + 91)
        #expect(next.look(knows)?.entry == WordEntry(heard: "chivorn", written: "Siobhan"))
    }

    @Test func rewritingIsNotPuttingRight() {
        #expect(found("Let's meet at the park tomorrow afternoon for lunch.", "Shall we see each other next Friday evening over dinner?") == nil)
        #expect(found("Yes please.", "Nope thanks.") == nil)
    }

    @Test func aKeyboardOpenedAgainStillSees() {
        var offer = DictionaryOffer()
        offer.watchAgain("I have been using Whisper all day.", from: now, at: now + 60)
        _ = offer.changed(before: "I have been using Vesper all day.", after: nil, at: now + 61)
        #expect(offer.look(known)?.entry.written == "Vesper")
        var late = DictionaryOffer()
        late.watchAgain("I have been using Whisper all day.", from: now, at: now + DictionaryOffer.watched + 1)
        #expect(!late.isWatching)
    }

    @Test func aWordTakenBackOut() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "vesper-removed-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = LinkStore(folder: folder), word = WordEntry(heard: "Vesper", written: "Vesper")
        store.add(word)
        store.remove(word)
        #expect(store.takeAddedWords().isEmpty)
        #expect(store.takeRemovedWords() == [word], "the app may have it already")
        #expect(store.takeRemovedWords().isEmpty)
        store.remove(word)
        store.add(word)
        #expect(store.takeRemovedWords().isEmpty)
        #expect(store.takeAddedWords() == [word])
        store.neverLearn("Vesper")
        store.neverLearn("Vesper")
        #expect(store.neverLearnt() == ["Vesper"])
    }

    @Test func soundingAlike() {
        for (one, other) in [("whisper", "Vesper"), ("cloud", "Claude"), ("get hub", "GitHub"), ("shove on", "Siobhan"), ("neve", "Niamh"),
                             ("tail scale", "Tailscale"), ("jude", "Jude"), ("eva", "Aoife"), ("kieron", "Ciar\u{E1}n"), ("otto lengthy", "Ottolenghi")] {
            #expect(SoundAlike.likeness(one, other) >= SoundAlike.misheard, "\(one), \(other): \(SoundAlike.likeness(one, other))")
        }
        for (one, other) in [("Monday", "Tuesday"), ("really", "very"), ("yes", "no"), ("lunch", "dinner"), ("good", "great"), ("park", "pub"), ("Sam", "Lucy"), ("", "Sam")] {
            #expect(SoundAlike.likeness(one, other) < SoundAlike.misheard, "\(one), \(other): \(SoundAlike.likeness(one, other))")
        }
    }
}

@Suite("4.2 Word list: learning on the Mac")
struct CorrectionWatchTests {
    private let dictation = LastDictation(text: "I have been using Whisper all day. ", app: nil)
    private let known = DictionaryOffer.Known(words: words, own: [])
    private let vesper = [WordEntry(heard: "Vesper", written: "Vesper")]

    @Test func aWordPutRightIsLearntOnce() {
        var watch = CorrectionWatch(dictation)
        let box = "I have been using Vesper all day. ", reading = watch.read(box, before: box)
        #expect(watch.learn(reading, known).map(\.entry) == vesper)
        #expect(watch.learn(reading, known).isEmpty)
        #expect(watch.offers(reading).isEmpty, "learnt, so not offered too")
    }

    @Test func notWhileItIsBeingTyped() {
        var watch = CorrectionWatch(dictation)
        #expect(watch.learn(watch.read("I have been using Vespe all day. ", before: "I have been using Vespe"), known).isEmpty)
        let reading = watch.read("I have been using Vesper all day. ", before: "I have been using Vesper")
        #expect(watch.learn(reading, known).isEmpty)
        #expect(watch.learn(reading, known).map(\.entry) == vesper, "the same twice")
    }

    @Test func aHalfTypedWordIsReplaced() {
        var watch = CorrectionWatch(dictation)
        let half = watch.read("I have been using Vespe all day. ", before: "I have been using Vespe")
        _ = watch.learn(half, known)
        let slip = watch.learn(half, known)
        #expect(slip.map(\.entry.written) == ["Vespe"], "a long pause in the middle of it")
        let whole = watch.read("I have been using Vesper all day. ", before: "I have been using Vesper all day. ")
        let right = watch.learn(whole, known)
        #expect(right.map(\.entry) == vesper && right.first?.replacing == slip.first?.entry)
        #expect(watch.learn(whole, finished: true, known).isEmpty)
    }

    @Test func wherever() {
        // The app doesn't say where the cursor is.
        var watch = CorrectionWatch(dictation)
        let reading = watch.read("I have been using Vesper all day. ", before: nil)
        #expect(watch.learn(reading, known).isEmpty)
        #expect(watch.learn(reading, finished: true, known).map(\.entry) == vesper)
        // In a long document.
        var long = CorrectionWatch(dictation)
        let other = String(repeating: "Nothing to do with it at all. ", count: 200)
        let deep = long.read(other + "I have been using Vesper all day. " + other, before: nil)
        #expect(long.learn(deep, finished: true, known).map(\.entry) == vesper)
    }

    @Test func notOneTakenOutAgain() {
        var watch = CorrectionWatch(dictation)
        let reading = watch.read("I have been using Vesper all day. ", before: nil)
        #expect(watch.learn(reading, finished: true, DictionaryOffer.Known(words: words, own: [], never: ["Vesper"])).isEmpty)
        #expect(watch.offers(reading, never: ["vesper"]).isEmpty)
    }

    @Test func otherFixesAreOfferedOnce() {
        var watch = CorrectionWatch(LastDictation(text: "The meeting has moved to Thursday. ", app: nil))
        let reading = watch.read("The meeting has moved to Friday. ", before: nil)
        #expect(watch.learn(reading, finished: true, known).isEmpty)
        #expect(watch.offers(reading) == [WordEntry(heard: "Thursday", written: "Friday")])
        #expect(watch.offers(reading).isEmpty)
    }

    @Test func itIsReadForTwoMinutes() {
        #expect(CorrectionWatch.looks == CorrectionWatch.looks.sorted())
        #expect(CorrectionWatch.looks.contains(CorrectionWatch.offersAt))
        #expect(CorrectionWatch.looks.last == 120)
    }
}

@Suite("4.2 Word list: fixing the last dictation on the Mac")
struct FixLastTests {
    private let known = DictionaryOffer.Known(words: words, own: [])

    private func learnt(_ dictated: String, _ fixed: String, known: DictionaryOffer.Known? = nil) -> [String] {
        FixLast.learn(LastDictation(text: dictated + " ", app: nil), fixed: fixed, known ?? self.known).map(\.entry.written)
    }

    @Test func aMisheardWordIsLearnt() {
        #expect(learnt("I have been using Whisper all day.", "I have been using Vesper all day.") == ["Vesper"])
        #expect(learnt("Lunch with Shivorn tomorrow.", "Lunch with Siobhan tomorrow.") == ["Siobhan"])
    }

    @Test func evenOneThatDoesNotSoundAlike() {
        // Only offered when it's put right in the text box; in the window it's plainly a fix.
        #expect(learnt("The new app is called Murmur.", "The new app is called Vesper.") == ["Vesper"])
    }

    @Test func aShortOnePutRightAllAtOnce() {
        let one = FixLast.learn(LastDictation(text: "Shavon ", app: nil), fixed: "Siobhan", known)
        #expect(one.map(\.entry) == [WordEntry(heard: "shavon", written: "Siobhan")])
        #expect(learnt("Shavon here.", "Siobhan here.") == ["Siobhan"])
        #expect(learnt("Thanks Shavon.", "Thanks Siobhan.") == ["Siobhan"])
        // The text box watch can't be sure a box with none of the same words is this dictation.
        #expect(LastDictation(text: "Shavon ", app: nil).changes(in: "Siobhan").isEmpty)
    }

    @Test func aChangeOfMindIsNotLearnt() {
        #expect(learnt("The meeting has moved to Thursday.", "The meeting has moved to Friday.").isEmpty)
        #expect(learnt("See you on Monday at the park.", "See you on Tuesday at the pub.").isEmpty)
        #expect(learnt("Send it to me.", "Send it to me tonight.").isEmpty, "a word added")
    }

    @Test func aRewriteIsNotLearnt() {
        #expect(learnt("Shavon and Bryony and Neeve and Sersha and Eefa are coming.",
                       "Siobhan and Briony and Niamh and Saoirse and Aoife are coming.").isEmpty)
    }

    @Test func notOneTakenOutAgain() {
        #expect(learnt("I have been using Whisper all day.", "I have been using Vesper all day.",
                       known: DictionaryOffer.Known(words: words, own: [], never: ["Vesper"])).isEmpty)
    }

    @Test func theFixedTextKeepsItsSpaces() {
        let last = LastDictation(text: " Lunch with Shavon. ", app: nil)
        #expect(FixLast.text(last, fixed: "Lunch with Siobhan.") == " Lunch with Siobhan. ")
        #expect(FixLast.text(last, fixed: "Lunch with Siobhan.\n") == " Lunch with Siobhan. ")
        #expect(FixLast.text(last, fixed: "  Lunch with Shavon. ") == nil, "nothing changed")
        #expect(FixLast.text(last, fixed: "   ") == nil, "emptied: use Undo for that")
    }

    @Test func whatThePillSays() {
        #expect(FixLast.message(learnt: [], pasted: true) == "Fixed.")
        #expect(FixLast.message(learnt: ["Siobhan"], pasted: true) == "Fixed. Learnt \u{201C}Siobhan\u{201D} for next time.")
        #expect(FixLast.message(learnt: ["Siobhan", "Vesper", "Niamh"], pasted: true).contains("\u{201C}Siobhan\u{201D} and \u{201C}Vesper\u{201D}"))
        #expect(FixLast.message(learnt: [], pasted: false) == "Copied the fixed text: select the old words and press \u{2318}V.")
    }

    @Test func theShortcutIsControlCommandE() {
        #expect(Shortcuts.isFix(keyCode: 14, command: true, control: true, option: false, shift: false))
        #expect(!Shortcuts.isFix(keyCode: 14, command: true, control: false, option: false, shift: false), "Command-E is the app's own")
        #expect(!Shortcuts.isFix(keyCode: 14, command: true, control: true, option: false, shift: true))
        #expect(!Shortcuts.isFix(keyCode: 6, command: true, control: true, option: false, shift: false))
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
