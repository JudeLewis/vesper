import CoreGraphics
import Foundation
import Testing
@testable import VesperCore

/// The keyboard's real word list, as it ships.
private let words: TypingWords = {
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    return TypingWords((try? Data(contentsOf: root.appending(path: "iPhone/Keyboard/words.txt"))) ?? Data())
}()

/// Words that may be contractions without their apostrophe, as they ship.
private let twins: Twins = {
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    return Twins((try? Data(contentsOf: root.appending(path: "iPhone/Keyboard/twins.txt"))) ?? Data())
}()

/// Which of the commonest words follow which, as they ship.
private let pairs: WordPairs = {
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    return WordPairs((try? Data(contentsOf: root.appending(path: "iPhone/Keyboard/pairs.txt"))) ?? Data())
}()

/// Which words follow which, as they ship.
private let wordsAfter: WordsAfter = {
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    return WordsAfter((try? Data(contentsOf: root.appending(path: "iPhone/Keyboard/words-after.txt"))) ?? Data())
}()

/// An iPhone 16's keys.
private let layout = KeyboardLayout(.letters, width: 393, globe: false)
private let places = LetterPlaces(layout)
private let now = Date(timeIntervalSince1970: 1_800_000_000)

private func middle(_ letter: String) -> CGPoint {
    let face = layout.key(.letter(letter))!.face
    return CGPoint(x: face.midX, y: face.midY)
}

@Suite("9.2 The Vesper keyboard: where the keys are")
struct KeyboardLayoutTests {
    @Test(arguments: [320.0, 375, 393, 440, 852], [true, false])
    func everyTouchHasOneKey(width: Double, globe: Bool) {
        for layout in [KeyboardPage.letters, .numbers, .symbols].map({ KeyboardLayout($0, width: width, globe: globe) }) {
            for x in stride(from: 0.5, to: width, by: 3) {
                for y in stride(from: 0.5, to: Double(layout.height), by: 3) {
                    #expect(layout.keys.filter { $0.touch.contains(CGPoint(x: x, y: y)) }.count == 1, "at \(x), \(y)")
                }
            }
            #expect(Set(layout.keys.map(\.kind)).count == layout.keys.count, "no key twice")
        }
    }

