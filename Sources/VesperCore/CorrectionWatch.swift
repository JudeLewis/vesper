import Foundation

/// The Mac's watch over the last dictation (SPEC.md 4.2): the box it went into is read now and then,
/// and once more as the next dictation starts. A word put right that sounds like what was heard is
/// learnt by itself; any other fix is offered, once.
public struct CorrectionWatch: Sendable {
    /// When to read the box, in seconds after the dictation: often at first, as a message is soon sent.
    public static let looks: [Double] = [3, 6, 9, 12, 15, 18, 21, 24, 27, 30, 45, 60, 90, 120]
    /// When to offer fixes.
    public static let offersAt: Double = 30

    public let dictation: LastDictation
    private var last: [LastDictation.Change] = []
    private var learnt: [(heard: String, entry: WordEntry)] = []
    private var hasOffered = false

    public init(_ dictation: LastDictation) { self.dictation = dictation }

    /// What's changed in the box.
    public struct Reading: Sendable {
        /// Changed, and not where the cursor is.
        let done: [LastDictation.Change]
        let all: [LastDictation.Change]
        let fixes: [WordEntry]

        public var isEmpty: Bool { all.isEmpty && fixes.isEmpty }
    }

    /// `before` is the box's text up to the cursor, if the app says. Slow if the box is long.
    public func read(_ box: String, before: String?) -> Reading {
        // A long box is looked at only where the dictation is, so where the cursor is can't be told.
        let isLong = box.utf16.count > 2_000
        let part = isLong ? dictation.asItStands(in: box, oneIsEnough: true) ?? "" : box
        let all = dictation.changes(in: part)
        let done: [LastDictation.Change] = if isLong || before == nil {
            []
        } else {
            dictation.changes(in: part, skipping: before.flatMap(LastDictation.wordAtCursor))
        }
        return Reading(done: done, all: all, fixes: dictation.corrections(in: box))
    }

    /// The words to learn. The one the cursor is at may be half typed, so it waits until it's the same
    /// twice, or it's time for the last look (`finished`). If it was half typed even so, the whole word
    /// replaces it.
    public mutating func learn(_ reading: Reading, finished: Bool = false, _ known: DictionaryOffer.Known) -> [DictionaryOffer.Found] {
        let same = last
        last = reading.all
        return reading.all.filter { finished || reading.done.contains($0) || same.contains($0) }
            .compactMap { change in
                guard var found = DictionaryOffer.found(change, known), found.isLearnt, known.allows(found.entry, isLearnt: true) else { return nil }
                // Each once, or two fixes of the same word would take turns.
                guard !learnt.contains(where: { $0.entry == found.entry }) else { return nil }
                let heard = change.heard.lowercased()
                found.replacing = learnt.last { $0.heard == heard }?.entry
                learnt.append((heard, found.entry))
                return found
            }
    }

    /// The rest, to ask about.
    public mutating func offers(_ reading: Reading, never: [String] = []) -> [WordEntry] {
        let fixes = reading.fixes.filter { fix in
            !learnt.contains { $0.entry.written.lowercased() == fix.written.lowercased() } && !never.contains { $0.lowercased() == fix.written.lowercased() }
        }
        guard !hasOffered, !fixes.isEmpty else { return [] }
        hasOffered = true
        return fixes
    }
}

/// Fix last dictation (SPEC.md 4.2): the Mac's window, from the menu or Control-Command-E, where the
/// last dictation is put right in Vesper itself. It works in any app, as nothing has to be read back.
public enum FixLast {
    /// More changes than this is a rewrite, and nothing is learnt from it.
    public static let most = 4

    /// The words to learn from `fixed`, the dictation's words as put right in the window. Here every
    /// change is a fix, so a word that doesn't sound like what was heard is learnt too, if it's rare. But a
    /// common word put in place of another isn't ("Thursday" to "Friday"), as a fix for it would change every one.
    public static func learn(_ dictation: LastDictation, fixed: String, _ known: DictionaryOffer.Known) -> [DictionaryOffer.Found] {
        let changes = dictation.changes(in: fixed, whole: true)
        guard changes.count <= most else { return [] }
        var found: [DictionaryOffer.Found] = []
        for change in changes {
            guard let one = DictionaryOffer.found(change, known, sure: true), known.allows(one.entry, isLearnt: true),
                  !found.contains(where: { $0.entry == one.entry }) else { continue }
            found.append(DictionaryOffer.Found(entry: one.entry, isLearnt: true))
        }
        return found
    }

    /// What to put in the app in place of the dictation: the words as put right, with the spaces Vesper
    /// put around them. Nil if nothing was changed.
    public static func text(_ dictation: LastDictation, fixed: String) -> String? {
        let words = fixed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !words.isEmpty, words != dictation.words.trimmingCharacters(in: .whitespacesAndNewlines) else { return nil }
        let before = dictation.text.prefix { $0.isWhitespace }
        let after = dictation.text.reversed().prefix { $0.isWhitespace }.reversed()
        return String(before) + words + String(after)
    }

    /// What the pill says afterwards. `pasted` is false when the app's text box couldn't be changed, so
    /// the fixed text was copied instead.
    public static func message(learnt: [String], pasted: Bool) -> String {
        let quoted = learnt.prefix(2).map { "\u{201C}\($0)\u{201D}" }.joined(separator: " and ")
        let learnt = learnt.isEmpty ? "" : " Learnt \(quoted) for next time."
        return pasted ? "Fixed.\(learnt)" : "Copied the fixed text: select the old words and press \u{2318}V.\(learnt)"
    }
}
