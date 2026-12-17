import CoreGraphics
import Foundation

/// Autocorrect on the iPhone keyboard (SPEC.md 9.2): the word most likely meant by what was
/// typed. Cautious on purpose: a real word is never changed, and a word that isn't on the
/// list (a name, say) only when another is clearly likelier.
public struct Autocorrect: Sendable {
    public let words: TypingWords
    /// UK or US spelling (SPEC.md 4.1), for which to offer. Both count as real words.
    public var british: Bool
    /// The user's word list (SPEC.md 4.2), by its letters in lower case.
    public var own: [String: String]
    /// What iOS gives keyboards: contacts' names, and the iPhone's text replacements.
    public var names: [String: String]
    /// Which of the commonest words follow which, to put back a missed space; none, none put back.
    public var pairs: WordPairs?

    /// How much likelier than what was typed a word must be (both are logarithms).
    static let margin = 3.0
    /// More for a word given a capital by hand, which is probably a name.
    static let nameMargin = 8.0
    /// How much likelier than the next best word, or it's only offered.
    static let lead = 0.5
    /// How much likelier two words must be than one word, with the space missed out.
    static let splitMargin = 1.0
    /// How much the words before count (WordsAfter): a word's score goes up by this share of how
    /// much likelier it is after them than anywhere, so "around the woeld" is world, not would, and
    /// "the quick nrown" brown (17 Dec 2026). Measured with KeyboardBench: all of it put right little
    /// more and changed more slang ("jus" to "just").
    static let wordsBefore = 0.5

    /// Common misspellings whose meaning is plain, but not from the letters alone.
    static let misspellings = ["alot": "a lot", "wich": "which", "helo": "hello", "happend": "happened", "throught": "through",
                               "thnks": "thanks", "noone": "no one", "eachother": "each other", "aswell": "as well", "infact": "in fact",
                               // Two letters swapped, too short to work out from the letters (SPEC.md 9.2).
                               "ot": "to", "fo": "of", "si": "is", "ti": "it", "ni": "in"]

    public init(words: TypingWords, british: Bool = true, own: [String: String] = [:], names: [String: String] = [:], pairs: WordPairs? = nil) {
        self.words = words
        self.british = british
        self.own = own
        self.names = names
        self.pairs = pairs
    }

    /// The user's word list, as it's written ("Vesper", "Wispr Flow"). A word on its own is always
    /// written that way; the words of a phrase only where they aren't ordinary words.
    public mutating func setOwn(_ written: [String]) {
        own = [:]
        phrases = [:]
        for entry in written {
            let parts = entry.split(separator: " ").map(String.init)
            for part in parts where TypingWords.letters(part) != nil {
                if parts.count == 1 { own[part.lowercased()] = part } else { phrases[part.lowercased()] = part }
            }
        }
    }

    private var phrases: [String: String] = [:]

    public struct Reading: Equatable, Sendable {
        /// What to change the word to when it's finished; nil to leave it.
        public var correction: String?
        /// Other words it might have been.
        public var others: [String] = []
    }

