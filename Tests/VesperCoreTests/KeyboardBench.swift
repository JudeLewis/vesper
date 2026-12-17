import CoreGraphics
import Foundation
import Testing
@testable import VesperCore

/// A bigger version of the pretend typing in "9.2 The Vesper keyboard: fewer mistakes", for tuning:
/// thousands of real sentences, typed by careful and fast pretend fingers, some of which land a
/// little low, and real swipes. Only runs when given the files scripts/keyboard-bench.sh makes:
/// VESPER_BENCH (sentences) and VESPER_SWIPES (swipes).
@Suite("9.2 The Vesper keyboard: bench")
struct KeyboardBench {
    static let file = ProcessInfo.processInfo.environment["VESPER_BENCH"]

    private static let words: TypingWords = {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return TypingWords((try? Data(contentsOf: root.appending(path: "iPhone/Keyboard/words.txt"))) ?? Data())
    }()
    /// Which of the commonest words follow which, as the keyboard has them.
    private static let pairs: WordPairs = {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return WordPairs((try? Data(contentsOf: root.appending(path: "iPhone/Keyboard/pairs.txt"))) ?? Data())
    }()
    /// Which words follow which, as the keyboard has them, for smart keys and autocorrect to weigh
    /// the words before. Made from Tatoeba's sentences with the ones typed here left out
    /// (scripts/make-words-after.py), so it hasn't seen them; a later Tatoeba export picks other
    /// sentences here, so make the list again from it to keep the measure fair.
    private static let wordsAfter: WordsAfter = {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return WordsAfter((try? Data(contentsOf: root.appending(path: "iPhone/Keyboard/words-after.txt"))) ?? Data())
    }()
    private static let layout = KeyboardLayout(.letters, width: 393, globe: false)
    private static let places = LetterPlaces(layout)
    private static let letterKeys = layout.keys.filter { if case .letter = $0.kind { true } else { false } }

    struct Dice: RandomNumberGenerator {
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

    /// How a pretend typist's fingers land: spread in keys, and how far below the middle, in rows.
    struct Typist: Sendable {
        var name: String
        var spread: Double
        var low: Double
        /// Thumbs land towards the middle of the keys: in keys, on the left and right thirds.
        var inward = 0.0
    }

    /// One way of turning touches into letters.
    struct Way: Sendable {
        var name: String
        var smart: SmartKeys.Tuning?
        /// How far up to move each touch first, in rows.
        var lift = 0.0
        /// Learns where the fingers land as it goes (TouchHabit).
        var learns = false
    }

    struct Tally {
        var letters = 0, wrongLetters = 0
        var listed = 0, wrongListed = 0
        var unlisted = 0, wrongUnlisted = 0
        /// Typed right on the keys, then spoiled by autocorrect.
        var spoiled = 0

        var line: String {
            func share(_ part: Int, _ all: Int) -> String { String(format: "%5.2f%%", 100 * Double(part) / Double(max(all, 1))) }
            return "letters \(share(wrongLetters, letters))  words \(share(wrongListed, listed))  unlisted \(share(wrongUnlisted, unlisted)) (\(unlisted))  spoiled \(spoiled)"
        }
    }

    static func sentences(_ limit: Int) -> [[String]] {
        guard let file, let text = try? String(contentsOfFile: file, encoding: .utf8) else { return [] }
        return text.split(separator: "\n").prefix(limit).map { $0.split(separator: " ").map(String.init) }
    }