    /// Measured on an iPhone 17 Pro Max's own keyboard.
    @Test func theKeysAreTheSizeOfTheIPhonesOwn() {
        let big = KeyboardLayout(.letters, width: 440, globe: false)
        func near(_ kind: KeyKind, _ width: CGFloat) { #expect(abs(big.key(kind)!.face.width - width) < 1, "\(kind)") }
        near(.letter("q"), 37.3)
        near(.shift, 50)
        near(.page(.numbers), 48)
        near(.page(.emoji), 48)
        near(.space, 210)
        near(.newLine, 102)
        #expect(big.key(.letter("q"))!.face.height == 45)
        #expect(layout.key(.character(".")) == nil, "nor has the iPhone's own")
    }

    @Test func thePagesLeadToEachOther() {
        func pages(_ page: KeyboardPage) -> [KeyboardPage] {
            KeyboardLayout(page, width: 393, globe: false).keys.compactMap { if case .page(let page) = $0.kind { page } else { nil } }
        }
        #expect(pages(.letters) == [.numbers, .emoji])
        #expect(pages(.numbers) == [.symbols, .letters, .emoji])
        #expect(pages(.symbols) == [.numbers, .letters, .emoji])
    }

    @Test func poundsOrDollarsByTheEnglish() {
        #expect(KeyboardLayout(.numbers, width: 393, globe: false, british: true).key(.character("\u{A3}")) != nil)
        #expect(KeyboardLayout(.numbers, width: 393, globe: false, british: false).key(.character("$")) != nil)
        #expect(KeyboardLayout(.symbols, width: 393, globe: false, british: true).key(.character("$")) != nil)
    }

    /// The keyboard has no width yet the first time it's drawn.
    @Test(arguments: [0.0, 1, 10, 50, 199]) func noWidthYet(width: Double) {
        for page in [KeyboardPage.letters, .numbers, .symbols, .emoji] {
            for key in KeyboardLayout(page, width: width, globe: true).keys { #expect(key.face.width >= 0 && key.touch.width >= 0) }
        }
    }

    @Test func everyLetterIsThere() {
        #expect("abcdefghijklmnopqrstuvwxyz".allSatisfy { layout.key(.letter(String($0))) != nil })
    }

    @Test func theMiddleOfEachKeyIsThatKey() {
        for key in layout.keys { #expect(layout.key(at: CGPoint(x: key.face.midX, y: key.face.midY)) == key) }
    }
}

@Suite("9.2 The Vesper keyboard: fingers on the keys")
struct KeyTouchesTests {
    @Test func aLetterCountsWhenTheFingerLifts() {
        var touches = KeyTouches()
        #expect(touches.began(1, on: .letter("h"), at: middle("h")) == [.pressed(.letter("h"))])
        #expect(touches.raised == .letter("h"))
        #expect(touches.ended(1) == [.act(.letter("h"), at: middle("h"))])
        #expect(touches.raised == nil)
        #expect(touches.pressed.isEmpty)
    }

    @Test func slidingToAnotherKeyTypesThatOne() {
        var touches = KeyTouches()
        _ = touches.began(1, on: .letter("h"), at: middle("h"))
        touches.moved(1, to: middle("j"), on: layout)
        #expect(touches.raised == .letter("j"))
        #expect(touches.ended(1) == [.act(.letter("j"), at: nil)])
    }

    @Test func aSmallWobbleIsNotASlide() {
        var touches = KeyTouches()
        let edge = CGPoint(x: middle("h").x + 17, y: middle("h").y)
        _ = touches.began(1, on: .letter("h"), at: edge)
        touches.moved(1, to: CGPoint(x: edge.x + 8, y: edge.y), on: layout)
        #expect(touches.ended(1) == [.act(.letter("h"), at: edge)])
    }

    // Fast thumbs roll as they lift: "Mary" came out "Ary", "eating" "eatibv" (17 Dec 2026).
    private var key: CGFloat { layout.keyWidth }

    @Test func aQuickTapThatRollsTypesWhereItLanded() {
        // At the start of a word, where a short swipe used to swallow the letter.
        var touches = KeyTouches()
        _ = touches.began(1, on: .letter("f"), at: middle("f"), time: 0, swipeFrom: key * KeyTouches.swipe)
        touches.moved(1, to: CGPoint(x: middle("f").x + 0.9 * key, y: middle("f").y), time: 0.06, on: layout)
        #expect(touches.trail.isEmpty, "no swipe line flashes")
        #expect(touches.pressed == [.letter("f")])
        #expect(touches.ended(1, at: 0.09) == [.act(.letter("f"), at: middle("f"))])
        // In the middle of one, where it typed the key next door.
        _ = touches.began(2, on: .letter("n"), at: middle("n"), time: 1, swipeFrom: key * KeyTouches.swipeMidWord)
        touches.moved(2, to: CGPoint(x: middle("n").x - 0.6 * key, y: middle("n").y + 4), time: 1.08, on: layout)
        #expect(touches.ended(2, at: 1.1) == [.act(.letter("n"), at: middle("n"))])
    }

    @Test func theOtherThumbLandingMeansItWasATap() {
        var touches = KeyTouches()
        _ = touches.began(1, on: .letter("o"), at: middle("o"), time: 0, swipeFrom: key * KeyTouches.swipe)
        touches.moved(1, to: CGPoint(x: middle("o").x - 0.9 * key, y: middle("o").y + 10), time: 0.05, on: layout)
        #expect(touches.finishOthers(at: 0.07) == [.act(.letter("o"), at: middle("o"))])
    }

    @Test func realSwipesAndSlidesStillWork() {
        // A swipe across the keys, at a swiping pace.
        var touches = KeyTouches()
        _ = touches.began(1, on: .letter("t"), at: middle("t"), time: 0, swipeFrom: key * KeyTouches.swipe)
        touches.moved(1, to: middle("h"), time: 0.12, on: layout)
        touches.moved(1, to: middle("e"), time: 0.25, on: layout)
        #expect(touches.ended(1, at: 0.27).first.map { if case .swipe = $0 { true } else { false } } == true)
        // A quick one that crosses the keyboard is a swipe too ("to"), its end only arriving as it lifts.
        _ = touches.began(2, on: .letter("t"), at: middle("t"), time: 1, swipeFrom: key * KeyTouches.swipe)
        touches.moved(2, to: CGPoint(x: middle("t").x + key, y: middle("t").y), time: 1.04, on: layout)
        #expect(touches.isSwiping(2), "so the keys pass on its last moves before it lifts")
        touches.moved(2, to: middle("o"), time: 1.09, on: layout)
        #expect(touches.ended(2, at: 1.1).first.map { if case .swipe = $0 { true } else { false } } == true)
        // A finger that stays down, then slides to put a letter right.
        _ = touches.began(3, on: .letter("h"), at: middle("h"), time: 2, swipeFrom: key * KeyTouches.swipeMidWord)
        touches.moved(3, to: middle("j"), time: 2.4, on: layout)
        #expect(touches.ended(3, at: 2.45) == [.act(.letter("j"), at: nil)])
    }

    @Test func theNextFingerFinishesTheOneBefore() {
        var touches = KeyTouches()
        _ = touches.began(1, on: .letter("t"), at: middle("t"))
        #expect(touches.finishOthers() == [.act(.letter("t"), at: middle("t"))])
        _ = touches.began(2, on: .letter("h"), at: middle("h"))
        #expect(touches.ended(1).isEmpty, "t is typed only once")
        #expect(touches.ended(2) == [.act(.letter("h"), at: middle("h"))])
    }

    @Test func shiftAndDeleteActAtOnce() {
        var touches = KeyTouches()
        #expect(touches.began(1, on: .shift, at: .zero) == [.pressed(.shift), .act(.shift, at: .zero)])
        #expect(touches.ended(1).isEmpty)
        #expect(touches.began(2, on: .delete, at: .zero) == [.pressed(.delete), .act(.delete, at: .zero)])
        #expect(touches.pressed == [.delete])
        #expect(touches.ended(2) == [.stopDeleting])
    }

    @Test func aTouchTakenAwayTypesNothing() {
        var touches = KeyTouches()
        _ = touches.began(1, on: .letter("h"), at: middle("h"))
        #expect(touches.cancelled(1).isEmpty)
        _ = touches.began(2, on: .delete, at: .zero)
        #expect(touches.cancelled(2) == [.stopDeleting], "delete never keeps going by itself")
        _ = touches.began(3, on: .delete, at: .zero)
        #expect(touches.finishOthers() == [.stopDeleting], "nor while another key is pressed")
    }

    @Test func slidingWellOffReturnLetsItGo() {
        var touches = KeyTouches()
        let key = layout.key(.newLine)!.touch
        _ = touches.began(1, on: .newLine, at: CGPoint(x: key.midX, y: key.midY))
        touches.moved(1, to: CGPoint(x: key.midX, y: key.minY - 60), on: layout)
        #expect(touches.pressed.isEmpty)
        #expect(touches.ended(1).isEmpty)
    }
}

@Suite("9.2 The Vesper keyboard: smart keys")
struct SmartKeysTests {
    private func letter(_ point: CGPoint, under: String, after soFar: String) -> String {
        SmartKeys.letter(at: point, under: under, places: places, chances: words.nextLetter(after: soFar))
    }

    @Test func aTouchBetweenTwoKeysGoesToTheLikelyLetter() {
        // Just on r's side of the line between e and r: "th" is far more often followed by e.
        let point = CGPoint(x: (middle("e").x + middle("r").x) / 2 + 3, y: middle("e").y)
        #expect(letter(point, under: "r", after: "th") == "e")
        #expect(letter(point, under: "r", after: "wo") == "r")
    }

    @Test func theMiddleOfAKeyAlwaysTypesIt() {
        for soFar in ["", "th", "becaus", "zz"] {
            for under in "abcdefghijklmnopqrstuvwxyz".map(String.init) {
                #expect(letter(middle(under), under: under, after: soFar) == under)
                #expect(letter(CGPoint(x: middle(under).x + 8, y: middle(under).y - 10), under: under, after: soFar) == under)
            }
        }
    }

    @Test func theNextLetterAddsUpToOne() {
        for soFar in ["", "t", "th", "zzz", "i'm"] {
            #expect(abs(words.nextLetter(after: soFar).reduce(0, +) - 1) < 0.02)
        }
    }
}

@Suite("9.2 The Vesper keyboard: the words before")
struct WordsBeforeTests {
    private let autocorrect = Autocorrect(words: words, pairs: pairs)

    static let looked: [(before: String, two: String?, one: String?)] = [
        ("", nil, "^"), ("Hello. ", nil, "^"), ("Hi\n", nil, "^"), ("The ", "^ the", "the"), ("The quick ", "the quick", "quick"),
        ("I don't ", "i dont", "dont"), ("I don\u{2019}t ", "i dont", "dont"), ("Hi, ", nil, ","), ("At 5 ", nil, "#"),
        ("The quick", nil, nil), ("See #the ", nil, nil),
    ]

    @Test(arguments: looked)
    func whatIsLookedUp(_ case: (before: String, two: String?, one: String?)) {
        let found = WordsAfter.contexts(`case`.before)
        #expect(found.two == `case`.two && found.one == `case`.one, "\(`case`.before)")
    }

    @Test func findsEveryLine() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let lines = try String(contentsOf: root.appending(path: "iPhone/Keyboard/words-after.txt"), encoding: .utf8).split(separator: "\n")
        #expect(lines.count > 10_000)
        // Sorted by their bytes, as finding a line by halves needs.
        #expect(zip(lines, lines.dropFirst()).allSatisfy { Array($0.utf8).lexicographicallyPrecedes(Array($1.utf8)) })
        for place in stride(from: 0, to: lines.count, by: 101) + [lines.count - 1] {
            let parts = lines[place].split(separator: "\t")
            let first = parts[1].split(separator: " ")[2]
            #expect(wordsAfter.line(for: String(parts[0]))?.words.first?.0 == Array(first.utf8), "\(parts[0])")
        }
    }

    @Test func chancesAddUpToNoMoreThanOne() {
        for before in ["", "Thank ", "The quick ", "I don't ", "Qwzx "] {
            let chances = wordsAfter.chances(after: before)
            #expect(chances.words.values.reduce(0, +) + chances.rest <= 1.000_001, "\(before)")
            #expect(chances.rest > 0)
        }
        #expect(wordsAfter.chances(after: "Thank ").words.max { $0.value < $1.value }?.key == Array("you".utf8))
        #expect(wordsAfter.chances(after: "Qwzx ").words.isEmpty, "nothing known about it")
    }

    /// The letter for a touch, as the keyboard works it out.
    private func letter(_ point: CGPoint, typed: String, before: String, list: WordsAfter? = wordsAfter) -> String {
        var typing = KeyTyping()
        for letter in typed { _ = typing.letter(String(letter), at: nil) }
        guard case .letter(let under)? = layout.key(at: point)?.kind else { return "" }
        return SmartKeys.letter(at: point, under: under, places: places, chances: typing.nextLetter(before: before + typed, words: words, wordsAfter: list))
    }

    @Test func smartKeysWeighTheWordsBefore() {
        // Halfway between x and c after "fo": c by the word alone ("focus"), x after "brown" ("brown fox").
        let between = CGPoint(x: (middle("x").x + middle("c").x) / 2, y: middle("x").y)
        #expect(letter(between, typed: "fo", before: "The quick brown ", list: nil) == "c")
        #expect(letter(between, typed: "fo", before: "The quick brown ") == "x")
        // The first letter too: somewhere between t and y types t to start a sentence, and y after "Thank".
        let touches = stride(from: 0.3, through: 0.7, by: 0.02).map { CGPoint(x: middle("t").x + (middle("y").x - middle("t").x) * $0, y: middle("t").y) }
        #expect(touches.contains { letter($0, typed: "", before: "") == "t" && letter($0, typed: "", before: "Thank ") == "y" })
        #expect(!touches.contains { letter($0, typed: "", before: "") == "y" && letter($0, typed: "", before: "Thank ") == "t" })
    }

    @Test func theMiddleOfAKeyStillAlwaysTypesIt() {
        for before in ["", "Thank ", "The quick brown ", "I don't "] {
            for under in "abcdefghijklmnopqrstuvwxyz".map(String.init) {
                #expect(letter(middle(under), typed: "", before: before) == under, "\(under) after \(before)")
                #expect(letter(middle(under), typed: "th", before: before) == under, "\(under) after \(before)th")
            }
        }
    }

    @Test func autocorrectWeighsTheWordsBefore() {
        // n touched in its middle: too far from "brown" by itself, but not after "The quick".
        let points = "nrown".map { Optional(middle(String($0))) }
        #expect(autocorrect.reading(of: "nrown", points: points, places: places).correction == nil)
        #expect(autocorrect.reading(of: "nrown", points: points, places: places, following: wordsAfter.chances(after: "The quick ")).correction == "brown")
    }

    @Test(arguments: [("I met ", "zainab"), ("Ask ", "kiera"), ("Thanks ", "siobhan"), ("with ", "niamh"), ("with ", "oisin")])
    func namesStay(before: String, name: String) {
        #expect(!words.contains(name))
        #expect(autocorrect.reading(of: name, places: places, following: wordsAfter.chances(after: before)).correction == nil, "\(name) after \(before)")
    }
}

@Suite("9.2 The Vesper keyboard: the word list")
struct TypingWordsTests {
    @Test func theListIsSortedAndTidy() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let text = try String(contentsOf: root.appending(path: "iPhone/Keyboard/words.txt"), encoding: .utf8)
        let lines = text.split(separator: "\n")
        let keys = lines.map { String($0.prefix { $0 != " " }) }
        #expect(zip(keys, keys.dropFirst()).allSatisfy { $0 < $1 }, "sorted, with no word twice")
        #expect(keys.allSatisfy { $0.utf8.allSatisfy { $0 >= 97 && $0 <= 122 } })
        #expect(words.count == lines.count)
    }

    @Test func bothSpellingsAreRealAndTheChosenOneIsOffered() {
        for word in ["colour", "color", "centre", "center", "organise", "organize"] { #expect(words.contains(word)) }
        #expect(words.endings(of: "favour", limit: 3, british: true).first == "favourite")
        #expect(words.endings(of: "colo", limit: 1, british: true) == ["colour"])
        #expect(words.endings(of: "colo", limit: 1, british: false) == ["color"])
    }

    @Test func noRudeWordsAreOffered() {
        #expect(words.contains("shit"), "it's a real word, so it's never changed")
        #expect(!words.endings(of: "shi", limit: 50, british: true).contains("shit"))
        #expect(Autocorrect(words: words).reading(of: "shitt", places: places).correction != "shit")
    }

    @Test func anEmptyListDoesNothing() {
        let empty = TypingWords(Data())
        #expect(empty.count == 0)
        #expect(!empty.contains("the"))
        #expect(empty.endings(of: "th", limit: 3, british: true).isEmpty)
        #expect(Autocorrect(words: empty).reading(of: "teh", places: places) == Autocorrect.Reading())
        #expect(empty.nextLetter(after: "th").count == 26)
    }
}

@Suite("9.2 The Vesper keyboard: autocorrect")
struct AutocorrectTests {
    private let autocorrect = Autocorrect(words: words)

    private func fixed(_ word: String, namelike: Bool = false) -> String? {
        autocorrect.reading(of: word, places: places, namelike: namelike).correction
    }

    @Test(arguments: [
        ("teh", "the"), ("hte", "the"), ("adn", "and"), ("becuase", "because"), ("recieve", "receive"), ("definately", "definitely"),
        ("tomorow", "tomorrow"), ("freind", "friend"), ("thier", "their"), ("jsut", "just"), ("woudl", "would"), ("hekko", "hello"),
        ("peolpe", "people"), ("birhtday", "birthday"), ("probaly", "probably"), ("Tommorow", "Tomorrow"), ("alot", "a lot"),
    ])
    func slipsArePutRight(typed: String, meant: String) {
        #expect(fixed(typed) == meant)
    }

    @Test(arguments: [("dont", "don't"), ("im", "I'm"), ("ive", "I've"), ("cant", "can't"), ("Youre", "You're"), ("i", "I"), ("monday", "Monday"), ("london", "London")])
    func apostrophesAndCapitals(typed: String, meant: String) {
        #expect(fixed(typed) == meant)
    }

    @Test(arguments: ["hello", "Hello", "its", "well", "were", "ill", "form", "lets", "colour", "color", "gonna", "lol", "omw", "may", "will"])
    func realWordsAreLeftAlone(word: String) {
        #expect(fixed(word) == nil)
    }

    @Test(arguments: ["NHS", "iPhone", "McDonald", "qx", "x", "don't", "café", "b2b", "Sams"])
    func whatsMeantIsLeftAlone(word: String) {
        #expect(fixed(word) == nil)
    }

    @Test func wordsTheIPhoneKnowsAreLeftAlone() {
        #expect(autocorrect.reading(of: "hekko", places: places, isReal: { _ in true }).correction == nil)
    }

    @Test func theUsersOwnWordsWin() {
        var mine = autocorrect
        mine.setOwn(["Vesper", "Wispr Flow", "Niamh"])
        #expect(mine.reading(of: "vesper", places: places).correction == "Vesper")
        #expect(mine.reading(of: "Vesper", places: places).correction == nil)
        #expect(mine.reading(of: "niamh", places: places).correction == "Niamh")
        #expect(mine.reading(of: "wispr", places: places).correction == "Wispr")
        #expect(mine.reading(of: "flow", places: places).correction == nil, "an ordinary word, in a phrase")
    }

    @Test func contactsAndTextReplacements() {
        var mine = autocorrect
        mine.names = ["siobhan": "Siobhan", "will": "Will", "omw": "On my way!"]
        #expect(mine.reading(of: "siobhan", places: places).correction == "Siobhan")
        #expect(mine.reading(of: "will", places: places).correction == nil, "a name, but an ordinary word too")
        #expect(mine.reading(of: "omw", places: places).correction == "On my way!")
    }

    @Test func wordsWithoutACapitalToStartKeepIt() {
        var mine = autocorrect
        mine.setOwn(["iPhone"])
        mine.names = ["eml": "sam@example.com"]
        #expect(mine.reading(of: "Iphone", places: places).correction == "iPhone")
        #expect(mine.reading(of: "Eml", places: places).correction == "sam@example.com")
    }

    @Test func aCapitalByHandIsProbablyAName() {
        #expect(fixed("layla") != "Layla")
        #expect(fixed("Priya", namelike: true) == nil)
    }

    @Test(arguments: [("next ", "werk", "week", "work"), ("around the ", "woeld", "world", "would")])
    func theWordBeforeDecides(before: String, typed: String, meant: String, alone: String) {
        // By itself it's too close to call, and the commoner word comes first (with the lists as they ship).
        #expect(fixed(typed) == nil)
        #expect(autocorrect.reading(of: typed, places: places).others.first == alone)
        #expect(autocorrect.reading(of: typed, places: places, following: wordsAfter.chances(after: before)).correction == meant, "after \(before)")
    }

    @Test func aRealWordStaysWhateverCameBefore() {
        #expect(autocorrect.reading(of: "world", places: places, following: wordsAfter.chances(after: "around the ")).correction == nil)
        #expect(autocorrect.reading(of: "would", places: places, following: wordsAfter.chances(after: "around the ")).correction == nil)
    }

    @Test func theWordBeforeAsTheKeyboardTypes() {
        var box = TextBox()
        box.help?.wordsAfter = wordsAfter
        box.type("Around the woeld ")
        #expect(box.text == "Around the world ")
        var without = TextBox()
        without.type("Around the woeld ")
        #expect(without.text == "Around the would ")
    }

    @Test func whereTheFingerLandedDecides() {
        // "hpuse", with the p touched right on its o side, or dead in its middle.
        func points(_ p: CGPoint) -> [CGPoint?] { [middle("h"), p, middle("u"), middle("s"), middle("e")] }
        let near = CGPoint(x: middle("p").x - 17, y: middle("p").y)
        #expect(autocorrect.reading(of: "hpuse", points: points(near), places: places).correction == "house")
    }
}

/// A made-up text box, typed into as the keyboard would.
private struct TextBox {
    var text = ""
    var typing = KeyTyping()
    var help: KeyTyping.Help? = KeyTyping.Help(autocorrect: Autocorrect(words: words, pairs: pairs), places: places, twins: twins)
    var time = now

    mutating func apply(_ edit: LiveEdit) {
        text.removeLast(min(edit.delete, text.count))
        text += edit.type
    }

    mutating func type(_ keys: String) {
        for key in keys {
            time += 1
            if key.isLetter {
                apply(typing.letter(String(key), at: layout.key(.letter(key.lowercased())).map { CGPoint(x: $0.face.midX, y: $0.face.midY) }))
            } else {
                apply(typing.mark(String(key), before: text, after: nil, at: time, help: help))
            }
        }
    }

    mutating func delete() { apply(typing.delete(before: text)) }
    var suggestions: [Suggestion] { typing.suggestions(before: text, after: nil, help: help) }
    mutating func swipe(_ found: String...) { apply(typing.swipe(found, before: text, after: nil, at: time, help: help)) }
    mutating func pick(_ place: Int) { apply(typing.pick(suggestions[place], before: text, after: nil, help: help)) }
}

@Suite("9.2 The Vesper keyboard: slips Apple's keyboard puts right")
struct AppleLikeSlipsTests {
    private let autocorrect = Autocorrect(words: words, pairs: pairs)

    private func fixed(_ word: String, namelike: Bool = false) -> String? {
        autocorrect.reading(of: word, places: places, namelike: namelike).correction
    }

    @Test(arguments: [("ot", "to"), ("fo", "of"), ("si", "is"), ("ti", "it"), ("ni", "in"), ("Ot", "To")])
    func twoLettersSwapped(typed: String, meant: String) {
        #expect(fixed(typed) == meant)
    }

    @Test(arguments: [("thisis", "this is"), ("ofthe", "of the"), ("Iwant", "I want"), ("thisnis", "this is"), ("Inthe", "In the")])
    func aMissedSpace(typed: String, meant: String) {
        #expect(fixed(typed) == meant)
    }

    @Test(arguments: ["nowhere", "together", "inside", "become", "another", "notebook"])
    func realWordsAreNotSplit(word: String) {
        #expect(fixed(word) == nil)
    }

    @Test(arguments: [("theit", "their"), ("orher", "other"), ("doon", "soon")])
    func aSlipInOneWordIsNotMadeTwo(typed: String, meant: String) {
        #expect(fixed(typed) == meant)
    }

    @Test(arguments: ["tobias", "audiobook", "workgroup", "orson", "haddad"])
    func namesAndWordsOfTheirOwnAreNotSplit(word: String) {
        #expect(fixed(word)?.contains(" ") != true)
    }

    @Test func notWithoutThePairs() {
        #expect(Autocorrect(words: words).reading(of: "thisis", places: places).correction != "this is")
    }

    @Test func aNameIsNotSplit() {
        #expect(fixed("Rosemary", namelike: true) == nil)
    }

    @Test func twinsAreWrittenAsTheyShouldBe() {
        #expect(twins.contraction(of: "ill") == "I'll")
        #expect(twins.contraction(of: "its") == "it's")
        #expect(twins.contraction(of: "Its") == "It's")
        #expect(twins.contraction(of: "dog") == nil)
    }

    @Test func theWordsAroundATwin() {
        #expect(Twins.context(before: "") == "^")
        #expect(Twins.context(before: "Hello. ") == "^")
        #expect(Twins.context(before: "Yes, ") == ",")
        #expect(Twins.context(before: "I think ") == "think")
        #expect(Twins.context(before: "I don\u{2019}t ") == "don't")
        #expect(Twins.context(after: "Going") == "going")
        #expect(Twins.context(after: ".") == ".")
    }
}

@Suite("9.2 The Vesper keyboard: contractions from the words around them")
struct ContractionTests {
    @Test(arguments: [
        ("ill be there ", "I'll be there "), ("I think its going ", "I think it's going "), ("lets go ", "let's go "),
        ("Yes ill do it ", "Yes I'll do it "), ("id love to ", "I'd love to "),
    ])
    func theNextWordShowsItsAContraction(typed: String, meant: String) {
        var box = TextBox()
        box.type(typed)
        #expect(box.text == meant)
    }

    @Test(arguments: ["I feel ill. ", "its name is ", "they were going ", "it went well ", "the dog wagged its tail "])
    func plainWordsStayPlain(typed: String) {
        var box = TextBox()
        box.type(typed)
        #expect(box.text.lowercased() == typed.lowercased())
    }

    @Test func whenTheTextBoxIsALetterBehind() {
        var box = TextBox()
        for key in "I think ill be " {
            if key == " " {
                let shown = box.text.last?.isLetter == true ? String(box.text.dropLast()) : box.text
                box.apply(box.typing.mark(" ", before: shown, after: nil, at: box.time + 1, help: box.help))
            } else {
                box.type(String(key))
            }
        }
        #expect(box.text == "I think I'll be ")
    }

    @Test func whenTheNextWordIsSwipedOrPicked() {
        var swiped = TextBox()
        swiped.type("I think its ")
        swiped.swipe("going")
        #expect(swiped.text == "I think it's going ")

        var picked = TextBox()
        picked.type("I think its goin")
        let going = picked.suggestions.firstIndex { $0.text == "going" }
        #expect(going != nil)
        if let going { picked.pick(going) }
        #expect(picked.text == "I think it's going ")
    }

    @Test func notBeforeTheNextWord() {
        var box = TextBox()
        box.type("ill ")
        #expect(box.text == "ill ")
        box.type("b")
        #expect(box.text == "ill b")
    }

    @Test func deletePutsBothBackThatOnce() {
        var box = TextBox()
        box.type("ill be ")
        #expect(box.text == "I'll be ")
        box.delete()
        #expect(box.text == "ill be")
        #expect(box.typing.takeKept() == "ill", "offered for the dictionary")
        box.type(" fine and ill be ")
        #expect(box.text == "ill be fine and I'll be ", "corrected again next time")
    }

    /// A delete straight after a correction was often only for the space, and "cant" then stayed
    /// uncorrected until the keyboard was closed (17 Dec 2026).
    @Test func cantIsPutRightAgainAfterADelete() {
        var box = TextBox()
        box.type("I cant ")
        #expect(box.text == "I can't ")
        box.delete()
        #expect(box.text == "I cant")
        box.type("? You cant ")
        #expect(box.text == "I cant? You can't ")
    }

    @Test func theBarOffersIt() {
        var box = TextBox()
        box.type("its")
        #expect(box.suggestions.prefix(2) == [Suggestion(text: "its", kind: .asTyped), Suggestion(text: "it's", kind: .word)])
    }

    @Test func onlyWordsTypedOnTheKeys() {
        var box = TextBox()
        box.text = "ill "
        box.type("be ")
        #expect(box.text == "ill be ")
    }
}

@Suite("9.2 The Vesper keyboard: a text box a moment behind")
struct SlowTextBoxTests {
    @Test func aCorrectionStillHappens() {
        var box = TextBox()
        box.type("I cant")
        // The app hasn't shown the t yet when space is pressed.
        box.apply(box.typing.mark(" ", before: String(box.text.dropLast()), after: nil, at: box.time + 1, help: box.help))
        #expect(box.text == "I can't ")
    }

    @Test func pickingASuggestionTakesTheWholeWord() {
        var box = TextBox()
        box.type("tomor")
        let shown = String(box.text.dropLast())
        let suggestion = box.typing.suggestions(before: shown, after: nil, help: box.help).first { $0.text == "tomorrow" }
        #expect(suggestion != nil)
        if let suggestion { box.apply(box.typing.pick(suggestion, before: shown, after: nil)) }
        #expect(box.text == "tomorrow ")
    }

    @Test func notWhenTheCursorIsSomewhereElse() {
        var box = TextBox()
        box.type("teh")
        box.apply(box.typing.mark(" ", before: "Dear Sam,\nI", after: nil, at: box.time + 1, help: box.help))
        #expect(box.text == "teh ")
    }

    @Test func aWordPutRightAfterDeleteStillTeachesTheKeys() {
        var box = TextBox()
        box.type("hellp")
        box.delete()
        box.type("o ")
        #expect(box.typing.takeSettled()?.word == "hello")
    }
}

@Suite("9.2 The Vesper keyboard: typing")
struct KeyTypingTests {
    @Test func aWordIsCorrectedWhenItsFinished() {
        var box = TextBox()
        box.type("I think teh")
        #expect(box.text == "I think teh", "not before")
        box.type(" ")
        #expect(box.text == "I think the ")
        box.type("dog adn.")
        #expect(box.text == "I think the dog and.")
        box.type(" Dont\n")
        #expect(box.text == "I think the dog and. Don't\n")
    }

    @Test func deletePutsBackWhatWasTyped() {
        var box = TextBox()
        box.type("teh ")
        box.delete()
        #expect(box.text == "teh")
        box.type(" teh ")
        #expect(box.text == "teh the ", "corrected again next time (17 Dec 2026)")
    }

    @Test func deleteLaterIsAnOrdinaryDelete() {
        var box = TextBox()
        box.type("teh a")
        box.delete()
        #expect(box.text == "the ")
        box.delete()
        #expect(box.text == "the")
    }

    @Test func aFixedWordIsCorrectedFromWhatsThere() {
        var box = TextBox()
        box.type("tehr")
        box.delete()
        box.type(" ")
        #expect(box.text == "the ")
    }

    @Test func dictatedWordsAreNeverChanged() {
        var box = TextBox()
        box.text = "Ask Teh"
        box.type(" ")
        #expect(box.text == "Ask Teh ")
        box.text = "Ask te"
        box.type("h ")
        #expect(box.text == "Ask teh ", "only part of it was typed here")
    }

    @Test func notInAddressesOrHashtags() {
        var box = TextBox()
        for start in ["@", "#", "www.", "me@", "a/"] {
            box.text = start
            box.typing.forget()
            box.type("teh ")
            #expect(box.text == start + "teh ")
        }
        box.text = ""
        box.help = nil
        box.type("teh ")
        #expect(box.text == "teh ", "a text box that wants no corrections")
    }

    @Test func notInTheMiddleOfAWord() {
        var typing = KeyTyping()
        for letter in ["t", "e", "h"] { _ = typing.letter(letter, at: nil) }
        let help = KeyTyping.Help(autocorrect: Autocorrect(words: words), places: places)
        #expect(typing.mark(" ", before: "teh", after: "rapy", at: now, help: help) == LiveEdit(delete: 0, type: " "))
    }

    @Test func twoQuickSpacesMakeAFullStop() {
        var box = TextBox()
        box.type("Hello ")
        box.time -= 0.8  // the next key comes 0.2 seconds after the space
        box.type(" ")
        #expect(box.text == "Hello. ")
        box.type(" ")
        #expect(box.text == "Hello.  ", "a third space is a space")
        box.text = "Hello"
        box.typing.forget()
        box.type("  ")
        #expect(box.text == "Hello  ", "a second apart: two spaces")
    }

    @Test func suggestionsFinishTheWord() {
        var box = TextBox()
        box.type("tomor")
        #expect(box.suggestions.prefix(2) == [Suggestion(text: "tomor", kind: .asTyped), Suggestion(text: "tomorrow", kind: .word)],
                "as on Apple's keyboard: what was typed on the left, the likeliest in the middle")
        box.pick(1)
        #expect(box.text == "tomorrow ")
        box.type(",")
        #expect(box.text == "tomorrow,", "the space comes back out before a comma")
        box.type(" ")
        #expect(box.text == "tomorrow, ")
    }

    @Test func aSpaceAfterASuggestionIsAlreadyThere() {
        var box = TextBox()
        box.type("Tomor")
        box.pick(1)
        box.type(" at")
        #expect(box.text == "Tomorrow at")
    }

    @Test func aCorrectionCanBeRefusedOrTaken() {
        var box = TextBox()
        box.type("teh")
        #expect(box.suggestions.map(\.kind).prefix(2) == [.asTyped, .correction])
        #expect(box.suggestions.map(\.text).prefix(2) == ["teh", "the"])
        box.pick(0)
        #expect(box.text == "teh ")
        box.type("teh ")
        #expect(box.text == "teh teh ", "kept as it is from now on")
        box.type("adn")
        box.pick(1)
        #expect(box.text == "teh teh and ")
    }

    @Test func noSuggestionsWithoutAWord() {
        var box = TextBox()
        #expect(box.suggestions.isEmpty)
        box.type("hello ")
        #expect(box.suggestions.isEmpty)
        box.type("NHS")
        #expect(box.suggestions.isEmpty)
        #expect(box.typing.suggestions(before: nil, after: nil, help: box.help!).isEmpty)
    }

    @Test func movingTheCursorForgetsTheWord() {
        var typing = KeyTyping()
        for letter in ["h", "e", "l", "l", "o"] { _ = typing.letter(letter, at: nil) }
        #expect(typing.soFar(before: "hello") == "hello")
        #expect(typing.soFar(before: "hell") == "hello", "the text box is a moment behind")
        typing.textChanged(before: "hell")
        #expect(typing.soFar(before: "hell") == "hello")
        typing.textChanged(before: "somewhere else")
        #expect(typing.soFar(before: "somewhere else") == "else")
    }

    @Test func sendingAMessageForgetsTheWord() {
        for empty in [nil, ""] as [String?] {
            var box = TextBox()
            box.type("lol")
            box.text = ""
            box.typing.textChanged(before: empty)
            box.type("teh ")
            #expect(box.text == "the ")
        }
    }

    @Test func aSuggestionsSpaceOnlyCountsStraightAfterIt() {
        var box = TextBox()
        box.type("tomor")
        box.pick(1)
        box.text = "somewhere else "
        box.type(" ")
        #expect(box.text == "somewhere else  ")
    }

    @Test func initialsAreLeftAlone() {
        var box = TextBox()
        box.type("that one, i.e. this")
        #expect(box.text == "that one, i.e. this")
    }

    @Test func theAppsChoicesReachTheKeyboard() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = LinkStore(folder: folder)
        #expect(store.keyboardSettings() == nil)
        let settings = KeyboardSettings(british: false, autocorrect: false, words: ["Vesper"])
        store.save(settings)
        #expect(store.keyboardSettings() == settings)
    }
}