    /// What was meant by a word. `points` is where each letter was touched, where known; `following`
    /// how likely words are after the ones before (WordsAfter); `isReal` asks the iPhone's own
    /// spelling checker, only before changing a word.
    public func reading(of word: String, points: [CGPoint?] = [], places: LetterPlaces, namelike: Bool = false,
                        following: WordsAfter.Chances? = nil, isReal: (String) -> Bool = { _ in false }) -> Reading {
        // Capitals in odd places (NHS, iPhone), digits and apostrophes are meant.
        guard let typed = TypingWords.letters(word), !typed.isEmpty, word.dropFirst().allSatisfy(\.isLowercase) else { return Reading() }
        let key = word.lowercased()
        let capital = word.first?.isUppercase == true

        func change(to written: String) -> Reading {
            let written = capital ? Self.capitalised(written) : written
            return Reading(correction: written == word ? nil : written)
        }
        if let own = own[key] { return change(to: own) }
        if let name = names[key] ?? phrases[key], name.lowercased() != key || !words.contains(key) { return change(to: name) }
        if let right = Self.misspellings[key] { return change(to: right) }
        if words.contains(key) { return words.written(key).map(change) ?? Reading() }
        // "Sams", "wifis": a listed word with an s.
        if key.hasSuffix("s"), words.contains(String(key.dropLast())) { return Reading() }
        guard typed.count > 2 else { return Reading() }

        let limit = switch typed.count {
        case 3: 3.4
        case 4: 4.6
        case 5, 6: 5.6
        case 7...9: 6.4
        default: 7.5
        }
        var matches = words.matches(for: typed, slips: slips(typed, points, places), limit: limit, british: british, keep: following == nil ? 3 : 8)
        // A word that often comes after the ones before is likelier, so further down is looked at too.
        if let following {
            // Ties keep the order the letters gave them.
            matches = Array(matches.enumerated()
                .map { (TypingWords.Match(word: $1.word, score: $1.score + Self.wordsBefore * words.lift(of: $1.word, following: following), cost: $1.cost), $0) }
                .sorted { ($0.0.score, -$0.1) > ($1.0.score, -$1.1) }.prefix(3).map(\.0))
        }
        // Two words with the space missed: never for a name, and only when it's clearly likelier.
        if !namelike, let pairs, let split = words.split(typed, pairs: pairs, british: british),
           split.score - Self.splitMargin >= matches.first?.score ?? -.infinity {
            matches.insert(split, at: 0)
        }
        guard let best = matches.first else { return Reading() }
        let others = matches.map { capital ? Self.capitalised($0.word) : $0.word }
        let asTyped = log(0.03) + words.chanceAsNewWord(typed)
        guard best.score - asTyped >= (namelike ? Self.nameMargin : Self.margin),
              matches.count == 1 || best.score - matches[1].score >= Self.lead,
              !isStart(of: key, commonerThan: best.word),
              !isReal(word) else { return Reading(others: others) }
        return Reading(correction: others[0], others: Array(others.dropFirst()))
    }

    /// Whether what's typed is the start of a commoner word ("tomor" isn't "tumour").
    private func isStart(of key: String, commonerThan match: String) -> Bool {
        guard let ending = words.endings(of: key, limit: 1, british: british).first, ending != match else { return false }
        return words.often(ending) > words.often(match)
    }

    /// Words that start with what's been typed: the user's own first, then the commonest.
    func endings(of soFar: String) -> [String] {
        let key = soFar.lowercased()
        let mine = key.count < 2 ? [] : own.filter { $0.key.hasPrefix(key) && $0.key != key }.map(\.value).sorted()
        return mine + words.endings(of: key, limit: 3, british: british)
    }

    /// How easily each letter could have been a slip for another, from where it was touched.
    private func slips(_ typed: [UInt8], _ points: [CGPoint?], _ places: LetterPlaces) -> TypingWords.Slips {
        let vowels: Set<Int> = [0, 4, 8, 14, 20]
        var slips = TypingWords.Slips(instead: [], extra: [])
        for (place, byte) in typed.enumerated() {
            let letter = Int(byte) - 97
            let point = place < points.count ? points[place] : nil
            slips.instead.append((0..<26).map { meant in
                if meant == letter { return 0 }
                // Spelling mistakes happen anywhere, mostly between vowels.
                let most = vowels.contains(meant) && vowels.contains(letter) ? 3.4 : 4.4
                guard let point else { return min(most, places.areNeighbours(letter, meant) ? 2.6 : most) }
                return min(most, max(0.8, 1.2 + places.miss(point, meant) - places.miss(point, letter)))
            })
            let before = place > 0 ? Int(typed[place - 1]) - 97 : nil, after = place + 1 < typed.count ? Int(typed[place + 1]) - 97 : nil
            // A letter typed twice, or the next key caught as well.
            let twice = before == letter
            let caught = [before, after].compactMap { $0 }.contains { places.areNeighbours($0, letter) }
            slips.extra.append(twice ? 2.0 : caught ? 2.8 : 3.5)
        }
        return slips
    }

    /// With a capital to start, unless it's meant to be without one (iPhone, an email address).
    public static func capitalised(_ word: String) -> String {
        let first = word.prefix { !$0.isWhitespace }
        if first.dropFirst().contains(where: \.isUppercase) || first.contains("@") || first.contains("/") || first.dropLast().contains(".") { return word }
        return word.prefix(1).uppercased() + word.dropFirst()
    }
}