    static func type(_ sentences: [[String]], by typist: Typist, way: Way, seed: UInt64, show: Bool = false) -> Tally {
        var dice = Dice(state: seed)
        let autocorrect = Autocorrect(words: words, pairs: pairs)
        let key = Double(places.keyWidth), row = Double(places.rowHeight)
        var tally = Tally()
        var habit = TouchHabit()
        let width = 10 * key
        for sentence in sentences {
            var text = ""
            for word in sentence {
                let following = wordsAfter.chances(after: text)
                var typed = "", points: [CGPoint?] = [], landed: [CGPoint?] = []
                for letter in word.utf8 {
                    let middle = places.middles[Int(letter) - 97]
                    let third = Double(middle.x) < width / 3 ? 1.0 : Double(middle.x) > 2 * width / 3 ? -1.0 : 0
                    var point = CGPoint(x: Double(middle.x) + typist.inward * third * key + typist.spread * key * dice.bell(),
                                        y: Double(middle.y) + typist.low * row + 1.15 * typist.spread * key * dice.bell())
                    landed.append(point)
                    point.y -= way.lift * row
                    if way.learns { point = habit.aim(point, on: layout, places: places) }
                    let under = letterKeys.min { KeyboardLayout.distance(point, $0.touch) < KeyboardLayout.distance(point, $1.touch) }!
                    guard case .letter(let plain) = under.kind else { continue }
                    if let smart = way.smart {
                        typed += SmartKeys.letter(at: point, under: plain, places: places, chances: words.nextLetter(after: typed, following: following), tuning: smart)
                    } else {
                        typed += plain
                    }
                    points.append(point)
                }
                tally.letters += word.count
                tally.wrongLetters += zip(typed, word).count { $0 != $1 }
                let came = autocorrect.reading(of: typed, points: points, places: places, following: following).correction ?? typed
                text += came + " "
                let finished = came.lowercased().replacing("'", with: "")
                if way.learns, finished == typed, words.contains(typed) { habit.learn(typed, landed: landed, places: places) }
                let wrong = finished != word ? 1 : 0
                if words.contains(word) {
                    tally.listed += 1
                    tally.wrongListed += wrong
                } else {
                    tally.unlisted += 1
                    tally.wrongUnlisted += wrong
                }
                if typed == word, finished != word {
                    tally.spoiled += 1
                    if show { print("      spoiled: \(word) -> \(finished)") }
                } else if show, wrong == 1, !words.contains(word) {
                    print("      unlisted: \(word) typed \(typed) -> \(finished)")
                }
            }
        }
        return tally
    }

    static let typists = [
        Typist(name: "careful", spread: 0.18, low: 0),
        Typist(name: "careful, low", spread: 0.18, low: 0.12),
        Typist(name: "normal", spread: 0.24, low: 0),
        Typist(name: "normal, low", spread: 0.24, low: 0.12),
        Typist(name: "fast", spread: 0.30, low: 0),
        Typist(name: "fast, low", spread: 0.30, low: 0.12),
        Typist(name: "normal, thumbs", spread: 0.24, low: 0.08, inward: 0.12),
        Typist(name: "fast, thumbs", spread: 0.30, low: 0.15, inward: 0.15),
    ]

    static let swipes = ProcessInfo.processInfo.environment["VESPER_SWIPES"]

    /// Real swipes from FUTO's public set (swipe.futo.org, MIT licence), in its own keyboard's
    /// proportions: each line is the word before (if any), the word, and t,x,y points.
    static func realSwipes() -> [(before: String, word: String, points: [SwipePoint])] {
        guard let swipes, let text = try? String(contentsOfFile: swipes, encoding: .utf8) else { return [] }
        let q = places.middles[16], row = Double(places.rowHeight), key = Double(places.keyWidth)
        return text.split(separator: "\n").compactMap { line in
            let parts = line.split(separator: "\t", omittingEmptySubsequences: false)
            guard parts.count == 3 else { return nil }
            let points = parts[2].split(separator: ";").compactMap { point -> SwipePoint? in
                let n = point.split(separator: ",").compactMap { Double($0) }
                guard n.count == 3 else { return nil }
                return SwipePoint(CGPoint(x: Double(q.x) + (n[1] - 0.05) / 0.1 * key, y: Double(q.y) + (n[2] - 1.0 / 6) * 3 * row), at: n[0])
            }
            return (String(parts[0]), String(parts[1]), points)
        }
    }

