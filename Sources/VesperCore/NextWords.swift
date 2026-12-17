import Foundation

/// The words the iPhone keyboard offers next (SPEC.md 9.2), from iPhone/Keyboard/next-words.txt
/// (made by scripts/make-next-words.py). The same for everyone: nothing is learnt from what's typed.
public struct NextWords: Sendable {
    /// Sorted lines: the word or two before, a tab, and the likeliest words next. Read where it
    /// lies, so it takes next to no memory or time to open.
    private let file: Data

    public init(_ file: Data) {
        self.file = file
    }

    /// The likeliest words after `before`, the text up to the cursor; none partway through a word.
    public func words(after before: String, british: Bool, limit: Int = 3) -> [String] {
        var found: [String] = []
        for context in Self.contexts(before) {
            for word in line(for: context) {
                let spelt = british ? BritishSpelling.word(word) : word
                if !found.contains(spelt) { found.append(spelt) }
                if found.count == limit { return found }
            }
        }
        return found
    }

    /// The likeliest words after the word or two before `before`, in lower case and either
    /// spelling; never the ones for any word at all.
    func likely(after before: String) -> Set<String> {
        var found: Set<String> = []
        for context in Self.contexts(before) where context != "*" {
            for word in line(for: context) {
                found.insert(word.lowercased())
                found.insert(BritishSpelling.word(word).lowercased())
            }
        }
        return found
    }

    /// What to look up, best first: the last two words, the last one, then any word.
    static func contexts(_ before: String) -> [String] {
        let text = Array(before.suffix(120).replacing("\u{2019}", with: "'"))
        guard let last = text.lastIndex(where: { !$0.isWhitespace }) else { return ["^"] }
        guard last < text.count - 1 else { return [] }
        if text[(last + 1)...].contains(where: \.isNewline) || ".?!\u{2026}".contains(text[last]) { return ["^"] }
        if text[last] == "," { return [",", "*"] }
        if text[last].isNumber { return ["#"] }
        guard let (word, start) = word(in: text, endingAt: last) else { return ["*"] }
        guard let earlier = text[..<start].lastIndex(where: { !$0.isWhitespace }) else { return ["^ " + word, word, "*"] }
        if text[(earlier + 1)..<start].contains(where: \.isNewline) || ".?!\u{2026}".contains(text[earlier]) { return ["^ " + word, word, "*"] }
        if earlier == start - 1 { return ["*"] }
        guard let (first, _) = Self.word(in: text, endingAt: earlier) else { return [word, "*"] }
        return [first + " " + word, word, "*"]
    }

    private static func word(in text: [Character], endingAt end: Int) -> (String, start: Int)? {
        var start = end + 1
        while start > 0, text[start - 1].isLetter || text[start - 1] == "'" { start -= 1 }
        guard start <= end else { return nil }
        return (String(text[start...end]).lowercased(), start)
    }

    /// The words on a line, found by halves.
    private func line(for context: String) -> [String] {
        let key = Array((context + "\t").utf8)
        return file.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) -> [String] in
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
                    return String(decoding: bytes[(start + place)..<end], as: UTF8.self).split(separator: " ").map(String.init)
                }
                // The tab after a word sorts before any letter, so "i" comes before "i am".
                if start + place < end, bytes[start + place] > key[place] { high = start } else { low = end + 1 }
            }
            return []
        }
    }
}