@Suite("9.2 The Vesper keyboard: where fingers land")
struct TouchHabitTests {
    /// Where a word's letters are touched, each so far off its key's middle, in keys and rows.
    private func touches(_ word: String, across: Double = 0, down: Double = 0) -> [CGPoint?] {
        word.map { letter in
            CGPoint(x: middle(String(letter)).x + across * layout.keyWidth, y: middle(String(letter)).y + down * places.rowHeight)
        }
    }

    @Test func aNewHabitMovesNothing() {
        let point = CGPoint(x: 100, y: 80)
        #expect(TouchHabit().aim(point, on: layout, places: places) == point)
    }

    @Test func fingersThatLandLowAreAllowedFor() {
        var habit = TouchHabit()
        for _ in 0..<60 { habit.learn("hello", landed: touches("hello", down: 0.15), places: places) }
        let aimed = habit.aim(CGPoint(x: middle("j").x, y: middle("j").y + 0.15 * places.rowHeight), on: layout, places: places)
        #expect(abs(aimed.y - middle("j").y) < 1)
        #expect(abs(aimed.x - middle("j").x) < 1)
    }

    @Test func neverByMoreThanAQuarterOfAKey() {
        var habit = TouchHabit()
        for _ in 0..<100 { habit.learn("hello", landed: touches("hello", across: -0.45, down: 0.45), places: places) }
        let point = CGPoint(x: middle("j").x, y: middle("j").y)
        let aimed = habit.aim(point, on: layout, places: places)
        #expect(abs(aimed.x - point.x - 0.25 * layout.keyWidth) < 0.5)
        #expect(abs(point.y - aimed.y - 0.25 * places.rowHeight) < 0.5)
    }

