import Foundation

/// How alike two bits of text sound (SPEC.md 4.2), to tell a misheard word ("whisper" for Vesper)
/// from a change of mind ("Monday" to "Tuesday"). Rough, as English spelling is: words become
/// sounds by a few rules, and the sounds are lined up.
public enum SoundAlike {
    /// Likely misheard, from 0 (nothing alike) to 1 (the same).
    public static let misheard = 0.65

    public static func likeness(_ one: String, _ other: String) -> Double {
        likeness(sounds(one), sounds(other))
    }

    static func likeness(_ a: [Sound], _ b: [Sound]) -> Double {
        let most = max(size(a), size(b))
        guard most > 0 else { return 0 }
        return max(0, 1 - distance(a, b) / most)
    }

    enum Sound: Equatable { case vowel, b, p, d, t, g, k, v, f, s, z, sh, ch, j, m, n, l, r, w, y, h, th, /* as in "car" */ softR }

    private static let vowels = Set("aeiouy")

    static func sounds(_ text: String) -> [Sound] {
        text.lowercased().folding(options: .diacriticInsensitive, locale: nil)
            .split { !$0.isLetter && $0 != "'" && $0 != "\u{2019}" }
            .flatMap { sounds(ofWord: $0.filter { ("a"..."z").contains($0) }) }
            .reduce(into: []) { found, sound in if found.last != sound { found.append(sound) } }
    }

    private static func sounds(ofWord word: String) -> [Sound] {
        let letters = Array(word)
        var found: [Sound] = []
        var at = 0
        func next(_ text: String) -> Bool { letters[at...].starts(with: text) }
        func isVowel(_ place: Int) -> Bool { letters.indices.contains(place) && vowels.contains(letters[place]) }
        func isSoft(_ place: Int) -> Bool { letters.indices.contains(place) && "eiy".contains(letters[place]) }
        func take(_ count: Int, _ sounds: Sound...) {
            found += sounds
            at += count
        }
        while at < letters.count {
            let start = at == 0, last = at == letters.count - 1
            if start, next("kn") || next("gn") || next("pn") { take(2, .n) }
            else if start, next("wr") { take(2, .r) }
            else if start, next("ps") { take(2, .s) }
            else if next("tion") || next("sion") { take(4, .sh, .vowel, .n) }
            else if next("tch") { take(3, .ch) }
            else if next("ch") { take(2, .ch) }
            else if next("sh") { take(2, .sh) }
            else if next("ph") { take(2, .f) }
            else if next("th") { take(2, .th) }
            // As in Siobhan and Niamh.
            else if next("bh") || next("mh") { take(2, .v) }
            else if next("gh") || next("dh") { if start { take(2, .g) } else { take(2) } }
            else if next("wh") { take(2, .w) }
            else if next("ck") { take(2, .k) }
            else if next("qu") { take(2, .k, .w) }
            else if next("dg"), isSoft(at + 2) { take(2, .j) }
            else {
                let letter = letters[at]
                // The e at the end of "shove".
                let isSilent = letter == "e" && last && found.contains(.vowel) && found.last != .vowel
                switch letter {
                case "y" where isVowel(at + 1) && !isVowel(at - 1): take(1, .y)
                case "a", "e", "i", "o", "u", "y": if isSilent { take(1) } else { take(1, .vowel) }
                case "b": take(1, .b)
                case "c": take(1, isSoft(at + 1) ? .s : .k)
                case "d": take(1, .d)
                case "f": take(1, .f)
                case "g": take(1, isSoft(at + 1) ? .j : .g)
                case "h": if isVowel(at + 1) { take(1, .h) } else { take(1) }
                case "j": take(1, .j)
                case "k", "q": take(1, .k)
                case "l": take(1, .l)
                case "m": take(1, .m)
                case "n": take(1, .n)
                case "p": take(1, .p)
                case "r": take(1, isVowel(at - 1) && !isVowel(at + 1) ? .softR : .r)
                case "s": take(1, .s)
                case "t": take(1, .t)
                case "v": take(1, .v)
                case "w": if isVowel(at + 1) { take(1, .w) } else { take(1) }
                case "x": if start { take(1, .z) } else { take(1, .k, .s) }
                case "z": take(1, .z)
                default: take(1)
                }
            }
        }
        return found
    }

