import Foundation

/// Words that are also a contraction typed without its apostrophe: "ill" and I'll, "its" and it's
/// (SPEC.md 9.2). From iPhone/Keyboard/twins.txt, made by scripts/make-twins.py: how often each is
/// meant beside the words around it. The keyboard changes one only once the next word makes it clear.
public struct Twins: Sendable {
    struct Counts: Sendable {
        var plain: Double
        var meant: Double
        var all: Double { plain + meant }
    }

    /// How each contraction is written, by the word typed.
    private let written: [String: String]
    /// How often the plain word and the contraction: in all ("= ill"), after a word ("< ill feel"),
    /// before one ("> ill be") and between two ("~ ill ^ be").
    private let counts: [String: Counts]

    /// How much likelier the contraction must be.
    static let sure = 40.0
    /// Fewer times than this and the words either side say nothing.
    static let least = 10.0

    public init(_ data: Data) {
        var written: [String: String] = [:], counts: [String: Counts] = [:]
        for line in String(decoding: data, as: UTF8.self).split(separator: "\n") {
            let parts = line.split(separator: " ").map(String.init)
            guard parts.count >= 5, let plain = Double(parts[parts.count - 2]), let meant = Double(parts[parts.count - 1]) else { continue }
            if parts[0] == "=" {
                written[parts[1]] = parts[2]
                counts["= " + parts[1]] = Counts(plain: plain, meant: meant)
            } else {
                counts[parts.dropLast(2).joined(separator: " ")] = Counts(plain: plain, meant: meant)
            }
        }
        self.written = written
        self.counts = counts
    }

    /// The contraction a word may be, written as it should be ("its": it's, "Ill": I'll); nil if none.
    public func contraction(of word: String) -> String? {
        guard let contraction = written[word.lowercased()] else { return nil }
        return word.first?.isUppercase == true ? Autocorrect.capitalised(contraction) : contraction
    }

    /// Whether the contraction is meant, from the word before ("^" a sentence's start, "," a comma)
    /// and the word after ("." a mark).
    public func isMeant(_ word: String, before: String, after: String) -> Bool {
        let key = word.lowercased()
        guard let all = counts["= " + key], all.plain > 0 else { return false }
        if let both = counts["~ \(key) \(before) \(after)"], both.all >= Self.least {
            return both.meant >= Self.least && both.meant >= Self.sure * both.plain
        }
        let first = counts["< \(key) \(before)"] ?? Counts(plain: 0, meant: 0)
        let second = counts["> \(key) \(after)"] ?? Counts(plain: 0, meant: 0)
        guard first.all >= Self.least || second.all >= Self.least else { return false }
        let odds = (first.meant + 1) / (first.plain + 1) * (second.meant + 1) / (second.plain + 1) / (all.meant / all.plain)
        return odds >= Self.sure
    }

    /// The word before, as the counts have it: "^" at a sentence's start, "," after a comma.
    static func context(before text: Substring) -> String {
        let trimmed = text.reversed().drop { $0 == " " }
        guard let last = trimmed.first else { return "^" }
        if ",;:".contains(last) { return "," }
        guard last.isLetter else { return "^" }
        let word = String(trimmed.prefix { $0.isLetter || $0 == "'" || $0 == "\u{2019}" }.reversed())
        return word.lowercased().replacing("\u{2019}", with: "'")
    }

    /// The word after, as the counts have it: "." for a mark.
    static func context(after word: String) -> String {
        word.first?.isLetter == true ? word.lowercased().replacing("\u{2019}", with: "'") : "."
    }
}