    @Test func aFewTouchesCountForLittle() {
        var habit = TouchHabit()
        habit.learn("hello", landed: touches("hello", down: 0.2), places: places)
        let point = middle("j")
        #expect(abs(habit.aim(point, on: layout, places: places).y - point.y) < 1)
    }

    @Test func touchesFarOffAreLeftOut() {
        var habit = TouchHabit()
        for _ in 0..<100 { habit.learn("hello", landed: touches("hello", across: 0.8), places: places) }
        #expect(habit == TouchHabit())
        habit.learn("hello", landed: [nil, nil, nil, nil, nil], places: places)
        #expect(habit == TouchHabit(), "letters slid to aren't where the finger landed")
    }

    @Test func itKeepsOnlyNumbers() throws {
        var habit = TouchHabit()
        habit.learn("hello", landed: touches("hello", down: 0.1), places: places)
        let saved = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(habit)) as? [String: [Double]])
        #expect(Set(saved.keys) == ["across", "down", "touches"])
        #expect(saved.values.allSatisfy { $0.count == 9 })
    }

    @Test func otherKeysAreNeverMovedOnto() {
        var habit = TouchHabit()
        for _ in 0..<100 {
            habit.learn("zxcvbnm", landed: touches("zxcvbnm", down: 0.3), places: places)
            habit.learn("qwertyuiop", landed: touches("qwertyuiop", down: -0.3), places: places)
        }
        let space = layout.key(.space)!.touch, back = layout.key(.delete)!.touch
        let onSpace = CGPoint(x: space.midX, y: space.minY + 3)
        #expect(habit.aim(onSpace, on: layout, places: places) == onSpace, "space isn't a letter")
        let nearDelete = CGPoint(x: back.minX - 3, y: middle("m").y)
        #expect(layout.key(at: habit.aim(nearDelete, on: layout, places: places))?.kind == .letter("m"), "nor is delete")
    }

    @Test func aDamagedSaveStartsAfresh() throws {
        let short = #"{"across":[0.1],"down":[0.1],"touches":[5]}"#
        #expect(try JSONDecoder().decode(TouchHabit.self, from: Data(short.utf8)) == TouchHabit())
        #expect(try JSONDecoder().decode(TouchHabit.self, from: Data("{}".utf8)) == TouchHabit())
        var habit = TouchHabit()
        habit.learn("hello", landed: touches("hello", down: 0.1), places: places)
        #expect(try JSONDecoder().decode(TouchHabit.self, from: JSONEncoder().encode(habit)) == habit)
    }

    @Test func onlyOnTheLettersUpright() {
        #expect(TouchHabit.learns(on: layout))
        #expect(!TouchHabit.learns(on: KeyboardLayout(.numbers, width: 393, globe: false)))
        #expect(!TouchHabit.learns(on: KeyboardLayout(.letters, width: 852, globe: false)))
    }

    @Test func onlyWordsTypedRightTeachIt() {
        var box = TextBox()
        box.type("hello ")
        let settled = box.typing.takeSettled()
        #expect(settled?.word == "hello")
        #expect(settled?.landed == touches("hello"))
        #expect(box.typing.takeSettled() == nil, "once")
        box.type("teh ")
        #expect(box.typing.takeSettled() == nil, "corrected")
        box.type("Zqxv ")
        #expect(box.typing.takeSettled() == nil, "not a listed word")
        box.type("hel")
        box.swipe("world")
        #expect(box.typing.takeSettled() == nil, "a word cut short by a swipe")
    }
}

