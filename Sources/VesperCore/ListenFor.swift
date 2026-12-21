import Foundation

/// The dictionary's words that are listened for by their sound (SPEC.md 4.2), so a name is written
/// right however the speech model first heard it.
public enum ListenFor {
    /// More would be slow, and find them where they weren't said.
    private static let most = 150

    /// Short words sound like too much else. A fix ("pay slip" to "payslip") only if it's for a name,
    /// and not one that's also a word, such as Mark, or every "mark" would become one.
    public static func words(in dictionary: [WordEntry], isWord: (String) -> Bool) -> [String] {
        var seen: Set<String> = []
        let found = dictionary.filter { entry in
            let words = entry.written.split(separator: " ")
            guard (1...3).contains(words.count), entry.written.count(where: \.isLetter) > 3,
                  entry.written.allSatisfy({ $0.isLetter || " -'\u{2019}".contains($0) }) else { return false }
            if entry.heard == entry.written { return true }
            return entry.written != entry.written.lowercased() && !words.allSatisfy { isWord($0.lowercased()) }
        }
        return Array(found.map(\.written).filter { seen.insert($0.lowercased()).inserted }.suffix(most))
    }
}

extension ListenFor {
    /// Whether what was said could be a listened-for word. Little words are said so often that they're
    /// rarely part of one.
    private static func isAlike(_ said: String, _ likeness: Double) -> Bool {
        let words = said.lowercased().split(separator: " ").map(String.init)
        let small = words.count { littleWords.contains($0) }
        return small < words.count && likeness >= (small == 0 ? 0.7 : 0.8) && !said.contains(where: \.isNumber)
    }

    private static let littleWords = Set(
        """
        a an and are as at be been but by can did do for from go had has have he her him his how i if in into is it its just like me my no not now \
        of off on one or our out she so some than that the their them then there they this to up us was we were what when which who will with you your
        """.split(separator: " ").map(String.init))

    /// The ones something said sounds like, the most alike first. The model that listens for them
    /// works best with ten or fewer.
    public static func candidates(in said: String, from words: [String], most: Int = 10) -> [String] {
        let heard = said.split(whereSeparator: \.isWhitespace).map { bare(String($0)).middle }
        let spans = heard.indices.flatMap { start in
            (start..<min(start + 4, heard.count)).map { heard[start...$0].joined(separator: " ").lowercased() }
        }
        let sounds = Dictionary(spans.map { ($0, SoundAlike.sounds($0)) }, uniquingKeysWith: { one, _ in one })
        return words.compactMap { word -> (word: String, likeness: Double)? in
            let wanted = SoundAlike.sounds(word), plain = word.lowercased()
            // So short that too much sounds like it.
            guard SoundAlike.size(wanted) >= 2 else { return nil }
            let best = sounds.lazy.filter { $0.key != plain }.map { ($0.key, SoundAlike.likeness($0.value, wanted)) }.filter(isAlike).map(\.1).max()
            return best.map { (word, $0) }
        }
        .sorted { $0.likeness > $1.likeness }.prefix(most).map(\.word)
    }

    /// What was said (`said`), after the model that listens for words has changed it (`new`). It's good at hearing that
    /// there's one of them somewhere, but not at which, or in place of what: it took out "about the launch"
    /// after a name (8 Dec 2026). So where it's changed something, only what sounds like one of the words
    /// becomes the one it sounds most like, and the rest stays.
    public static func checked(_ said: String, heard new: String, listeningFor words: [String]) -> String {
        let old = said.split(whereSeparator: \.isWhitespace).map(String.init)
        let changed = Changes.between(old, new.split(whereSeparator: \.isWhitespace).map(String.init))
        var result: [String] = []
        var at = 0
        for (gone, _) in changed {
            result += old[at..<gone.lowerBound]
            at = gone.upperBound
            var best: (part: Range<Int>, word: String, likeness: Double)?
            for start in gone {
                for end in (start + 1)...min(start + 4, gone.upperBound) {
                    let part = bare(old[start..<end].joined(separator: " ")).middle
                    for word in words {
                        let likeness = SoundAlike.likeness(part, word)
                        if isAlike(part, likeness), likeness > best?.likeness ?? 0 { best = (start..<end, word, likeness) }
                    }
                }
            }
            guard let best else {
                result += old[gone]
                continue
            }
            let (before, _, after) = bare(old[best.part].joined(separator: " "))
            result += old[gone.lowerBound..<best.part.lowerBound]
            result.append(before + best.word + after)
            result += old[best.part.upperBound..<gone.upperBound]
        }
        return (result + old[at...]).joined(separator: " ")
    }

