import Foundation

/// Which words follow which, with counts (iPhone/Keyboard/words-after.txt, made by
/// scripts/make-words-after.py), so smart keys and autocorrect know which words are likely after
/// the word or two before (SPEC.md 9.2). The same for everyone: nothing is learnt from what's typed.
public struct WordsAfter: Sendable {
    /// Sorted lines: the word or two before, a tab, how many words came after them in all and how
    /// many different ones, then the commonest words after them, each with its count. Read where it
    /// lies, so it takes next to no memory or time to open.
    private let file: Data

    public init(_ file: Data) {
        self.file = file
    }

    /// How likely each listed word is to come next, and the share left for any word at all, by how
    /// often it's used.
    public struct Chances: Sendable {
        /// By the word's letters.
        var words: [[UInt8]: Double] = [:]
        var rest = 1.0
    }

    /// The chances after `before`, the text up to the word being typed.
    public func chances(after before: String) -> Chances {
        let (two, one) = Self.contexts(before)
        var chances = Chances()
        // Mixed as Witten-Bell does: the more often the words before were seen, and the fewer
        // different words came after them, the more what came after them counts. Two words first.
        for context in [two, one].compactMap({ $0 }) {
            guard let line = line(for: context) else { continue }
            let share = line.total / (line.total + line.different)
            for (word, count) in line.words {
                chances.words[word, default: 0] += chances.rest * share * count / line.total
            }
            chances.rest *= 1 - share
        }
        return chances
    }

    /// What to look up: the two words before (or "^ word" at the start of a sentence), and the word
    /// before (or "^" at the start of a sentence, "," after a comma, "#" after a number), as the
    /// list has them, in lower case letters only.
    static func contexts(_ before: String) -> (two: String?, one: String?) {
        let text = Array(before.suffix(120))
        guard let last = text.lastIndex(where: { !$0.isWhitespace }) else { return (nil, "^") }
        guard last < text.count - 1 else { return (nil, nil) }
        if text[(last + 1)...].contains(where: \.isNewline) || ".?!\u{2026}".contains(text[last]) { return (nil, "^") }
        if text[last] == "," { return (nil, ",") }
        if text[last].isNumber { return (nil, "#") }
        guard let (word, start) = word(in: text, endingAt: last) else { return (nil, nil) }
        guard let earlier = text[..<start].lastIndex(where: { !$0.isWhitespace }) else { return ("^ " + word, word) }
        if text[(earlier + 1)..<start].contains(where: \.isNewline) || ".?!\u{2026}".contains(text[earlier]) { return ("^ " + word, word) }
        // Straight after a mark ("#tag", "(word"): nothing to go on.
        if earlier == start - 1 { return (nil, nil) }
        guard let (first, _) = Self.word(in: text, endingAt: earlier) else { return (nil, word) }
        return (first + " " + word, word)
    }

    /// The word ending here, in lower case letters only ("don't": dont), and where it starts.
    private static func word(in text: [Character], endingAt end: Int) -> (String, start: Int)? {
        var start = end + 1
        while start > 0, text[start - 1].isLetter || text[start - 1] == "'" || text[start - 1] == "\u{2019}" { start -= 1 }
        guard start <= end else { return nil }
        let letters = String(text[start...end]).lowercased().filter { $0 != "'" && $0 != "\u{2019}" }
        guard !letters.isEmpty, letters.utf8.allSatisfy({ $0 >= 97 && $0 <= 122 }) else { return nil }
        return (letters, start)
    }

    struct Line {
        var total: Double
        var different: Double
        var words: [([UInt8], Double)]
    }

    /// A line, found by halves.
    func line(for context: String) -> Line? {
        let key = Array((context + "\t").utf8)
        return file.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) -> Line? in
            let newLine = UInt8(ascii: "\n")
            var low = 0, high = bytes.count
            while low < high {
                // The line that the middle is in.
                var start = (low + high) / 2
                while start > low, bytes[start - 1] != newLine { start -= 1 }
                var end = start
                while end < bytes.count, bytes[end] != newLine { end += 1 }
                var place = 0
                while place < key.count, start + place < end, bytes[start + place] == key[place] { place += 1 }
                if place == key.count {
                    let parts = bytes[(start + place)..<end].split(separator: UInt8(ascii: " "))
                    guard parts.count >= 2 else { return nil }
                    func number(_ part: Slice<UnsafeRawBufferPointer>) -> Double { Double(part.reduce(0) { $0 * 10 + Int($1) - 48 }) }
                    var words: [([UInt8], Double)] = []
                    for at in stride(from: 2, to: parts.count - 1, by: 2) { words.append((Array(parts[at]), number(parts[at + 1]))) }
                    return Line(total: number(parts[0]), different: number(parts[1]), words: words)
                }
                // The tab after a word sorts before any letter or space, so "i" comes before "i am".
                if start + place < end, bytes[start + place] > key[place] { high = start } else { low = end + 1 }
            }
            return nil
        }
    }
}

extension TypingWords {
    /// How far smart keys go from the letters of the word alone towards the letters the words
    /// before make likely, as logarithms. All the way helped fast typing most, but changed more of
    /// careful typists' letters, and slang ("u", "im"), for the worse (KeyboardBench, 17 Dec 2026).
    static let wordsBefore = 0.3

    /// How likely each letter, a to z, is to come next, from the word so far and the words before it.
    public func nextLetter(after soFar: String, following: WordsAfter.Chances?) -> [Double] {
        var chances = nextLetter(after: soFar)
        guard let following, let prefix = Self.letters(soFar) else { return chances }
        // The share of the listed words that go on with each letter.
        var share = [Double](repeating: 0, count: 26), listed = 0.0
        for (word, chance) in following.words where word.count > prefix.count && word.starts(with: prefix) {
            share[Int(word[prefix.count] - Self.a)] += chance
            listed += chance
        }
        guard listed > 0 else { return chances }
        // How much they count against any word that starts this way, by how often it's used.
        let starting = range(prefix)
        let usual = following.rest * Double(sums[starting.upperBound] - sums[starting.lowerBound]) / total
        let trust = listed / (listed + usual)
        for letter in 0..<26 {
            let blended = trust * share[letter] / listed + (1 - trust) * chances[letter]
            chances[letter] = exp((1 - Self.wordsBefore) * log(chances[letter]) + Self.wordsBefore * log(max(blended, 1e-9)))
        }
        return chances
    }

    /// How much likelier a word is after the words before than by how often it's used (a logarithm, 0 or more).
    func lift(of word: String, following: WordsAfter.Chances) -> Double {
        guard let letters = Self.letters(word.replacing("'", with: "")), let chance = following.words[letters] else { return 0 }
        let usual = Double(max(often(word), 1)) / total
        return log(1 + chance / (following.rest * usual))
    }
}