/// Pretend typing: fingers land near each key's middle with the spread people's fingers have,
/// and the same words go through the plain keys, smart keys, and smart keys with autocorrect.
@Suite("9.2 The Vesper keyboard: fewer mistakes")
struct KeyboardMistakesTests {
    /// The same "random" numbers every time.
    private struct Dice: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }

        mutating func bell() -> Double {
            (-2 * log(Double.random(in: 1e-12...1, using: &self))).squareRoot() * cos(2 * .pi * Double.random(in: 0...1, using: &self))
        }
    }

    private static let sample = """
        hey are you still coming over tonight we could order pizza and watch that film you were talking about let me know what time
        you think you will get here because i need to pick up my brother from the station first sorry for the late reply i was in a
        meeting all morning and then my phone died can you send me the address again please i think i left my jacket at your house on
        saturday it is the blue one with the broken zip thanks so much for dinner last night everything was really lovely and the kids
        had a great time we should do it again soon maybe at our place next time happy birthday hope you have a wonderful day and get
        lots of nice presents the train is running late again so i will probably be about twenty minutes behind start without me if you
        want to could you check whether the shop is open tomorrow i need some milk bread and something for lunch the doctor said it was
        nothing serious but she wants to see me again in a few weeks just to make sure work has been so busy lately i have hardly had a
        chance to sit down how is the new job going have you met anyone interesting yet
        """

    @Test func smartKeysAndAutocorrectHalveTheMistakes() {
        var dice = Dice(state: 7)
        let autocorrect = Autocorrect(words: words)
        let letterKeys = layout.keys.filter { if case .letter = $0.kind { true } else { false } }
        let sample = Self.sample.split(whereSeparator: \.isWhitespace).map(String.init)
        var letters = 0, plainLetters = 0, smartLetters = 0, plainWords = 0, finishedWords = 0, spoiled = 0

        for word in sample {
            var plain = "", smart = "", points: [CGPoint?] = []
            for letter in word.map(String.init) {
                let point = CGPoint(x: middle(letter).x + 11 * dice.bell(), y: middle(letter).y + 12.6 * dice.bell())
                let key = letterKeys.min { KeyboardLayout.distance(point, $0.touch) < KeyboardLayout.distance(point, $1.touch) }!
                guard case .letter(let under) = key.kind else { continue }
                plain += under
                smart += SmartKeys.letter(at: point, under: under, places: places, chances: words.nextLetter(after: smart))
                points.append(point)
            }
            letters += word.count
            plainLetters += zip(plain, word).count { $0 != $1 }
            smartLetters += zip(smart, word).count { $0 != $1 }
            plainWords += plain == word ? 0 : 1
            let finished = (autocorrect.reading(of: smart, points: points, places: places).correction ?? smart).lowercased().replacing("'", with: "")
            finishedWords += finished == word ? 0 : 1
            if smart == word, finished != word { spoiled += 1 }
        }
        #expect(plainLetters * 20 > letters, "the pretend fingers do make mistakes")
        #expect(smartLetters * 2 < plainLetters, "\(plainLetters) wrong letters became \(smartLetters)")
        #expect(finishedWords * 3 < plainWords, "\(plainWords) wrong words became \(finishedWords)")
        #expect(spoiled == 0)
    }

    /// Wrong words after autocorrect, typing the sample four times by fingers that land so far
    /// low and towards the middle, with or without learning where they land.
    private func wrongWords(low: Double, inward: Double, learning: Bool) -> Int {
        var dice = Dice(state: 11)
        let autocorrect = Autocorrect(words: words)
        let letterKeys = layout.keys.filter { if case .letter = $0.kind { true } else { false } }
        let sample = Self.sample.split(whereSeparator: \.isWhitespace).map(String.init)
        var habit = TouchHabit(), wrong = 0
        for round in 0..<4 {
            for word in sample {
                var typed = "", points: [CGPoint?] = [], landings: [CGPoint?] = []
                for letter in word.map(String.init) {
                    let side: CGFloat = middle(letter).x < layout.width / 3 ? 1 : middle(letter).x > 2 * layout.width / 3 ? -1 : 0
                    var point = CGPoint(x: middle(letter).x + side * inward * layout.keyWidth + 11 * dice.bell(),
                                        y: middle(letter).y + low * places.rowHeight + 12.6 * dice.bell())
                    let landed = point
                    if learning { point = habit.aim(point, on: layout, places: places) }
                    let key = letterKeys.min { KeyboardLayout.distance(point, $0.touch) < KeyboardLayout.distance(point, $1.touch) }!
                    guard case .letter(let under) = key.kind else { continue }
                    typed += SmartKeys.letter(at: point, under: under, places: places, chances: words.nextLetter(after: typed))
                    points.append(point)
                    landings.append(landed)
                }
                let finished = (autocorrect.reading(of: typed, points: points, places: places).correction ?? typed).lowercased().replacing("'", with: "")
                if learning, finished == typed, words.contains(typed) { habit.learn(typed, landed: landings, places: places) }
                if round > 0, finished != word { wrong += 1 }
            }
        }
        return wrong
    }

    @Test func learningWhereFingersLandCutsTheMistakes() {
        let before = wrongWords(low: 0.15, inward: 0.15, learning: false), after = wrongWords(low: 0.15, inward: 0.15, learning: true)
        #expect(after * 4 < before * 3, "\(before) wrong words became \(after)")
    }

    @Test func learningCostsLittleWhereFingersLandTrue() {
        let before = wrongWords(low: 0, inward: 0, learning: false), after = wrongWords(low: 0, inward: 0, learning: true)
        #expect(after * 10 <= before * 11 + 10, "\(before) wrong words became \(after)")
    }
}

