import Foundation

/// Learning words from how a dictation is put right on the iPhone keyboard (SPEC.md 4.2): one that
/// sounds like what was heard goes in the dictionary by itself, and for others the keyboard asks.
/// Also a word autocorrect changed that was changed back. Each word comes up once.
public struct DictionaryOffer: Sendable {
    /// How long a dictation goes on being watched, and how many are.
    public static let watched: TimeInterval = 5 * 60
    private static let most = 5

    /// What the keyboard knows already.
    public struct Known {
        let words: TypingWords
        let own: Set<String>
        let never: Set<String>
        let isReal: (String) -> Bool

        /// `own` is the dictionary so far, `never` what's been taken out again, and `isReal` asks
        /// the device's own spelling checker.
        public init(words: TypingWords, own: [String], never: [String] = [], isReal: @escaping (String) -> Bool = { _ in false }) {
            self.words = words
            self.own = Set(own.map { $0.lowercased() })
            self.never = Set(never.map { $0.lowercased() })
            self.isReal = isReal
        }

        private func letters(_ word: String) -> String { word.lowercased().filter { $0 != "'" && $0 != "\u{2019}" } }

        func has(_ word: String) -> Bool {
            let letters = letters(word)
            // The checker knows plenty of names, which are still worth adding.
            return words.contains(letters) || letters.hasSuffix("s") && words.contains(String(letters.dropLast()))
                || word == word.lowercased() && isReal(word)
        }

        /// Not one that's been taken out, or that's there already, though that can be heard a new way.
        func allows(_ entry: WordEntry, isLearnt: Bool) -> Bool {
            let word = entry.written.lowercased()
            return !never.contains(word) && (!own.contains(word) || isLearnt && entry.heard != entry.written)
        }

        func isName(_ word: String) -> Bool { words.written(word)?.first?.isUppercase == true && word.first?.isUppercase == true }

        /// How alike a misheard word has to sound to be learnt by itself. Nil for words so common
        /// that the speech model knows them well: changing one is a change of mind.
        func likenessNeeded(for word: String) -> Double? {
            let letters = letters(word)
            // "Siobhan's" is as common as "Siobhan".
            let plain = !words.contains(letters) && letters.hasSuffix("s") ? String(letters.dropLast()) : letters
            let often = words.often(plain)
            // iPhone, WhatsApp, or a name: never an ordinary word.
            let isProper = words.written(plain).map { $0 != $0.lowercased() } ?? false
            if often <= 10 || isProper && often <= 100 { return SoundAlike.misheard }
            return isProper ? 0.85 : nil
        }
    }

    /// A word to add.
    public struct Found: Equatable, Sendable {
        public let entry: WordEntry
        /// It sounds like what was heard, so there's no need to ask.
        public let isLearnt: Bool
        /// Learnt a moment ago for the same word, which has been changed again since: a slip.
        public var replacing: WordEntry?
    }

    private var dictations: [LastDictation] = []
    /// The text box as it last was, as it can be emptied by sending.
    private var before = "", after = ""
    /// What's come up already: the words asked about, and the fixes learnt, with what was heard, as a
    /// word can be misheard another way.
    public private(set) var offered: Set<String>
    private var learnt: [String: WordEntry] = [:]

    /// `offered` is from the last time the keyboard was open.
    public init(offered: Set<String> = []) { self.offered = offered }

    public var isWatching: Bool { !dictations.isEmpty }

    /// Vesper typed a dictation.
    public mutating func dictated(_ text: String, at now: Date) {
        let last = LastDictation(text: text, app: nil, at: now)
        guard LastDictation.tokens(last.words).count > 1 else { return }
        dictations = Array((dictations + [last]).suffix(Self.most))
        learnt = [:]
    }

    /// The last dictation, if it's recent, for a keyboard that's just come up.
    public mutating func watchAgain(_ text: String, from date: Date, at now: Date) {
        guard dictations.isEmpty, (0...Self.watched).contains(now.timeIntervalSince(date)) else { return }
        dictated(text, at: date)
    }

    /// Nothing to watch any more: it was undone, say.
    public mutating func forget() {
        dictations = []
        before = ""
        after = ""
        learnt = [:]
    }

