import Foundation

/// Turns what the speech model wrote into the text that gets pasted.
public enum Tidy {
    /// Order matters: British spelling first, then the user's word list, so the
    /// user's own entries always have the last say.
    public static func finish(_ raw: String, words: [WordEntry], british: Bool) -> String {
        var text = started(raw)
        if british { text = BritishSpelling.apply(to: text) }
        text = WordList.apply(words, to: text)
        // After the word list, so an entry for the letters as heard ("a g p -> a GP") still works.
        return SpeltLetters.join(text)
    }

    /// Another language (SPEC.md 4.14): the text as the speech model wrote it, with its own
    /// punctuation and capitals, and only the steps that work in any language: spaces, a capital
    /// to start, the dictionary and snippets. Every other step knows only English.
    public static func anyLanguage(_ raw: String, words: [WordEntry], snippets: [Snippet], british: Bool) -> String {
        let text = WordList.apply(words, to: started(raw))
        // Spelt as the text is by now, as for English (`matching`), but by the dictionary alone.
        let spelt = snippets.map { snippet in
            var changed = snippet
            changed.trigger = WordList.apply(words, to: snippet.trigger)
            return changed
        }
        return Snippets.apply(spelt, to: text, british: british)
    }

    /// "Um" and words said twice taken out (Fillers and Repeats), for a speech model that keeps them.
    /// Only in English (SPEC.md 4.14): both know only English words, and other languages say some
    /// words twice on purpose (French "nous nous sommes vus").
    public static func withoutFillers(_ text: String, in language: DictationLanguage) -> String {
        language.isEnglish ? Repeats.remove(from: Fillers.remove(from: text)) : text
    }

    /// Single spaces, nothing for silence, and a capital to start.
    static func started(_ raw: String) -> String {
        let text = raw
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        // Silence sometimes comes back as a lone full stop.
        if text.allSatisfy({ $0.isPunctuation || $0.isWhitespace }) { return "" }

        // Dropping a filler at the start ("So, um, I...") can leave a small first
        // letter. Words with a capital inside (iPhone, eBay) are left alone.
        let firstWord = text.prefix(while: { !$0.isWhitespace })
        if let first = firstWord.first, first.isLowercase, !firstWord.contains(where: \.isUppercase) {
            return first.uppercased() + text.dropFirst()
        }
        return text
    }

    /// A space after each dictation, so the next one starts a new word
    /// instead of running on from the last ("Hello there.How are you?").
    /// Not after a line break, or when Return is pressed next.
    public static func forInsertion(_ text: String, pressEnter: Bool = false) -> String {
        if text.isEmpty || pressEnter || text.last?.isNewline == true { return text }
        return text + " "
    }

    /// On iPhone the keyboard can see the text before the cursor, so it also
    /// adds a space in front when the dictation would otherwise join the word
    /// or punctuation there. Not after an opening bracket, quote, @, # or /.
    public static func forInsertion(_ text: String, after before: String?, pressEnter: Bool = false) -> String {
        guard !text.isEmpty else { return "" }
        return spaceInFront(of: text, after: before) + forInsertion(text, pressEnter: pressEnter)
    }

    /// " " when `text` would otherwise join the word or punctuation just before the cursor.
    public static func spaceInFront(of text: String, after before: String?) -> String {
        let joins = before?.last.map { $0.isLetter || $0.isNumber || ".,!?;:%)]}\u{201D}\u{2019}\u{2026}".contains($0) } ?? false
        let startsOnNewLine = text.first?.isNewline == true
        return joins && !startsOnNewLine && !text.isEmpty ? " " : ""
    }
}

/// The last few dictations, newest first, so a missed paste is never lost.
public struct RecentList: Equatable, Sendable {
    public private(set) var items: [String]
    public let limit: Int

    public init(items: [String] = [], limit: Int = 20) {
        self.limit = limit
        self.items = Array(items.prefix(limit))
    }

    public mutating func add(_ text: String) {
        guard !text.isEmpty else { return }
        items.insert(text, at: 0)
        if items.count > limit { items.removeLast(items.count - limit) }
    }
}