/// A finger drawn in straight lines through a word's letters, a little off each one's middle.
private func path(_ word: String, off: CGSize = CGSize(width: 4, height: -5)) -> [SwipePoint] {
    var points: [SwipePoint] = []
    let keys = word.map { CGPoint(x: middle(String($0)).x + off.width, y: middle(String($0)).y + off.height) }
    for (from, to) in zip(keys, keys.dropFirst()) {
        for step in 0..<12 {
            let share = CGFloat(step) / 12
            points.append(SwipePoint(CGPoint(x: from.x + (to.x - from.x) * share, y: from.y + (to.y - from.y) * share), at: Double(points.count) / 100))
        }
    }
    return points + keys.suffix(1).map { SwipePoint($0, at: Double(points.count) / 100) }
}

@Suite("9.2 The Vesper keyboard: swiping, the finger")
struct SwipeTouchesTests {
    private let far = layout.keyWidth * KeyTouches.swipe

    private func begin(_ letter: String, from: CGFloat?) -> KeyTouches {
        var touches = KeyTouches()
        _ = touches.began(1, on: .letter(letter), at: middle(letter), time: 10, swipeFrom: from)
        return touches
    }

    @Test func aQuickMoveToOtherKeysIsASwipe() {
        var touches = begin("h", from: far)
        touches.moved(1, to: middle("j"), time: 10.1, on: layout)
        touches.moved(1, to: middle("l"), time: 10.3, on: layout)
        #expect(touches.raised == nil, "no letter above the finger")
        #expect(touches.pressed.isEmpty)
        let path = [SwipePoint(middle("h"), at: 10), SwipePoint(middle("j"), at: 10.1), SwipePoint(middle("l"), at: 10.3)]
        #expect(touches.trail == path)
        #expect(touches.ended(1) == [.swipe(path)])
        #expect(touches.trail.isEmpty)
    }

    @Test func aPauseFirstPicksALetterInstead() {
        var touches = begin("h", from: far)
        touches.moved(1, to: CGPoint(x: middle("h").x + 1, y: middle("h").y), time: 10.4, on: layout)
        touches.moved(1, to: middle("l"), time: 10.5, on: layout)
        #expect(touches.trail.isEmpty)
        #expect(touches.raised == .letter("l"))
        #expect(touches.ended(1) == [.act(.letter("l"), at: nil)])
    }

    @Test func aSloppyTapIsNotASwipe() {
        var touches = begin("h", from: far)
        touches.moved(1, to: CGPoint(x: middle("h").x + 10, y: middle("h").y), time: 10.05, on: layout)
        #expect(touches.ended(1) == [.act(.letter("h"), at: middle("h"))])
    }

    @Test func aFingerRollingOntoTheNextKeyAsItLiftsTypesWhereItLanded() {
        var touches = KeyTouches()
        let edge = CGPoint(x: middle("h").x + 0.4 * layout.keyWidth, y: middle("h").y)
        _ = touches.began(1, on: .letter("h"), at: edge, time: 10, swipeFrom: far)
        touches.moved(1, to: CGPoint(x: edge.x + 14, y: edge.y), time: 10.06, on: layout)
        #expect(touches.raised == .letter("h"))
        #expect(touches.ended(1) == [.act(.letter("h"), at: edge)])
    }

    @Test func aRollIsntASlideWhereSwipingIsOffEither() {
        var touches = KeyTouches()
        let edge = CGPoint(x: middle("h").x + 0.4 * layout.keyWidth, y: middle("h").y)
        _ = touches.began(1, on: .letter("h"), at: edge, time: 10)
        touches.moved(1, to: CGPoint(x: edge.x + 14, y: edge.y), time: 10.06, on: layout)
        #expect(touches.ended(1) == [.act(.letter("h"), at: edge)])
    }

    @Test func distancesCountFromWhereTheFingerLanded() {
        var touches = KeyTouches()
        let landed = middle("h"), aimed = CGPoint(x: landed.x - 10, y: landed.y - 10)
        _ = touches.began(1, on: .letter("h"), at: landed, aimed: aimed, time: 10, swipeFrom: far)
        touches.moved(1, to: CGPoint(x: landed.x + 2, y: landed.y), time: 10.4, on: layout)
        #expect(touches.ended(1) == [.act(.letter("h"), at: aimed, landed: landed)], "2 points isn't a slide, though it's 12 from where it aimed")
    }

    @Test func partwayThroughAWordItTakesMore() {
        var touches = begin("h", from: layout.keyWidth * KeyTouches.swipeMidWord)
        touches.moved(1, to: middle("j"), time: 10.1, on: layout)
        #expect(touches.ended(1) == [.act(.letter("j"), at: nil)])
    }