    /// Vowels are spelt so many ways that they count for little.
    private static func size(_ sound: Sound) -> Double { sound == .vowel ? 0.5 : sound == .softR ? 0.25 : 1 }

    static func size(_ sounds: [Sound]) -> Double { sounds.reduce(0) { $0 + size($1) } }

    /// What it costs to leave a sound out, or put one in.
    private static func missing(_ sound: Sound) -> Double {
        switch sound {
        case .vowel, .softR: 0.25
        case .h, .w, .y: 0.6
        default: 1
        }
    }

    private static let close: [[Sound]] = [
        [.b, .p], [.d, .t], [.g, .k], [.v, .f], [.s, .z], [.s, .sh], [.sh, .ch], [.ch, .j], [.ch, .t], [.sh, .j], [.z, .j], [.m, .n], [.w, .v],
        [.th, .t], [.th, .d], [.th, .f], [.th, .s], [.th, .v], [.g, .j], [.y, .j], [.k, .ch], [.s, .k], [.r, .w], [.r, .l], [.b, .v],
    ]

    private static func swap(_ a: Sound, _ b: Sound) -> Double {
        if a == b { return 0 }
        switch (a, b) {
        case (.r, .softR), (.softR, .r): return 0
        case (.vowel, .softR), (.softR, .vowel), (.vowel, .w), (.w, .vowel), (.vowel, .y), (.y, .vowel): return 0.35
        default: return close.contains { $0.contains(a) && $0.contains(b) } ? 0.35 : 1
        }
    }

    private static func distance(_ a: [Sound], _ b: [Sound]) -> Double {
        var row = [0.0]
        for sound in b { row.append(row[row.count - 1] + missing(sound)) }
        for one in a {
            var diagonal = row[0]
            row[0] += missing(one)
            for (place, other) in b.enumerated() {
                let best = min(diagonal + swap(one, other), row[place + 1] + missing(one), row[place] + missing(other))
                diagonal = row[place + 1]
                row[place + 1] = best
            }
        }
        return row[b.count]
    }
}

extension LastDictation {
    /// Words in a dictation that have become others.
    public struct Change: Equatable, Sendable {
        public let heard: String
        public let written: String
        /// How alike they sound.
        public let likeness: Double
    }

    /// What's been changed in whatever part of the dictation is in the box, as iOS often shows a
    /// keyboard only the part near the cursor. `skipping` is a word of the box (counting from 0)
    /// still being typed. `whole` means `field` is all of this dictation and nothing else, as put
    /// right in the Mac's Fix last dictation window: it's sure to be this one, however much changed.
    public func changes(in field: String, skipping: Int? = nil, whole: Bool = false) -> [Change] {
        let said = Array(Self.written(words).prefix(Self.most)), now = Array(Self.written(field).suffix(Self.most))
        let skipped = skipping.map { $0 - max(0, Self.written(field).count - now.count) }
        guard let lined = Self.lineUp(said.map { $0.lowercased() }, now.map { $0.lowercased() }) else {
            // Nothing left the same: in the window, a short one was put right all at once ("Shavon").
            guard whole, (1...4).contains(said.count), (1...4).contains(now.count) else { return [] }
            let heard = said.joined(separator: " "), written = now.joined(separator: " ")
            return [Change(heard: heard, written: written, likeness: SoundAlike.likeness(heard, written))]
        }
        // Enough of it there to be sure it's this dictation.
        guard whole || lined.same >= min(4, max(1, said.count - 1)) && lined.same * 3 >= lined.said.count * 2 else { return [] }

        var found: [Change] = []
        func add(_ heard: Range<Int>, _ written: Range<Int>, mustSoundAlike: Bool) {
            guard (1...4).contains(heard.count), (1...4).contains(written.count) else { return }
            var best: (heard: Range<Int>, written: Range<Int>, likeness: Double)?
            // The words either side may have changed too, so the parts that sound alike are found.
            for h in Self.parts(of: heard) {
                for w in Self.parts(of: written) {
                    let likeness = SoundAlike.likeness(said[h].joined(separator: " "), now[w].joined(separator: " "))
                    if likeness >= SoundAlike.misheard, likeness > best?.likeness ?? 0 { best = (h, w, likeness) }
                }
            }
            if best == nil, !mustSoundAlike { best = (heard, written, 0) }
            guard let best, !best.written.contains(where: { $0 == skipped }) else { return }
            found.append(Change(heard: said[best.heard].joined(separator: " "), written: now[best.written].joined(separator: " "), likeness: best.likeness))
        }
        // A changed first or last word has nothing beyond it to line up with, unless the box is only this.
        if whole {
            add(0..<lined.said.lowerBound, 0..<lined.now.lowerBound, mustSoundAlike: false)
        } else if lined.said.lowerBound <= 3 {
            add(0..<lined.said.lowerBound, max(0, lined.now.lowerBound - 3)..<lined.now.lowerBound, mustSoundAlike: true)
        }
        for (heard, written) in lined.changed { add(heard, written, mustSoundAlike: false) }
        let left = said.count - lined.said.upperBound
        if whole {
            add(lined.said.upperBound..<said.count, lined.now.upperBound..<now.count, mustSoundAlike: false)
        } else if left <= 3 {
            add(lined.said.upperBound..<said.count, lined.now.upperBound..<min(now.count, lined.now.upperBound + 3), mustSoundAlike: true)
        }
        // Only its capitals: "whatsapp" to "WhatsApp".
        for (heard, written) in lined.kept where said[heard] != now[written] && written != skipped {
            found.append(Change(heard: said[heard], written: now[written], likeness: 1))
        }
        return found
    }

