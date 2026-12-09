import Foundation

/// One line of the word list: when `heard` turns up in a transcript, write `written`.
public struct WordEntry: Codable, Equatable, Sendable {
    public let heard: String
    public let written: String

    public init(heard: String, written: String) {
        self.heard = heard
        self.written = written
    }
}

extension WordEntry {
    /// From the word list screen's two boxes. "Write it as" empty with "When it
    /// hears" filled removes that word. Nil when there's nothing to save, or the
    /// entry wouldn't read back from words.txt (an arrow inside, or a # at the start).
    public static func fromForm(written: String, heard: String) -> WordEntry? {
        let written = written.trimmingCharacters(in: .whitespaces)
        let heard = heard.trimmingCharacters(in: .whitespaces)
        let entry = WordEntry(heard: heard.isEmpty ? written : heard, written: written)
        guard !entry.heard.isEmpty, !entry.heard.hasPrefix("#") else { return nil }
        guard !["->", "=>", "\u{2192}"].contains(where: { entry.heard.contains($0) || entry.written.contains($0) }) else { return nil }
        return entry
    }
}

extension WordEntry {
    /// A word or name selected in another app, to add from the Mac's menu (SPEC.md 4.2): without the
    /// spaces, quotes and punctuation around it. Nil for nothing, or for more than a name: over four
    /// words or 40 letters, or more than one line.
    public static func fromSelection(_ text: String) -> WordEntry? {
        let around = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "\"'\u{201C}\u{201D}\u{2018}\u{2019}()[]{}<>.,;:!?\u{2026}*_"))
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).contains(where: \.isNewline) else { return nil }
        let words = text.trimmingCharacters(in: around).split(whereSeparator: \.isWhitespace)
        let word = words.joined(separator: " ")
        guard !word.isEmpty, words.count <= 4, word.count <= 40, word.contains(where: \.isLetter) else { return nil }
        return fromForm(written: word, heard: "")
    }
}

/// What the Mac's menu offers for a selected word (SPEC.md 4.2).
public enum SelectedWord: Equatable, Sendable {
    case add(WordEntry)
    case known(String)

    /// Nil when nothing is selected, or it isn't a word or name.
    public init?(_ selection: String?, list: [WordEntry]) {
        guard let selection, let entry = WordEntry.fromSelection(selection) else { return nil }
        self = list.contains { $0.written == entry.written } ? .known(entry.written) : .add(entry)
    }

    public var title: String {
        switch self {
        case .add(let entry): "Add \u{201C}\(entry.written)\u{201D} to your dictionary"
        case .known(let word): "\u{201C}\(word)\u{201D} is in your dictionary"
        }
    }
}

/// The user's own word list, kept as a plain text file they edit in TextEdit.
///
/// Each line is either a word or name to always write exactly as typed
/// ("Clocked In"), or a fix in the form `heard -> written` ("wisper flow -> Wispr Flow").
/// Lines starting with # are notes.
public enum WordList {
    public static let template = """
        # Vesper word list
        #
        # One entry per line. There are two kinds:
        #
        #   Clocked In
        #       Always write it exactly like this (fixes the capitals).
        #
        #   wisper flow -> Wispr Flow
        #       When Vesper writes the left side, change it to the right side.
        #
        # Lines starting with # are notes and are ignored.
        # Changes work from your next dictation; no need to restart.

        """

    public static func parse(_ text: String) -> [WordEntry] {
        text.split(whereSeparator: \.isNewline).compactMap { rawLine in
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") { return nil }

            for arrow in ["->", "=>", "→"] {
                if let range = line.range(of: arrow) {
                    let heard = line[..<range.lowerBound].trimmingCharacters(in: .whitespaces)
                    let written = line[range.upperBound...].trimmingCharacters(in: .whitespaces)
                    guard !heard.isEmpty else { return nil }
                    return WordEntry(heard: heard, written: written)
                }
            }
            return WordEntry(heard: line, written: line)
        }
    }

    /// Writes entries back as the file's text, for the word list screens.
    public static func text(for entries: [WordEntry]) -> String {
        let header = """
            # Vesper word list. Edit it from the Vesper menu (Mac) or the Vesper app (iPhone).
            # Each line is a word to always write like this, or "heard -> written".

            """
        let lines = entries.map { $0.heard == $0.written ? $0.written : "\($0.heard) -> \($0.written)" }
        return header + lines.joined(separator: "\n") + (lines.isEmpty ? "" : "\n")
    }

    /// Applies every entry, longest first so "Clocked In app" wins over "Clocked In".
    /// Matching ignores capitals, only matches whole words, and lets a space in the
    /// list match a hyphen in the transcript ("clocked-in").
    public static func apply(_ entries: [WordEntry], to text: String) -> String {
        var result = text
        for entry in entries.sorted(by: { $0.heard.count > $1.heard.count }) {
            let words = entry.heard
                .split(whereSeparator: { $0 == " " || $0 == "-" })
                .map { NSRegularExpression.escapedPattern(for: String($0)) }
            guard !words.isEmpty else { continue }
            let pattern = "(?<![\\p{L}\\p{N}])" + words.joined(separator: "[\\s-]+") + "(?![\\p{L}\\p{N}])"
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { continue }
            for match in regex.matches(in: result, range: NSRange(result.startIndex..., in: result)).reversed() {
                guard let range = Range(match.range, in: result) else { continue }
                result.replaceSubrange(range, with: written(entry, over: range, in: result))
            }
        }
        return result
    }

    /// Exactly as it's listed, apart from the capital that starts a sentence, which a word in small
    /// letters ("payslip") keeps. Not one with its own capitals (iPhone), or an email or web address.
    private static func written(_ entry: WordEntry, over range: Range<String.Index>, in text: String) -> String {
        guard entry.written == entry.written.lowercased(), entry.written.allSatisfy({ $0.isLetter || " -'\u{2019}".contains($0) }), text[range].first?.isUppercase == true, text[range] != text[range].uppercased() else { return entry.written }
        let last = text[..<range.lowerBound].last { !$0.isWhitespace && !"\"(\u{201C}\u{2018}".contains($0) }
        guard last.map({ ".?!".contains($0) }) ?? true else { return entry.written }
        return entry.written.prefix(1).uppercased() + entry.written.dropFirst()
    }
}

extension WordList {
    /// Entries that leave their own text alone, so running the list twice changes nothing
    /// more: not "murmur -> Vesper app", which would make "Vesper app" "Vesper app app".
    public static func safeToRepeat(_ words: [WordEntry]) -> [WordEntry] {
        words.filter { !$0.written.isEmpty && apply([$0], to: $0.written) == $0.written }
    }
}