    @Test func notWhereSwipingIsOffNorFromOtherKeys() {
        var touches = begin("h", from: nil)
        touches.moved(1, to: middle("l"), time: 10.1, on: layout)
        #expect(touches.ended(1) == [.act(.letter("l"), at: nil)])
        _ = touches.began(2, on: .space, at: .zero, time: 11, swipeFrom: far)
        touches.moved(2, to: middle("l"), time: 11.1, on: layout)
        #expect(touches.trail.isEmpty)
    }

    @Test func theNextFingerFinishesItAsATap() {
        // Nobody swipes a word while the other thumb taps: it was a tap that rolled ("on the" came out "kg", 17 Dec 2026).
        var touches = begin("h", from: far)
        touches.moved(1, to: middle("l"), time: 10.1, on: layout)
        #expect(touches.finishOthers(at: 10.12) == [.act(.letter("h"), at: middle("h"))])
        #expect(touches.ended(1) == [], "only once")
    }

    @Test func iOSTakingTheTouchTypesNothing() {
        var touches = begin("h", from: far)
        touches.moved(1, to: middle("l"), time: 10.1, on: layout)
        #expect(touches.cancelled(1) == [])
        #expect(touches.trail.isEmpty)
    }
}

@Suite("9.2 The Vesper keyboard: holding space to move the cursor")
struct SpaceCursorTests {
    private let space: CGPoint = {
        let face = layout.key(.space)!.face
        return CGPoint(x: face.midX, y: face.midY)
    }()

    private func holding() -> KeyTouches {
        var touches = KeyTouches()
        _ = touches.began(1, on: .space, at: space, time: 10)
        #expect(touches.held(1, time: 10 + KeyTouches.hold) == [.startCursor])
        return touches
    }

    private func to(_ across: CGFloat, _ down: CGFloat = 0) -> CGPoint { CGPoint(x: space.x + across, y: space.y + down) }

    @Test func aQuickTapStillTypesASpace() {
        var touches = KeyTouches()
        _ = touches.began(1, on: .space, at: space, time: 10)
        #expect(touches.held(1, time: 10.2) == [], "too soon")
        #expect(touches.ended(1) == [.act(.space, at: space)])
    }

    @Test func heldTheCursorFollowsTheFingerAndNoSpaceIsTyped() {
        var touches = holding()
        #expect(touches.movesCursor)
        #expect(touches.pressed.isEmpty, "the keys go blank instead")
        #expect(touches.moved(1, to: to(20), on: layout) == [.moveCursor(across: 2, down: 0)])
        #expect(touches.moved(1, to: to(24), on: layout) == [], "not a whole letter yet")
        #expect(touches.moved(1, to: to(27), on: layout) == [.moveCursor(across: 1, down: 0)])
        #expect(touches.moved(1, to: to(-10), on: layout) == [.moveCursor(across: -4, down: 0)])
        #expect(touches.ended(1) == [.endCursor])
        #expect(!touches.movesCursor)
    }

    @Test func upAndDownMoveALineAndAWobbleDoesnt() {
        var touches = holding()
        #expect(touches.moved(1, to: to(0, 12), on: layout) == [], "a wobble")
        #expect(touches.moved(1, to: to(0, -KeyTouches.cursorLine - 1), on: layout) == [.moveCursor(across: 0, down: -1)])
        #expect(touches.moved(1, to: to(0, 2 * KeyTouches.cursorLine), on: layout) == [.moveCursor(across: 0, down: 3)])
    }

    @Test func itStillMovesOffTheSpaceBar() {
        var touches = holding()
        #expect(touches.moved(1, to: to(-150, -100), on: layout) == [.moveCursor(across: -16, down: -3)])
        #expect(touches.ended(1) == [.endCursor])
    }

    @Test func otherFingersDontStopIt() {
        var touches = holding()
        #expect(touches.finishOthers() == [])
        #expect(touches.moved(1, to: to(9), on: layout) == [.moveCursor(across: 1, down: 0)])
    }

    @Test func iOSTakingTheTouchEndsIt() {
        var touches = holding()
        #expect(touches.cancelled(1) == [.endCursor])
        #expect(!touches.movesCursor)
    }

    @Test func aFingerIOSLostWithoutSayingIsLetGo() {
        var touches = holding()
        #expect(touches.forgetLost([1, 2]) == [], "still there")
        #expect(touches.movesCursor)
        #expect(touches.forgetLost([2]) == [.endCursor])
        #expect(!touches.movesCursor)

        var deleting = KeyTouches()
        _ = deleting.began(1, on: .delete, at: .zero, time: 10)
        _ = deleting.began(2, on: .letter("h"), at: middle("h"), time: 10)
        #expect(deleting.forgetLost([2]) == [.stopDeleting])
        #expect(deleting.pressed == [.letter("h")])
    }

    @Test func onlySpaceHeldMovesTheCursor() {
        var touches = KeyTouches()
        _ = touches.began(1, on: .letter("h"), at: middle("h"), time: 10)
        _ = touches.began(2, on: .newLine, at: layout.key(.newLine)!.face.origin, time: 10)
        #expect(touches.held(1, time: 11) == [])
        #expect(touches.held(2, time: 11) == [])
    }

    @Test func notOnceItHasTypedItsSpaceOrWanderedOff() {
        var touches = KeyTouches()
        _ = touches.began(1, on: .space, at: space, time: 10)
        #expect(touches.finishOthers() == [.act(.space, at: space)], "another finger landing typed the space")
        _ = touches.began(2, on: .letter("h"), at: middle("h"), time: 10.1)
        #expect(touches.held(1, time: 10.5) == [])

        var wandered = KeyTouches()
        _ = wandered.began(1, on: .space, at: space, time: 10)
        wandered.moved(1, to: to(0, -150), time: 10.2, on: layout)
        #expect(wandered.held(1, time: 10.5) == [], "it changed its mind")
    }
}

@Suite("9.2 The Vesper keyboard: moving the cursor")
struct CursorMovesTests {
    private func offset(_ across: Int, _ down: Int, _ before: String?, _ after: String?, line: Int = 40) -> Int {
        CursorMoves.offset(across: across, down: down, before: before, after: after, lineLength: line)
    }

    @Test func lettersLeftAndRight() {
        #expect(offset(-2, 0, "hello", " there") == -2)
        #expect(offset(3, 0, "hello", " there") == 3)
    }

    @Test func anEmojiIsOneLetterButTwoToIOS() {
        #expect(offset(-1, 0, "hi \u{1F44D}", nil) == -2)
        #expect(offset(1, 0, nil, "\u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F467} x") == 8)
    }

    @Test func pastWhatTheKeyboardCanSeeItStillMoves() {
        #expect(offset(-5, 0, "ab", nil) == -5)
        #expect(offset(4, 0, nil, "a") == 4)
    }

    @Test func upALineGoesAsFarAlongTheLineAbove() {
        #expect(offset(0, -1, "first line\nsec", "ond") == -11)
        #expect(offset(0, -1, "hi\nhello th", nil) == -9, "the end of a shorter line")
        #expect(offset(0, -2, "one\ntwo\nthr", "ee") == -8)
    }

    @Test func downALineGoesAsFarAlongTheLineBelow() {
        #expect(offset(0, 1, "fir", "st line\nsecond") == 11)
        #expect(offset(0, 1, "a long first line", "\nhi") == 3, "the end of a shorter line")
    }

    /// iOS often gives a keyboard only part of the text, so a first or last line may not be one.
    @Test func pastWhatItCanSeeALineIsALinesWorthOfLetters() {
        #expect(offset(0, -1, "hello", " there") == -40)
        #expect(offset(0, 1, "he", "llo") == 40)
        #expect(offset(-3, -1, "ab", nil, line: 10) == -13)
    }

    @Test func itKeepsItsOwnCopyAsIOSCanBeBehind() {
        var text = CursorText(before: "a\u{1F44D}b", after: nil)
        #expect(text.move(across: -1, down: 0, lineLength: 40) == -1)
        #expect(text.move(across: -1, down: 0, lineLength: 40) == -2, "the emoji, though iOS hasn't caught up")
        #expect(!text.runsOut(across: -1, down: 0))
        #expect(text.move(across: -1, down: 0, lineLength: 40) == -1)
        #expect(text.runsOut(across: -1, down: 0), "time to read the text again")
        #expect(!text.runsOut(across: 1, down: 0))
        #expect(text.move(across: 3, down: 0, lineLength: 40) == 4)
    }

    @Test func withinALongParagraphALineIsALinesWorthOfLetters() {
        let paragraph = "abcdefghijklmnopqrstuvwxy"
        #expect(offset(0, -1, paragraph, nil, line: 10) == -10)
        #expect(offset(0, 1, "abcde", "fghijklmnopqrstuvwxy", line: 10) == 10)
        #expect(offset(0, 1, "abcdefghijklmnopqrstuv", "wxy", line: 10) == 10, "the last part: more may follow, unseen")
        #expect(offset(0, -1, "0123456789abcdefghijklmn\nxy", nil, line: 10) == -5, "to the last part of the paragraph above")
    }

    @Test func acrossAndDownTogether() {
        #expect(offset(1, -1, "first line\nsec", "ond") == -10)
    }