    @Test(.enabled(if: swipes != nil)) func swiping() {
        let autocorrect = Autocorrect(words: Self.words)
        var first = 0, four = 0, all = 0, listed = 0, firstListed = 0
        var misses: [String: Int] = [:]
        for swipe in Self.realSwipes() {
            guard let found = Swipe(swipe.points, places: Self.places).map({ autocorrect.words(for: $0) }) else { continue }
            let found4 = found.map { $0.lowercased() }
            all += 1
            if found4.first == swipe.word { first += 1 } else if let top = found4.first { misses["\(swipe.word) -> \(top)", default: 0] += 1 }
            if found4.contains(swipe.word) { four += 1 }
            if Self.words.contains(swipe.word) {
                listed += 1
                if found4.first == swipe.word { firstListed += 1 }
            }
        }
        func share(_ part: Int, _ whole: Int) -> String { String(format: "%.1f%%", 100 * Double(part) / Double(max(whole, 1))) }
        print("swipes \(all): first \(share(first, all)), in four \(share(four, all)); listed words \(listed): first \(share(firstListed, listed))")
        if ProcessInfo.processInfo.environment["VESPER_BENCH_SHOW"] == "swipes" {
            for (miss, count) in misses.sorted(by: { $0.value > $1.value }).prefix(60) { print("   \(count) \(miss)") }
        }
    }

    /// Fast two-thumb typing through the keys' own touch handling (KeyTouches): each tap rolls a
    /// little as the thumb lifts, and the next can land before the last has lifted. Up to `roll`
    /// keys of roll, most much less. Counts words typed wrong on the keys, before autocorrect, and
    /// letters wrong, missing or extra (17 Dec 2026, letters dropped when typing fast).
    static func roll(_ sentences: [[String]], roll: Double, seed: UInt64) -> (words: Int, wrong: Int, lost: Int, letters: Int) {
        var dice = Dice(state: seed)
        let autocorrect = Autocorrect(words: words)
        let key = Double(places.keyWidth), width = 10 * key
        let space = layout.key(.space)!.touch
        var words = 0, wrong = 0, lost = 0, letters = 0
        for sentence in sentences {
            // Every tap: where it lands, the key, when it lands and lifts, and where it rolls to.
            struct Tap { var kind: KeyKind; var at: CGPoint; var down: Double; var up: Double; var to: CGPoint }
            var taps: [Tap] = [], clock = 0.0
            for (place, word) in sentence.enumerated() {
                for character in (place == 0 ? "" : " ") + word {
                    let middle = character == " " ? CGPoint(x: space.midX + key * dice.bell(), y: space.midY) : places.middles[Int(character.asciiValue!) - 97]
                    let third = Double(middle.x) < width / 3 ? 1.0 : Double(middle.x) > 2 * width / 3 ? -1.0 : 0
                    // Careful aim, so what goes wrong is the roll.
                    let at = CGPoint(x: Double(middle.x) + 0.05 * third * key + 0.12 * key * dice.bell(), y: Double(middle.y) + 0.12 * key * dice.bell())
                    let kind = character == " " ? KeyKind.space
                        : letterKeys.min { KeyboardLayout.distance(at, $0.touch) < KeyboardLayout.distance(at, $1.touch) }!.kind
                    let length = roll * key * min(abs(dice.bell()) / 2, 1), angle = Double.random(in: 0..<(2 * .pi), using: &dice)
                    let down = clock, up = clock + Double.random(in: 0.06...0.14, using: &dice)
                    taps.append(Tap(kind: kind, at: at, down: down, up: up, to: CGPoint(x: Double(at.x) + length * cos(angle), y: Double(at.y) + length * sin(angle))))
                    clock += Double.random(in: 0.07...0.19, using: &dice)
                }
            }
            // Played in time order, as iOS would send them.
            enum Event { case down(Int), move(Int, CGPoint, Double), up(Int) }
            var events: [(Double, Int, Event)] = []
            for (n, tap) in taps.enumerated() {
                events.append((tap.down, 0, .down(n)))
                for step in 1...2 {
                    let share = Double(step) / 2, time = tap.down + share * (tap.up - tap.down)
                    events.append((time, 1, .move(n, CGPoint(x: tap.at.x + share * (tap.to.x - tap.at.x), y: tap.at.y + share * (tap.to.y - tap.at.y)), time)))
                }
                events.append((tap.up, 2, .up(n)))
            }
            events.sort { ($0.0, $0.1) < ($1.0, $1.1) }
            var touches = KeyTouches(), text = ""
            func perform(_ effects: [KeyTouches.Effect]) {
                for effect in effects {
                    switch effect {
                    case .act(.letter(let letter), _, _): text += letter
                    case .act(.space, _, _): text += " "
                    case .swipe(let path):
                        let found = Swipe(path, places: places).map { autocorrect.words(for: $0) } ?? []
                        if let word = found.first {
                            text += (text.isEmpty || text.hasSuffix(" ") ? "" : " ") + word.lowercased() + " "
                        } else if let first = path.first, case .letter(let letter)? = layout.key(at: first.place)?.kind {
                            // As the keyboard does: the letter it landed on.
                            text += letter
                        }
                    default: break
                    }
                }
            }
            for (_, _, event) in events {
                switch event {
                case .down(let n):
                    perform(touches.finishOthers(at: taps[n].down))
                    let midWord = !(text.isEmpty || text.hasSuffix(" "))
                    perform(touches.began(n, on: taps[n].kind, at: taps[n].at, time: taps[n].down,
                                          swipeFrom: taps[n].kind == .space ? nil : layout.keyWidth * (midWord ? KeyTouches.swipeMidWord : KeyTouches.swipe)))
                case .move(let n, let point, let time): perform(touches.moved(n, to: point, time: time, on: layout))
                case .up(let n): perform(touches.ended(n, at: taps[n].up))
                }
            }
            let typed = text.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
            words += sentence.count
            wrong += typed.count == sentence.count ? zip(typed, sentence).count { $0 != $1 } : sentence.count
            // Letters wrong, missing or extra: the edits from what was meant to what came out.
            let meant = Array(sentence.joined(separator: " ")), came = Array(text.trimmingCharacters(in: .whitespaces))
            var last = Array(0...came.count)
            for (i, a) in meant.enumerated() {
                var row = [i + 1]
                for (j, b) in came.enumerated() { row.append(min(last[j + 1] + 1, row[j] + 1, last[j] + (a == b ? 0 : 1))) }
                last = row
            }
            letters += meant.count
            lost += last[came.count]
        }
        return (words, wrong, lost, letters)
    }

