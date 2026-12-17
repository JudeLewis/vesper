import Foundation

/// The iPhone keyboard's list of English words and how often each is used (iPhone/Keyboard/words.txt,
/// made by scripts/make-word-list.py). Smart keys ask it which letter is likely next; autocorrect
/// asks it for the word most likely meant.
public struct TypingWords: Sendable {
    /// The file itself; each word is read from where it starts.
    let file: [UInt8]
    let starts: [UInt32]
    let lengths: [UInt8]
    /// How often all the words before each one are used, added up (one longer than `starts`).
    let sums: [UInt32]
    /// How a word is written, where that isn't just its letters: don't, Monday.
    private let written: [Int: String]
    /// Words only American, or only British, English spells this way.
    private let american: Set<Int>
    private let british: Set<Int>
    /// How likely each letter is after another (row 26: at the start of a word).
    private let pairs: [Double]

    static let a = UInt8(ascii: "a")
    private static let space = UInt8(ascii: " "), newLine = UInt8(ascii: "\n")

    /// Lines of "letters how-often", then how it's written and "us" or "uk" if they apply,
    /// sorted by the letters.
    public init(_ data: Data) {
        let file = [UInt8](data)
        var starts: [UInt32] = [], lengths: [UInt8] = [], sums: [UInt32] = [0]
        var written: [Int: String] = [:], american: Set<Int> = [], british: Set<Int> = []
        var pairs = [Double](repeating: 0.5, count: 27 * 26)
        starts.reserveCapacity(80_000)
        lengths.reserveCapacity(80_000)
        sums.reserveCapacity(80_000)

        file.withUnsafeBufferPointer { bytes in
            var at = 0
            while at < bytes.count {
                let start = at
                while at < bytes.count, bytes[at] >= Self.a, bytes[at] <= Self.a + 25 { at += 1 }
                let length = at - start
                var count: UInt32 = 0
                if at < bytes.count, bytes[at] == Self.space { at += 1 }
                while at < bytes.count, bytes[at] >= 48, bytes[at] <= 57 {
                    count = count &* 10 &+ UInt32(bytes[at] - 48)
                    at += 1
                }
                let more = at
                while at < bytes.count, bytes[at] != Self.newLine { at += 1 }
                if length > 0, length < 40 {
                    let index = starts.count
                    for part in String(decoding: bytes[more..<at], as: UTF8.self).split(separator: " ") {
                        switch part {
                        case "us": american.insert(index)
                        case "uk": british.insert(index)
                        default: written[index] = String(part)
                        }
                    }
                    starts.append(UInt32(start))
                    lengths.append(UInt8(length))
                    sums.append(sums[index] &+ count)
                    // Rare words count too, but less: names and new words follow the same patterns.
                    let weight = log2(Double(count) + 2)
                    var last = 26
                    for place in start..<(start + length) {
                        let letter = Int(bytes[place] - Self.a)
                        pairs[last * 26 + letter] += weight
                        last = letter
                    }
                }
                at += 1
            }
        }
        for row in 0..<27 {
            let total = pairs[(row * 26)..<(row * 26 + 26)].reduce(0, +)
            for letter in 0..<26 { pairs[row * 26 + letter] /= total }
        }
        self.file = file
        self.starts = starts
        self.lengths = lengths
        self.sums = sums
        self.written = written
        self.american = american
        self.british = british
        self.pairs = pairs
    }

    public var count: Int { starts.count }

    /// A word's letters, if it's only letters from a to z.
    static func letters(_ word: String) -> [UInt8]? {
        let letters = Array(word.lowercased().utf8)
        return letters.allSatisfy { $0 >= a && $0 <= a + 25 } ? letters : nil
    }

    // MARK: Looking words up

    /// The place of the first word that isn't before these letters.
    private func place(of letters: [UInt8], from: Int = 0) -> Int {
        var low = from, high = starts.count
        while low < high {
            let middle = (low + high) / 2
            if isBefore(middle, letters) { low = middle + 1 } else { high = middle }
        }
        return low
    }

    private func isBefore(_ index: Int, _ letters: [UInt8]) -> Bool {
        let start = Int(starts[index]), length = Int(lengths[index])
        for place in 0..<min(length, letters.count) where file[start + place] != letters[place] {
            return file[start + place] < letters[place]
        }
        return length < letters.count
    }

    /// Every word that starts with these letters.
    func range(_ prefix: [UInt8], from: Int = 0) -> Range<Int> {
        guard var last = prefix.last else { return 0..<starts.count }
        let low = place(of: prefix, from: from)
        last += 1
        return low..<place(of: prefix.dropLast() + [last], from: low)
    }