    /// A word without the punctuation around it, or an 's at its end.
    private static func bare(_ text: String) -> (before: String, middle: String, after: String) {
        let before = text.prefix { !$0.isLetter && !$0.isNumber }
        var middle = text.dropFirst(before.count)
        var after = String(middle.reversed().prefix { !$0.isLetter && !$0.isNumber }.reversed())
        middle = middle.dropLast(after.count)
        for ending in ["'s", "\u{2019}s"] where middle.hasSuffix(ending) {
            after = ending + after
            middle = middle.dropLast(2)
        }
        return (String(before), String(middle), after)
    }
}

/// Where two versions of some words differ.
enum Changes {
    /// Each run of `old` that became a run of `new`, in order.
    static func between(_ old: [String], _ new: [String]) -> [(old: Range<Int>, new: Range<Int>)] {
        let a = old.map { $0.lowercased() }, b = new.map { $0.lowercased() }
        var found: [(old: Range<Int>, new: Range<Int>)] = []
        var i = 0, j = 0
        while i < a.count || j < b.count {
            if i < a.count, j < b.count, a[i] == b[j] {
                i += 1
                j += 1
                continue
            }
            // The nearest place they meet again: two words in a row, or the end.
            var gone = a.count - i, come = b.count - j
            search: for total in stride(from: 1, to: gone + come, by: 1) {
                for skipped in max(0, total - (b.count - j))...min(total, a.count - i) {
                    let x = i + skipped, y = j + total - skipped
                    let left = min(a.count - x, b.count - y)
                    guard left > 0, left > 1 || a.count - x == b.count - y, (0..<min(2, left)).allSatisfy({ a[x + $0] == b[y + $0] }) else { continue }
                    (gone, come) = (skipped, total - skipped)
                    break search
                }
            }
            found.append((i..<(i + gone), j..<(j + come)))
            i += gone
            j += come
        }
        return found
    }
}

extension HeardWord {
    /// The same words after some were heard better, with when each was said: a new one takes the
    /// time and loudness of those it replaced.
    public static func rewritten(_ words: [HeardWord], as text: String) -> [HeardWord] {
        let new = text.split(whereSeparator: \.isWhitespace).map(String.init)
        var result: [HeardWord] = []
        var at = 0
        func keep(to end: Int, _ text: (Int) -> String) {
            while at < end {
                result.append(HeardWord(
                    text(at), start: words[at].start, end: words[at].end, loudness: words[at].loudness, confidence: words[at].confidence))
                at += 1
            }
        }
        var shift = 0
        for (gone, come) in Changes.between(words.map(\.text), new) {
            keep(to: gone.lowerBound) { new[$0 + shift] }
            at = gone.upperBound
            shift = come.upperBound - gone.upperBound
            let start = gone.isEmpty ? result.last?.end ?? 0 : words[gone.lowerBound].start
            let end = gone.isEmpty ? start : words[gone.upperBound - 1].end
            let loudness = words[gone].compactMap(\.loudness).max() ?? result.last?.loudness
            let confidence = words[gone].compactMap(\.confidence).min() ?? result.last?.confidence
            let each = (end - start) / Double(max(1, come.count))
            for (place, word) in new[come].enumerated() {
                result.append(HeardWord(
                    word, start: start + each * Double(place), end: start + each * Double(place + 1), loudness: loudness,
                    confidence: confidence))
            }
        }
        keep(to: words.count) { new[$0 + shift] }
        return result
    }
}
