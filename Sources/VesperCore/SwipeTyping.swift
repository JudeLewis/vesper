import CoreGraphics
import Foundation

/// Where a finger was at one moment of a swipe.
public struct SwipePoint: Equatable, Sendable {
    public let place: CGPoint
    public let time: TimeInterval

    public init(_ place: CGPoint, at time: TimeInterval) {
        self.place = place
        self.time = time
    }
}

/// Swipe typing (SPEC.md 9.2): one finger drawn through a word's letters. A swipe is compared
/// with each word's keys, in order: how near it passed to each, and how far it strayed from
/// the straight lines between them.
public struct Swipe: Sendable {
    struct Tuning: Sendable {
        /// How far from a key's middle a swipe usually passes, in keys.
        var spread = 0.61
        /// The same for where it starts, which people aim best, and where it ends, which they overshoot.
        var startSpread = 0.45
        var endSpread = 0.7
        /// What straying from the line between two keys costs.
        var stray = 0.75
        /// What passing a letter at full speed costs: people slow down for the ones they mean.
        var speed = 0.24
        /// What each letter costs. Below nothing, as it's rarely by chance that a swipe passes a letter.
        var letter = -0.8
        /// How much being a common word counts.
        var common = 0.72
        /// How much worse than the best so far a word can be before it's given up on.
        var hopeless = 14.0
    }

    let tuning: Tuning
    /// The swipe as evenly spaced points.
    let count: Int
    /// What it costs for each letter, a to z, to be meant at each point.
    let near: [[Double]]
    /// The same for the first and last letters, at the two ends.
    let first: [Double]
    let last: [Double]
    /// For each pair of letters, the cost of straying from the line between them, added up along the swipe.
    let strays: [[Double]]

    /// nil if it's too short to mean anything.
    public init?(_ points: [SwipePoint], places: LetterPlaces) { self.init(points, places: places, tuning: Tuning()) }

    init?(_ points: [SwipePoint], places: LetterPlaces, tuning: Tuning) {
        self.tuning = tuning
        let key = Double(places.keyWidth)
        guard key > 0 else { return nil }
        let keys = places.middles.map { (x: Double($0.x) / key, y: Double($0.y) / key) }

        // Evenly spaced along its length, each with how fast the finger was going there.
        var xs: [Double] = [], ys: [Double] = [], times: [Double] = []
        for point in points {
            let x = Double(point.place.x) / key, y = Double(point.place.y) / key
            if let lastX = xs.last, hypot(x - lastX, y - ys[ys.count - 1]) < 0.02 { continue }
            xs.append(x)
            ys.append(y)
            times.append(point.time)
        }
        guard xs.count > 1 else { return nil }
        var along = [0.0]
        for i in 1..<xs.count { along.append(along[i - 1] + hypot(xs[i] - xs[i - 1], ys[i] - ys[i - 1])) }
        let length = along[along.count - 1]
        guard length > 0.5 else { return nil }
        let count = min(max(Int(length / 0.2), 8), 90)
        let gap = length / Double(count - 1)
        var at: [(x: Double, y: Double, time: Double)] = []
        var place = 0
        for i in 0..<count {
            let goal = min(Double(i) * gap, length)
            while place < along.count - 2, along[place + 1] < goal { place += 1 }
            let share = (goal - along[place]) / max(along[place + 1] - along[place], 1e-9)
            func between(_ list: [Double]) -> Double { list[place] + (list[place + 1] - list[place]) * share }
            at.append((between(xs), between(ys), between(times)))
        }
        // 1 is the swipe's average speed. The points are evenly spaced, so it's only the time between them.
        let usual = max((at[count - 1].time - at[0].time) / Double(count - 1), 1e-4)
        let speeds = (0..<count).map { i -> Double in
            let from = max(i - 1, 0), to = min(i + 1, count - 1)
            return min(usual / max((at[to].time - at[from].time) / Double(to - from), usual / 3), 2)
        }

        func cost(_ letter: Int, _ i: Int, _ spread: Double) -> Double {
            let dx = at[i].x - keys[letter].x, dy = at[i].y - keys[letter].y
            return (dx * dx + dy * dy) / (2 * spread * spread)
        }
        self.count = count
        near = (0..<26).map { letter in (0..<count).map { cost(letter, $0, tuning.spread) + tuning.speed * speeds[$0] + tuning.letter } }
        first = (0..<26).map { cost($0, 0, tuning.startSpread) }
        last = (0..<26).map { cost($0, count - 1, tuning.endSpread) }
        var strays = [[Double]](repeating: [], count: 26 * 26)
        for from in 0..<26 {
            for to in 0..<26 {
                let start = keys[from], dx = keys[to].x - start.x, dy = keys[to].y - start.y
                let long = max(dx * dx + dy * dy, 1e-9)
                var sum = 0.0
                strays[from * 26 + to] = at.map { point in
                    let px = point.x - start.x, py = point.y - start.y
                    let share = min(max((px * dx + py * dy) / long, 0), 1)
                    let ox = px - share * dx, oy = py - share * dy
                    sum += tuning.stray * gap * (ox * ox + oy * oy) / (2 * tuning.spread * tuning.spread)
                    return sum
                }
            }
        }
        self.strays = strays
    }

    /// The cost of having got to each point of the swipe at this letter, from the costs at the
    /// one before. The lowest of them, too.
    func step(_ before: [Double], from: Int, to: Int, into row: inout [Double]) -> Double {
        let stray = strays[from * 26 + to], near = near[to]
        var best = Double.infinity, lowest = Double.infinity
        for i in 0..<count {
            let here = near[i] + stray[i] + best
            row[i] = here
            lowest = min(lowest, here)
            best = min(best, before[i] - stray[i])
        }
        return lowest
    }