    private func index(of letters: [UInt8]) -> Int? {
        let found = place(of: letters)
        guard found < starts.count, Int(lengths[found]) == letters.count else { return nil }
        let start = Int(starts[found])
        return file[start..<(start + letters.count)].elementsEqual(letters) ? found : nil
    }

    public func contains(_ word: String) -> Bool {
        Self.letters(word).flatMap(index(of:)) != nil
    }

    /// How a word is written when that isn't just its letters ("dont": don't, "monday": Monday).
    public func written(_ word: String) -> String? {
        Self.letters(word).flatMap(index(of:)).flatMap { written[$0] }
    }

    func text(_ index: Int) -> String {
        written[index] ?? String(decoding: file[Int(starts[index])..<(Int(starts[index]) + Int(lengths[index]))], as: UTF8.self)
    }

    /// How often a word is used, for offering it: the other kind of English's spellings hardly at all.
    func often(_ index: Int, british inBritish: Bool) -> Double {
        let count = Double(sums[index + 1] - sums[index])
        return (inBritish ? american : british).contains(index) ? count / 30 : count
    }

    /// How often a word is used, however it's written.
    func often(_ word: String) -> Int {
        guard let index = Self.letters(word.replacing("'", with: "")).flatMap(index(of:)) else { return 0 }
        return Int(sums[index + 1] - sums[index])
    }

    var total: Double { Double(sums[sums.count - 1]) }

    // MARK: The next letter

    /// How likely each letter, a to z, is to come next in a word.
    public func nextLetter(after soFar: String) -> [Double] {
        guard let prefix = Self.letters(soFar) else { return [Double](repeating: 1.0 / 26, count: 26) }
        let row = prefix.last.map { Int($0 - Self.a) } ?? 26
        var chances = Array(pairs[(row * 26)..<(row * 26 + 26)])
        let words = range(prefix)
        let all = Double(sums[words.upperBound] - sums[words.lowerBound])
        guard all > 0 else { return chances }
        var from = words.lowerBound
        for letter in 0..<26 {
            let here = range(prefix + [Self.a + UInt8(letter)], from: from)
            let share = Double(sums[here.upperBound] - sums[here.lowerBound]) / all
            chances[letter] = 0.85 * share + 0.15 * chances[letter]
            from = here.upperBound
        }
        return chances
    }

    /// How likely these letters are as a word that isn't on the list, such as a name (a logarithm).
    func chanceAsNewWord(_ letters: [UInt8]) -> Double {
        var last = 26, sum = 0.0
        for letter in letters {
            sum += log(pairs[last * 26 + Int(letter - Self.a)])
            last = Int(letter - Self.a)
        }
        return sum
    }

    // MARK: Words for what's typed

    /// The commonest words that start with what's typed, not counting that itself.
    public func endings(of soFar: String, limit: Int, british: Bool) -> [String] {
        guard let prefix = Self.letters(soFar), !prefix.isEmpty else { return [] }
        var best: [(index: Int, often: Double)] = []
        for index in range(prefix) where Int(lengths[index]) > prefix.count {
            let often = often(index, british: british)
            guard often >= 1, best.count < limit || often > best[best.count - 1].often else { continue }
            best.insert((index, often), at: best.firstIndex { $0.often < often } ?? best.count)
            if best.count > limit { best.removeLast() }
        }
        return best.map { text($0.index) }
    }

    struct Match: Equatable {
        let word: String
        /// How likely it is to be what was meant (a logarithm; higher is likelier).
        let score: Double
        /// How far it is from what was typed.
        let cost: Double
    }

    /// Two words run together ("thisis"), or another key hit instead of space ("thisnis"): the
    /// likeliest two. Only the commonest words, as two rarer ones joined are more often a name or
    /// a word of their own ("tobias", "audiobook"), and only two that people write one after the
    /// other, so a slip in one word isn't made two ("theit" is their, not "the it"). A single
    /// letter only for "a" and "I".
    func split(_ typed: [UInt8], pairs: WordPairs, british: Bool) -> Match? {
        guard typed.count >= 4 else { return nil }
        let everything = total
        var best: Match?
        for cut in 1..<(typed.count - 1) {
            for hit in [false, true] {
                if hit, !Self.besideSpace.contains(typed[cut]) { continue }
                let left = Array(typed[..<cut]), right = Array(typed[(cut + (hit ? 1 : 0))...])
                // A letter by itself is "a" or "I", and never beside a key hit for space ("iman").
                let short = left.count == 1 || right.count == 1
                guard [left, right].allSatisfy({ $0.count > 1 || $0 == [Self.a] || $0 == [Self.a + 8] }), !(hit && short),
                      let first = index(of: left), let second = index(of: right),
                      let next = pairs.chance(of: right, after: left) else { continue }
                let one = often(first, british: british)
                let cost = hit ? Slips.spaceHit : Slips.spaceMissed
                let score = 0.85 * (log(one / everything) + log(next)) - cost + Slips.secondWord
                if score > best?.score ?? -.infinity { best = Match(word: text(first) + " " + text(second), score: score, cost: cost) }
            }
        }
        return best
    }