    @Test func aLineIsAboutAsLongAsTheKeyboardIsWide() {
        #expect(CursorMoves.lineLength(width: 393) == 41)
        #expect(CursorMoves.lineLength(width: 100) == 20)
    }
}

@Suite("9.2 The Vesper keyboard: swiping, the word")
struct SwipeWordTests {
    private let autocorrect = Autocorrect(words: words)

    private func read(_ word: String, with autocorrect: Autocorrect) -> [String] {
        Swipe(path(word), places: places).map { autocorrect.words(for: $0) } ?? []
    }

    @Test(arguments: ["hello", "the", "keyboard", "tomorrow", "thanks", "birthday", "something", "because", "morning", "restaurant", "we", "people"])
    func anOrdinaryWord(word: String) {
        #expect(read(word, with: autocorrect).first == word)
    }

    @Test func asItsWritten() {
        #expect(read("dont", with: autocorrect).first == "don't")
        #expect(read("monday", with: autocorrect).first == "Monday")
    }

    @Test func otherGuessesComeToo() {
        let found = read("put", with: autocorrect)
        #expect(found.count == 4)
        #expect(found.contains("put"))
        #expect(Set(found.map { $0.lowercased() }).count == 4, "no word twice")
    }

    @Test func yourOwnWordsAndNames() {
        var mine = autocorrect
        mine.setOwn(["Zorblax"])
        mine.names = ["siobhan": "Siobhan", "omw": "On my way!"]
        #expect(read("zorblax", with: mine).first == "Zorblax")
        #expect(read("siobhan", with: mine).first == "Siobhan")
        #expect(!read("omw", with: mine).contains("On my way!"))
    }

    @Test func spellingsFollowTheEnglish() {
        var american = autocorrect
        american.british = false
        #expect(read("colour", with: autocorrect).first == "colour")
        #expect(read("color", with: american).first == "color")
    }

    @Test func tooShortToMeanAnything() {
        #expect(Swipe([], places: places) == nil)
        #expect(Swipe([SwipePoint(middle("h"), at: 0)], places: places) == nil)
        #expect(Swipe([SwipePoint(middle("h"), at: 0), SwipePoint(CGPoint(x: middle("h").x + 5, y: middle("h").y), at: 1)], places: places) == nil)
    }

    @Test func aFingerThatNeverMovedInTime() {
        let still = path("hello").map { SwipePoint($0.place, at: 5) }
        #expect(Swipe(still, places: places).map { autocorrect.words(for: $0) }?.first == "hello")
    }

    /// Off by a third of a key either way, most words still come out right.
    @Test func mostCommonWordsComeOutRight() {
        let sample = "hello could you please send your address before lunch because the driver needs some directions thanks"
            .split(separator: " ").map(String.init)
        var right = 0, near = 0, all = 0
        for (dx, dy) in [(12.0, 8.0), (-10.0, -10.0)] {
            for word in sample {
                guard let swipe = Swipe(path(word, off: CGSize(width: dx, height: dy)), places: places) else { continue }
                let found = autocorrect.words(for: swipe)
                all += 1
                if found.first == word { right += 1 }
                if found.contains(word) { near += 1 }
            }
        }
        #expect(right * 100 > all * 80, "\(right) of \(all)")
        #expect(near * 100 > all * 92, "\(near) of \(all)")
    }
}

@Suite("9.2 The Vesper keyboard: swiping, the text")
struct SwipeTypingTests {
    @Test func eachWordComesWithItsSpace() {
        var box = TextBox()
        box.swipe("Hello", "Hell")
        box.swipe("there")
        #expect(box.text == "Hello there ")
        box.type(",")
        #expect(box.text == "Hello there,")
        box.swipe("friend")
        #expect(box.text == "Hello there, friend ")
    }

    @Test func aSpaceTypedStraightAfterIsTheSameOne() {
        var box = TextBox()
        box.swipe("Hello")
        box.type(" you ")
        #expect(box.text == "Hello you ")
    }

    @Test func aWordHalfTypedIsFinishedFirst() {
        var box = TextBox()
        box.type("teh")
        box.swipe("dog")
        #expect(box.text == "the dog ")
        box.type("a")
        box.swipe("cat")
        #expect(box.text == "the dog a cat ")
    }

    @Test func deleteTakesOutTheWholeWord() {
        var box = TextBox()
        box.text = "Dictated."
        box.swipe("hello")
        #expect(box.text == "Dictated. hello ")
        box.delete()
        #expect(box.text == "Dictated.")
        box.delete()
        #expect(box.text == "Dictated", "then one at a time")
    }

    @Test func deleteAfterSomethingElseIsOneCharacter() {
        var box = TextBox()
        box.swipe("hello")
        box.type("a")
        box.delete()
        #expect(box.text == "hello ")
        box.delete()
        #expect(box.text == "hello")
        box.swipe("you")
        box.text = "elsewhere"
        box.delete()
        #expect(box.text == "elsewher", "the cursor moved")
    }

    @Test func anotherGuessTakesItsPlace() {
        var box = TextBox()
        box.text = "I"
        box.swipe("pit", "put", "pot", "pout")
        #expect(box.suggestions.map(\.text) == ["put", "pot", "pout"])
        box.pick(1)
        #expect(box.text == "I pot ")
        #expect(box.suggestions.map(\.text) == ["pit", "put", "pout"], "and back again")
        box.delete()
        #expect(box.text == "I")
    }

    @Test func theyreOfferedWithAutocorrectOff() {
        var box = TextBox()
        box.help = nil
        box.swipe("pit", "put")
        #expect(box.suggestions.map(\.text) == ["put"])
        box.type("x")
        #expect(box.suggestions.isEmpty)
    }

    @Test func aSwipedWordIsNeverCorrected() {
        var box = TextBox()
        box.swipe("Zorblax")
        box.type(".")
        #expect(box.text == "Zorblax.")
    }

    @Test func capitals() {
        var keys = LetterKeys()
        #expect(keys.type(words: ["pit", "I'm"]) == ["pit", "I'm"])
        keys.tapShift(at: now)
        #expect(keys.type(words: ["pit", "put"]) == ["Pit", "Put"])
        #expect(keys.shift == .off)
        keys.tapShift(at: now)
        keys.tapShift(at: now + 0.1)
        #expect(keys.type(words: ["pit"]) == ["PIT"])
        #expect(keys.shift == .locked)
    }

    @Test func allCapitalsWhereTheBoxWantsThem() {
        var keys = LetterKeys()
        keys.textChanged(before: "", capitals: .all)
        #expect(keys.type(words: ["hello", "don't"], before: "", capitals: .all) == ["HELLO", "DON'T"])
    }

    @Test func noSpaceBeforeACommaOrASpace() {
        for (after, typed) in [(", thanks", "tomorrow"), (". Bye", "tomorrow"), (" at two", "tomorrow"), ("maybe", "tomorrow ")] {
            var typing = KeyTyping()
            #expect(typing.swipe(["tomorrow"], before: "See you ", after: after, at: now, help: nil) == LiveEdit(delete: 0, type: typed))
        }
    }

    @Test func aCapitalStraightAfterAFullStop() {
        var keys = LetterKeys()
        #expect(keys.type(words: ["thanks"], before: "See you.", capitals: .sentences) == ["Thanks"])
        #expect(keys.type(words: ["thanks"], before: "See you,", capitals: .sentences) == ["thanks"])
        #expect(keys.type(words: ["thanks"], before: "See you", capitals: .sentences) == ["thanks"])
        #expect(keys.type(words: ["thanks"], before: "See you.", capitals: .none) == ["thanks"])
    }

    @Test func nothingFoundTypesNothing() {
        var box = TextBox()
        box.type("hel")
        box.swipe()
        #expect(box.text == "hel")
    }
}

@Suite("9.2 The Vesper keyboard: the bar's three places")
struct BarChoiceTests {
    private func word(_ text: String) -> Suggestion { Suggestion(text: text, kind: .word) }

    @Test func alwaysThree() {
        let words = ["one", "two", "three", "four"].map(word)
        for count in 0...4 {
            for canUndo in [false, true] { #expect(BarChoice.places(Array(words.prefix(count)), canUndo: canUndo).count == 3) }
        }
    }

    @Test func wordsKeepTheirOrder() {
        #expect(BarChoice.places([word("one"), word("two"), word("three")], canUndo: false) == [.word(word("one")), .word(word("two")), .word(word("three"))])
        #expect(BarChoice.places([word("one"), word("two")], canUndo: false) == [.word(word("one")), .word(word("two")), nil])
    }

    @Test func oneWordGoesInTheMiddle() {
        #expect(BarChoice.places([word("one")], canUndo: false) == [nil, .word(word("one")), nil])
    }

    @Test func undoComesFirst() {
        #expect(BarChoice.places([], canUndo: true) == [.undo, nil, nil])
        #expect(BarChoice.places([word("one")], canUndo: true) == [.undo, .word(word("one")), nil])
        #expect(BarChoice.places([word("one"), word("two"), word("three")], canUndo: true) == [.undo, .word(word("one")), .word(word("two"))])
    }
}