    /// The cost of ending the word at this letter, from the costs at the one before.
    func end(_ before: [Double], from: Int, to: Int) -> Double {
        let stray = strays[from * 26 + to]
        var best = Double.infinity
        for i in 0..<count { best = min(best, before[i] - stray[i]) }
        return best + stray[count - 1] + last[to]
    }

    func start(_ letter: Int, into row: inout [Double]) -> Double {
        for i in 0..<count { row[i] = .infinity }
        row[0] = first[letter]
        return row[0]
    }

    /// How well a word that isn't on the list (the user's own, or a name) fits.
    func cost(of letters: [UInt8]) -> Double? {
        var keys: [Int] = []
        for byte in letters where keys.last != Int(byte) - 97 { keys.append(Int(byte) - 97) }
        guard keys.count > 1, keys.allSatisfy({ (0..<26).contains($0) }) else { return nil }
        var row = [Double](repeating: 0, count: count), next = row
        _ = start(keys[0], into: &row)
        for k in 1..<max(keys.count - 1, 1) {
            _ = step(row, from: keys[k - 1], to: keys[k], into: &next)
            swap(&row, &next)
        }
        return end(row, from: keys[keys.count - 2], to: keys[keys.count - 1])
    }
}

extension TypingWords {
    /// The words a swipe most likely meant, best first. Never the rude ones.
    func matches(for swipe: Swipe, british: Bool, keep: Int = 4) -> [Match] {
        let everything = total, tuning = swipe.tuning
        var best: [Match] = []
        // As for typed words: the list is sorted, so each word only works out the letters
        // where it differs from the last one. Doubled letters are one place on the keys.
        var rows = [[Double]](repeating: [Double](repeating: .infinity, count: swipe.count), count: 42)
        var word: [UInt8] = []
        var index = 0

        while index < starts.count {
            let start = Int(starts[index]), length = Int(lengths[index])
            var depth = 0
            while depth < min(word.count, length), word[depth] == file[start + depth] { depth += 1 }
            word.removeSubrange(depth...)
            // As good as anything that starts this way could be.
            let limit = best.count < keep ? .infinity : best[0].cost + tuning.hopeless
            var hopeless = false
            while depth < length {
                let letter = file[start + depth], which = Int(letter - Self.a)
                word.append(letter)
                var low: Double
                if depth == 0 {
                    low = swipe.start(which, into: &rows[0])
                } else if word[depth - 1] == letter {
                    rows[depth] = rows[depth - 1]
                    low = -.infinity
                } else {
                    // Taken out for the moment, so it isn't copied.
                    var row = rows[depth]
                    rows[depth] = []
                    low = swipe.step(rows[depth - 1], from: Int(word[depth - 1] - Self.a), to: which, into: &row)
                    rows[depth] = row
                }
                depth += 1
                if low > limit {
                    index = range(word, from: index).upperBound
                    hopeless = true
                    break
                }
            }
            if hopeless { continue }
            // The last letter that's a different key from the one before it.
            var end = length - 1
            while end > 0, word[end - 1] == word[length - 1] { end -= 1 }
            if end > 0, sums[index + 1] > sums[index] {
                let cost = swipe.end(rows[end - 1], from: Int(word[end - 1] - Self.a), to: Int(word[length - 1] - Self.a))
                let score = tuning.common * log(often(index, british: british) / everything) - cost
                if best.count < keep || score > best[best.count - 1].score {
                    let match = Match(word: text(index), score: score, cost: cost)
                    best.insert(match, at: best.firstIndex { $0.score < score } ?? best.count)
                    if best.count > keep { best.removeLast() }
                }
            }
            index += 1
        }
        return best
    }
}

extension Autocorrect {
    /// How common the user's own words, and contacts' names, are taken to be (a logarithm):
    /// about as common as "garden", and as "lettuce".
    private static let ownWord = -9.0, name = -12.0
    /// Words people text all the time, which the list, made mostly from books, thinks are rare
    /// ("hello" came out as "help"): about as common as "morning".
    private static let texting = -7.5
    static let textingWords = ["hello", "hey", "hi", "thanks", "thank", "okay", "ok", "yeah", "yes", "yep", "nope", "sorry", "please", "bye", "cheers",
                               "lol", "haha", "cool", "awesome", "amazing", "lovely", "tonight", "tomorrow", "weekend", "birthday", "dinner",
                               "lunch", "pub", "gym", "phone", "text", "mate", "guys", "gonna", "wanna", "maybe", "later", "soon"]
    /// A word whose first or last key is further from the swipe's ends than this isn't looked at.
    private static let tooFar = 8.0

    /// The words a swipe most likely meant, best first, as they're written.
    public func words(for swipe: Swipe, keep: Int = 4) -> [String] {
        var found = words.matches(for: swipe, british: british, keep: keep).map { (text: own[$0.word.lowercased()] ?? $0.word, score: $0.score) }
        func add(_ key: String, _ written: String, _ common: Double) {
            guard let letters = TypingWords.letters(key), let first = letters.first, let last = letters.last,
                  swipe.first[Int(first) - 97] < Self.tooFar, swipe.last[Int(last) - 97] < Self.tooFar,
                  let cost = swipe.cost(of: letters) else { return }
            found.append((written, swipe.tuning.common * common - cost))
        }
        for word in Self.textingWords where own[word] == nil { add(word, word, Self.texting) }
        for (key, written) in own { add(key, written, Self.ownWord) }
        // Only names: "omw" for "On my way!" is for typing.
        for (key, written) in names where own[key] == nil && written.lowercased() == key { add(key, written, Self.name) }
        var seen: Set<String> = []
        return found.sorted { $0.score > $1.score }.map(\.text).filter { seen.insert($0.lowercased()).inserted }.prefix(keep).map { $0 }
    }
}
