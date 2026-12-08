import Foundation

/// "Add “Siobhan” to your dictionary?" on the iPhone keyboard (SPEC.md 4.2): when a dictated word
/// is put right on the keys, or autocorrect changed a word and you changed it back. Only words the
/// keyboard doesn't know are offered, each once.
public struct DictionaryOffer: Sendable {
    /// How long a dictation goes on being watched.
    public static let watched: TimeInterval = 5 * 60
    private static let longest = 120

    /// What the keyboard knows already.
    public struct Known {
        let words: TypingWords
        let own: Set<String>
        let isReal: (String) -> Bool

        /// `own` is the dictionary so far; `isReal` asks the iPhone's own spelling checker.
        public init(words: TypingWords, own: [String], isReal: @escaping (String) -> Bool = { _ in false }) {
            self.words = words
            self.own = Set(own.map { $0.lowercased() })
            self.isReal = isReal
        }

        func has(_ word: String) -> Bool {
            let letters = word.lowercased().filter { $0 != "'" && $0 != "\u{2019}" }
            // The checker knows plenty of names, which are still worth adding.
            return words.contains(letters) || letters.hasSuffix("s") && words.contains(String(letters.dropLast()))
                || word == word.lowercased() && isReal(word)
        }

        func isName(_ word: String) -> Bool { words.written(word)?.first?.isUppercase == true && word.first?.isUppercase == true }
    }

    private var dictation: LastDictation?
    /// The text box as it last was, as it can be emptied by sending.
    private var box = ""
    private var offered: Set<String> = []

    public init() {}

    public var isWatching: Bool { dictation != nil }

    /// Vesper typed a dictation.
    public mutating func dictated(_ text: String, at now: Date) {
        let last = LastDictation(text: text, app: nil, at: now)
        dictation = (2...Self.longest).contains(LastDictation.tokens(last.words).count) ? last : nil
        box = ""
    }

    /// Nothing to watch any more: it was undone, say.
    public mutating func forget() {
        dictation = nil
        box = ""
    }

    /// The text box changed. True if it's been emptied, as by sending, so it's time to look.
    public mutating func changed(before: String?, after: String?, at now: Date) -> Bool {
        guard let dictation else { return false }
        if now.timeIntervalSince(dictation.at) > Self.watched {
            forget()
            return false
        }
        let text = (before ?? "") + (after ?? "")
        if text.isEmpty { return !box.isEmpty }
        box = text
        return false
    }

    /// The word to offer for what's been changed in the dictation, if there is one.
    public mutating func look(_ known: Known) -> WordEntry? {
        guard let dictation, !box.isEmpty, let found = dictation.corrections(in: box, oneIsEnough: true).lazy.compactMap({ Self.worthAdding($0, known) }).first else { return nil }
        return offer(found, known)
    }

    /// Autocorrect changed a typed word, and it was changed back or kept.
    public mutating func kept(_ word: String, _ known: Known) -> WordEntry? {
        guard word.count > 2, !known.has(word) else { return nil }
        return offer(WordEntry(heard: word, written: word), known)
    }

    private mutating func offer(_ entry: WordEntry, _ known: Known) -> WordEntry? {
        guard !known.own.contains(entry.written.lowercased()), offered.insert(entry.written.lowercased()).inserted else { return nil }
        return entry
    }

    /// As it should go in the dictionary, or nil if it's only a change of mind.
    static func worthAdding(_ entry: WordEntry, _ known: Known) -> WordEntry? {
        let heard = entry.heard.split(separator: " ").map(String.init), written = entry.written.split(separator: " ").map(String.init)
        guard written.allSatisfy({ $0.count > 1 && $0.allSatisfy { $0.isLetter || "'-\u{2019}".contains($0) } }) else { return nil }
        let heardIsWords = heard.allSatisfy(known.has)
        guard !written.allSatisfy(known.has) || (!heardIsWords && written.contains(where: known.isName)) else { return nil }
        // "Shove on" heard for Siobhan: changing those words every time would spoil real ones.
        return heardIsWords ? WordEntry(heard: entry.written, written: entry.written) : WordEntry(heard: entry.heard.lowercased(), written: entry.written)
    }
}