    /// Words, longer than which it isn't all looked at.
    private static let most = 400

    private static func written(_ text: String) -> [String] {
        text.split(whereSeparator: \.isWhitespace).map { $0.trimmingCharacters(in: .punctuationCharacters.union(.symbols)) }.filter { !$0.isEmpty }
    }

    /// Which word of `before` (text up to the cursor) the cursor is touching the end of, counted as
    /// `changes(in:skipping:)` does.
    static func wordAtCursor(_ before: String) -> Int? {
        guard let last = before.last, !last.isWhitespace, !last.isPunctuation else { return nil }
        return written(before).count - 1
    }

    private static func parts(of range: Range<Int>) -> [Range<Int>] {
        range.flatMap { start in (start..<range.upperBound).map { start..<($0 + 1) } }
    }

    private struct LinedUp {
        /// The parts that match, how many words are the same, and those that are.
        var said: Range<Int>, now: Range<Int>, same: Int
        var kept: [(Int, Int)]
        /// Between words that are the same.
        var changed: [(Range<Int>, Range<Int>)]
    }

    /// The longest stretch of each that's nearly the same (Smith and Waterman's way).
    private static func lineUp(_ a: [String], _ b: [String]) -> LinedUp? {
        guard !a.isEmpty, !b.isEmpty else { return nil }
        let wide = b.count + 1
        var scores = [Int32](repeating: 0, count: (a.count + 1) * wide)
        var best: (score: Int32, i: Int, j: Int) = (0, 0, 0)
        for i in 1...a.count {
            for j in 1...b.count {
                let score = max(0, scores[(i - 1) * wide + j - 1] + (a[i - 1] == b[j - 1] ? 2 : -1), scores[(i - 1) * wide + j] - 1, scores[i * wide + j - 1] - 1)
                scores[i * wide + j] = score
                if score > 0, score >= best.score { best = (score, i, j) }
            }
        }
        guard best.score > 0 else { return nil }
        var (i, j) = (best.i, best.j)
        var kept: [(Int, Int)] = []
        while i > 0, j > 0, scores[i * wide + j] > 0 {
            let score = scores[i * wide + j], same = a[i - 1] == b[j - 1]
            if score == scores[(i - 1) * wide + j - 1] + (same ? 2 : -1) {
                i -= 1
                j -= 1
                if same { kept.append((i, j)) }
            } else if score == scores[(i - 1) * wide + j] - 1 {
                i -= 1
            } else {
                j -= 1
            }
        }
        kept.reverse()
        guard let first = kept.first, let last = kept.last else { return nil }
        var changed: [(Range<Int>, Range<Int>)] = []
        for (one, next) in zip(kept, kept.dropFirst()) where next.0 > one.0 + 1 && next.1 > one.1 + 1 {
            changed.append(((one.0 + 1)..<next.0, (one.1 + 1)..<next.1))
        }
        return LinedUp(said: first.0..<(last.0 + 1), now: first.1..<(last.1 + 1), same: kept.count, kept: kept, changed: changed)
    }
}