    /// The text box changed. True if it's been emptied, as by sending, so it's time to look.
    public mutating func changed(before: String?, after: String?, at now: Date) -> Bool {
        guard isWatching else { return false }
        dictations.removeAll { now.timeIntervalSince($0.at) > Self.watched }
        guard isWatching else {
            forget()
            return false
        }
        let (before, after) = (before ?? "", after ?? "")
        if before.isEmpty, after.isEmpty { return !self.before.isEmpty || !self.after.isEmpty }
        self.before = before
        self.after = after
        return false
    }

    /// The word to add for what's been changed, if there is one. Until it's `finished`, the word the
    /// cursor is at may be half typed, so it isn't looked at.
    public mutating func look(_ known: Known, finished: Bool = true) -> Found? {
        let box = before + after
        guard !box.isEmpty else { return nil }
        let typing = finished ? nil : LastDictation.wordAtCursor(before)
        for dictation in dictations.reversed() {
            let changes = dictation.changes(in: box, skipping: typing)
            // More than a couple that don't sound alike looks like rewriting.
            let rewritten = changes.count { $0.likeness < SoundAlike.misheard } > 2
            for change in changes {
                guard var found = Self.found(change, known), found.isLearnt || !rewritten, isNew(found.entry, known, learnt: found.isLearnt) else { continue }
                offered.insert(Self.name(found.entry, learnt: found.isLearnt))
                if found.isLearnt {
                    found.replacing = learnt.updateValue(found.entry, forKey: change.heard.lowercased())
                }
                return found
            }
        }
        return nil
    }

    /// Autocorrect changed a typed word, and it was changed back or kept.
    public mutating func kept(_ word: String, _ known: Known) -> WordEntry? {
        let entry = WordEntry(heard: word, written: word)
        guard word.count > 2, !known.has(word), isNew(entry, known) else { return nil }
        offered.insert(Self.name(entry, learnt: false))
        return entry
    }

    private func isNew(_ entry: WordEntry, _ known: Known, learnt: Bool = false) -> Bool {
        !offered.contains(Self.name(entry, learnt: learnt)) && known.allows(entry, isLearnt: learnt)
    }

    private static func name(_ entry: WordEntry, learnt: Bool) -> String {
        (learnt ? "\(entry.heard) -> \(entry.written)" : entry.written).lowercased()
    }

    /// As a change should go in the dictionary, or nil if it's only a change of mind.
    /// `sure` is for a dictation put right in the Mac's Fix last dictation window, where every change
    /// is a fix: a rare word ("vesper") put in place of another counts too, not only an unknown one, though
    /// not a common name ("Friday").
    public static func found(_ change: LastDictation.Change, _ known: Known, sure: Bool = false) -> Found? {
        let heard = change.heard.split(separator: " ").map(String.init), written = change.written.split(separator: " ").map(String.init)
        guard written.allSatisfy({ $0.count > 1 && $0.allSatisfy { $0.isLetter || "'-\u{2019}".contains($0) } }) else { return nil }
        let onlyCapitals = change.heard.lowercased() == change.written.lowercased()
        // "Shove on" heard for Siobhan: changing those words every time would spoil real ones.
        let heardIsWords = heard.allSatisfy(known.has)
        let entry = heardIsWords || onlyCapitals
            ? WordEntry(heard: change.written, written: change.written) : WordEntry(heard: change.heard.lowercased(), written: change.written)

        let needed = written.map { known.likenessNeeded(for: $0) }
        // The rarest word decides, as in "Wispr Flow"; the others come along with it.
        let least = needed.compactMap { $0 }.min()
        let isLongEnough = change.written.count { $0.isLetter } > 3
        if onlyCapitals {
            // "WhatsApp", or a rare name; not "The", which has only become the start of a sentence.
            guard written.count == 1, isLongEnough, least != nil, change.written != change.written.lowercased(), change.written != change.written.uppercased() else { return nil }
            return Found(entry: entry, isLearnt: true)
        }
        if let least, isLongEnough, change.likeness >= least { return Found(entry: entry, isLearnt: true) }
        guard !written.allSatisfy(known.has) || (!heardIsWords && written.contains(where: known.isName))
            || sure && least == SoundAlike.misheard && isLongEnough else { return nil }
        return Found(entry: entry, isLearnt: false)
    }
}