    /// The letters next to the space bar.
    private static let besideSpace: Set<UInt8> = Set("cvbnm".utf8)

    /// What it takes to turn what was typed into a word: lower is a likelier slip.
    struct Slips {
        /// For each letter typed, what it costs for each of a to z to have been meant.
        var instead: [[Double]]
        /// For each letter typed, what it costs for it not to belong there.
        var extra: [Double]
        static let missed = 3.3, missedDouble = 2.0, missedFirst = 5.0, swapped = 2.4
        /// Space missed out between two words, or a key beside it hit instead.
        static let spaceMissed = 3.3, spaceHit = 4.0
        /// Two words are less likely than one only because there are two: the second would have
        /// come next anyway, so it costs less than its own chance.
        static let secondWord = 2.0
    }

    /// The likeliest words for what was typed, best first: letters hit by mistake, missed out,
    /// doubled or swapped round. Never the rude ones.
    func matches(for typed: [UInt8], slips: Slips, limit: Double, british: Bool, keep: Int = 3) -> [Match] {
        let n = typed.count
        guard n > 0, !starts.isEmpty else { return [] }
        let everything = total
        var best: [Match] = []
        // For each letter of the word being looked at, the cost of reaching each letter typed.
        // Words are sorted, so each only works out the rows where it differs from the last one.
        var rows = [[Double]](repeating: [Double](repeating: .infinity, count: n + 1), count: 42)
        var lowest = [Double](repeating: 0, count: 42)
        rows[0][0] = 0
        for j in 0..<n { rows[0][j + 1] = rows[0][j] + slips.extra[j] }
        var word: [UInt8] = []
        var index = 0

        while index < starts.count {
            let start = Int(starts[index]), length = Int(lengths[index])
            var depth = 0
            while depth < min(word.count, length), word[depth] == file[start + depth] { depth += 1 }
            word.removeSubrange(depth...)
            var hopeless = false
            while depth < length {
                let letter = file[start + depth]
                word.append(letter)
                let which = Int(letter - Self.a)
                let missed = depth == 0 ? Slips.missedFirst : word[depth - 1] == letter ? Slips.missedDouble : Slips.missed
                rows[depth + 1][0] = rows[depth][0] + missed
                var low = rows[depth + 1][0]
                for j in 0..<n {
                    var cost = min(rows[depth][j] + slips.instead[j][which], rows[depth][j + 1] + missed, rows[depth + 1][j] + slips.extra[j])
                    if depth > 0, j > 0, typed[j] == word[depth - 1], typed[j - 1] == letter, typed[j] != letter {
                        cost = min(cost, rows[depth - 1][j - 1] + Slips.swapped)
                    }
                    rows[depth + 1][j + 1] = cost
                    low = min(low, cost)
                }
                depth += 1
                lowest[depth] = low
                // Nothing that starts this way can be near enough: on past all of it.
                if low > limit, lowest[depth - 1] + Slips.swapped > limit {
                    index = range(word, from: index).upperBound
                    hopeless = true
                    break
                }
            }
            if hopeless { continue }
            let cost = rows[length][n]
            let often = often(index, british: british)
            if cost <= limit, sums[index + 1] > sums[index] {
                let match = Match(word: text(index), score: 0.85 * log(often / everything) - cost, cost: cost)
                best.insert(match, at: best.firstIndex { $0.score < match.score } ?? best.count)
                if best.count > keep { best.removeLast() }
            }
            index += 1
        }
        return best
    }
}

/// How often each of the commonest words follows another (iPhone/Keyboard/pairs.txt, made by
/// scripts/make-pairs.py), for putting back a space missed between two (SPEC.md 9.2).
public struct WordPairs: Sendable {
    /// By the two words' letters ("this is"), and by the first and "*" for any word after it.
    private let counts: [String: Double]

    public init(_ data: Data) {
        var counts: [String: Double] = [:]
        for line in String(decoding: data, as: UTF8.self).split(separator: "\n") {
            let parts = line.split(separator: " ")
            guard parts.count == 3, let count = Double(parts[2]) else { continue }
            counts[parts[0] + " " + parts[1]] = count
        }
        self.counts = counts
    }

    /// How likely the second word is to come straight after the first; nil if people hardly ever
    /// write them together.
    func chance(of second: [UInt8], after first: [UInt8]) -> Double? {
        let one = String(decoding: first, as: UTF8.self)
        guard let both = counts[one + " " + String(decoding: second, as: UTF8.self)], let all = counts[one + " *"], all > 0 else { return nil }
        return both / all
    }
}