    @Test(.enabled(if: file != nil)) func rollingThumbs() {
        let sentences = Self.sentences(Int(ProcessInfo.processInfo.environment["VESPER_BENCH_COUNT"] ?? "") ?? 1500)
        func share(_ part: Int, _ whole: Int) -> String { String(format: "%5.2f%%", 100 * Double(part) / Double(max(whole, 1))) }
        for roll in [0.0, 0.6, 1.0, 1.4] {
            let result = Self.roll(sentences, roll: roll, seed: 7)
            print("rolling thumbs, up to \(roll) keys: words wrong on the keys \(share(result.wrong, result.words)), letters wrong or lost \(share(result.lost, result.letters))")
        }
    }

    @Test(.enabled(if: file != nil)) func taps() {
        let sentences = Self.sentences(Int(ProcessInfo.processInfo.environment["VESPER_BENCH_COUNT"] ?? "") ?? 1500)
        var ways = [
            Way(name: "plain", smart: nil),
            Way(name: "smart now", smart: SmartKeys.Tuning()),
            Way(name: "smart, learns", smart: SmartKeys.Tuning(), learns: true),
        ]
        if let extra = ProcessInfo.processInfo.environment["VESPER_BENCH_WAYS"] {
            // name:sure,weight,spread,lift;...
            for part in extra.split(separator: ";") {
                let bits = part.split(separator: ":")
                let numbers = bits.count == 2 ? bits[1].split(separator: ",").compactMap { Double($0) } : []
                guard numbers.count == 4 else {
                    print("   left out \(part): it needs a name, a colon and four numbers")
                    continue
                }
                ways.append(Way(name: String(bits[0]), smart: SmartKeys.Tuning(sure: numbers[0], weight: numbers[1], spread: numbers[2]), lift: numbers[3]))
            }
        }
        for typist in Self.typists {
            print("== \(typist.name)")
            for way in ways {
                let tally = Self.type(sentences, by: typist, way: way, seed: 42,
                                      show: ProcessInfo.processInfo.environment["VESPER_BENCH_SHOW"] == typist.name + "/" + way.name)
                print("   \(way.name.padding(toLength: 14, withPad: " ", startingAt: 0)) \(tally.line)")
            }
        }
    }
}
