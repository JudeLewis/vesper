import CoreGraphics
import Foundation

/// A word offered above the keys (SPEC.md 9.2).
public struct Suggestion: Equatable, Sendable, Identifiable {
    public enum Kind: Equatable, Sendable {
        /// What was typed, to keep it as it is.
        case asTyped
        /// What it will be changed to at the next space.
        case correction
        case word
    }

    public let text: String
    public let kind: Kind
    public var id: String { "\(kind) \(text)" }
}

/// What the app tells the keyboard about typing, in the files they share.
public struct KeyboardSettings: Codable, Equatable, Sendable {
    public var british: Bool
    public var autocorrect: Bool
    /// The user's word list, as each is written.
    public var words: [String]
    /// A light tap you can feel as each key is pressed: off unless turned on (11 Dec 2026), as
    /// on Apple's keyboard. Missing from files written before then.
    public var keyTaps: Bool?

    public init(british: Bool, autocorrect: Bool, words: [String], keyTaps: Bool = false) {
        self.british = british
        self.autocorrect = autocorrect
        self.words = words
        self.keyTaps = keyTaps
    }
}

/// Typing on the iPhone keyboard's keys (SPEC.md 9.2): what each key deletes and types, with
/// autocorrect and word suggestions. It remembers only the word being typed and the last
/// correction, in memory, never in a file.
public struct KeyTyping: Sendable {
    /// What there is to correct with, and what the text box allows.
    public struct Help {
        public var autocorrect: Autocorrect
        public var places: LetterPlaces
        /// Asks the iPhone's own spelling checker whether something is a real word.
        public var isReal: (String) -> Bool
        public var nextWords: NextWords?
        /// Which words follow which, for autocorrect to weigh the words before.
        public var wordsAfter: WordsAfter?
        /// Words that may be a contraction without its apostrophe ("ill", I'll).
        public var twins: Twins?
        /// Where the text box wants capitals.
        public var capitals: LetterKeys.Capitals

        public init(autocorrect: Autocorrect, places: LetterPlaces, isReal: @escaping (String) -> Bool = { _ in false },
                    nextWords: NextWords? = nil, wordsAfter: WordsAfter? = nil, twins: Twins? = nil, capitals: LetterKeys.Capitals = .sentences) {
            self.autocorrect = autocorrect
            self.places = places
            self.isReal = isReal
            self.nextWords = nextWords
            self.wordsAfter = wordsAfter
            self.twins = twins
            self.capitals = capitals
        }
    }

    /// Two spaces closer together than this make a full stop.
    public static let doubleSpace: TimeInterval = 0.7
    /// The marks that end a word, so it's corrected before them.
    static let endings: Set<String> = [" ", "\n", ".", ",", "?", "!", ":", ";", ")", "\""]
    /// The marks that go straight after a word, taking back the space added after a suggestion.
    static let closing: Set<String> = [".", ",", "?", "!", ":", ";", ")"]

    /// The letters typed since the last space or mark, and where each was touched.
    private var letters: [Character] = []
    private var points: [CGPoint?] = []
    /// Where each letter's finger really landed, before TouchHabit moved it.
    private var landings: [CGPoint?] = []
    /// The last correction, until something else is typed: delete puts back what was typed.
    private var corrected: (typed: String, became: String)?
    /// Words chosen as typed on the bar, so they aren't corrected again while the keyboard is open.
    private var kept: Set<String> = []
    /// The last of those, until it's been asked for: it may belong in the dictionary (SPEC.md 4.2).
    private var lastKept: String?
    /// A suggestion that was picked, with the space added after it by itself.
    private var spaceAdded: String?
    private var lastSpace: Date?
    /// The last swiped word, until something else is typed: all that was added for it, and what
    /// else it might have been. Delete takes it out whole.
    private var swiped: (lead: String, word: String, trail: String, others: [String])?

    /// A word typed on the keys that may be a contraction without its apostrophe ("its"), until
    /// the next word shows which: as it was typed, and the word before it (Twins.context).
    private var twin: (typed: String, before: String)?

    /// The last word ended, if it was typed right on the keys: a listed word, left as it was
    /// typed. Where its letters were touched teaches TouchHabit where this person's fingers land.
    private var settled: (word: String, landed: [CGPoint?])?

    /// The word just typed right, once, and where each letter's finger landed.
    public mutating func takeSettled() -> (word: String, landed: [CGPoint?])? {
        defer { settled = nil }
        return settled
    }

    private func isAfterSwipe(_ before: String?) -> Bool {
        swiped.map { before?.hasSuffix($0.lead + $0.word + $0.trail) == true } ?? false
    }

    public init() {}

    // MARK: The word being typed

    /// The word just before the cursor.
    static func word(before: String) -> String {
        String(before.reversed().prefix { $0.isLetter || $0 == "'" || $0 == "\u{2019}" }.reversed())
    }

    /// A word is partly typed on the keys.
    public var isMidWord: Bool { !letters.isEmpty }

    /// The text before the cursor with the letters typed on these keys that the text box hasn't
    /// shown yet: it can be a letter or two behind a quick typist. Keys reach the app in order,
    /// so a correction made now still deletes the right letters (SPEC.md 9.2).
    func caughtUp(_ before: String) -> String {
        let typed = String(letters)
        let shown = Self.word(before: before)
        guard shown.count < typed.count, typed.count - shown.count <= 2, typed.hasPrefix(shown) else { return before }
        // Nothing of it shown yet: only where a word can start.
        if shown.isEmpty, let last = before.last, !last.isWhitespace, !"\"\u{201C}\u{2018}([{".contains(last) { return before }
        return before + typed.dropFirst(shown.count)
    }

    /// The word so far, for smart keys. The text box can be a moment behind the keys.
    public func soFar(before: String?) -> String {
        let typed = String(letters)
        guard let before else { return typed }
        let word = Self.word(before: before)
        return word.hasSuffix(typed) ? word : typed
    }

    /// How likely each letter is next, for smart keys: from the word so far and the words before it.
    public func nextLetter(before: String?, words: TypingWords, wordsAfter: WordsAfter?) -> [Double] {
        let earlier = before.map { String($0.dropLast(Self.word(before: $0).count)) } ?? ""
        return words.nextLetter(after: soFar(before: before), following: wordsAfter?.chances(after: earlier))
    }

    /// The text or the cursor changed: forget the word being typed if it isn't there any more.
    public mutating func textChanged(before: String?) {
        guard !letters.isEmpty else { return }
        // An empty box, such as after sending a message, often says nil.
        let word = Self.word(before: before ?? "")
        // The text box can be a letter or two behind.
        let behind = (0...2).contains { $0 < letters.count && word.hasSuffix(String(letters.dropLast($0))) }
        if !behind { forget() }
    }

    /// Something else was typed, such as a dictation.
    public mutating func forget() {
        letters = []
        points = []
        landings = []
        corrected = nil
        spaceAdded = nil
        lastSpace = nil
        swiped = nil
        twin = nil
    }

    /// Whether a word stands by itself: not the middle of one, nor part of a web address or a hashtag.
    static func standsAlone(_ word: String, before: String, after: String?) -> Bool {
        if let next = after?.first, next.isLetter || next.isNumber { return false }
        guard let last = before.dropLast(word.count).last else { return true }
        return last.isWhitespace || "\"\u{201C}\u{2018}([{,;:!?\u{2014}".contains(last)
    }

    /// What was meant by the word before the cursor; nil if it shouldn't be changed or added to.
    /// Only a word typed entirely on these keys is ever corrected, so never a dictated one.
    private func reading(before: String, after: String?, help: Help) -> (word: String, reading: Autocorrect.Reading)? {
        let before = caughtUp(before)
        let word = Self.word(before: before)
        guard !word.isEmpty, Self.standsAlone(word, before: before, after: after) else { return nil }
        guard Array(word) == letters, !kept.contains(word.lowercased()) else { return (word, Autocorrect.Reading()) }
        // A capital that isn't the start of a sentence was put there by hand.
        let namelike = word.first?.isUppercase == true && !LetterKeys.wantsCapital(before: String(before.dropLast(word.count)), capitals: .sentences)
        let following = help.wordsAfter?.chances(after: String(before.dropLast(word.count)))
        return (word, help.autocorrect.reading(of: word, points: points, places: help.places, namelike: namelike, following: following, isReal: help.isReal))
    }

    // MARK: The keys

    /// A letter, as it should be typed. `point` is where it was touched, as moved for where this
    /// person's fingers land; `landed` where the finger really landed, if that's elsewhere.
    public mutating func letter(_ letter: String, at point: CGPoint?, landed: CGPoint? = nil) -> LiveEdit {
        corrected = nil
        spaceAdded = nil
        lastSpace = nil
        swiped = nil
        letters += Array(letter)
        points += [point]
        landings += [landed ?? point]
        // Longer than any word: not worth keeping.
        if letters.count > 30 { forget() }
        return LiveEdit(delete: 0, type: letter)
    }

    /// Space, return, or a mark. `help` is nil where the text box doesn't want corrections.
    public mutating func mark(_ mark: String, before: String?, after: String?, at now: Date, help: Help?) -> LiveEdit {
        let spaceWasAdded = spaceAdded.map { before?.hasSuffix($0) == true } ?? false
        let spaceBefore = lastSpace
        let pending = help.flatMap { help in
            // A single letter and a full stop may be "i.e." or initials.
            Self.endings.contains(mark) && !(mark == "." && letters.count == 1) ? before.flatMap { reading(before: $0, after: after, help: help) } : nil
        }
        settled = nil
        let onKeys = pending.map { Array($0.word) == letters && !kept.contains($0.word.lowercased()) } ?? false
        if let pending, pending.reading.correction == nil, onKeys, landings.count == letters.count,
           help?.autocorrect.words.contains(pending.word.lowercased()) == true {
            settled = (pending.word, landings)
        }
        // Before forget(): the letters the text box hasn't shown yet are put back from them.
        let caught = before.map(caughtUp)
        let waiting = twin
        forget()
        if mark == " " { lastSpace = now }

        // The space after a suggestion is already there.
        if spaceWasAdded, mark == " " { return LiveEdit(delete: 0, type: "") }
        if spaceWasAdded, Self.closing.contains(mark) { return LiveEdit(delete: 1, type: mark) }
        // Two quick spaces after a word: a full stop.
        if mark == " ", help != nil, let spaceBefore, now.timeIntervalSince(spaceBefore) < Self.doubleSpace,
           let before, before.hasSuffix(" "), let last = before.dropLast().last, last.isLetter || last.isNumber || ")\"'\u{201D}\u{2019}%".contains(last) {
            lastSpace = nil
            return LiveEdit(delete: 1, type: ". ")
        }
        guard let pending else { return LiveEdit(delete: 0, type: mark) }
        let became = pending.reading.correction
        var edit = LiveEdit(delete: 0, type: mark)
        if let became {
            corrected = (pending.word, became + mark)
            edit = Self.change(pending.word, to: became + mark)
        }
        guard onKeys, let twins = help?.twins, let caught else { return edit }
        // The word before may be a contraction: this one shows which ("its going": it's going).
        if let twinned = Self.twinned(waiting, before: caught.dropLast(pending.word.count), next: became ?? pending.word, twins: twins) {
            let typed = twinned.typed + pending.word, now = twinned.now + (became ?? pending.word) + mark
            corrected = (typed, now)
            edit = Self.change(typed, to: now)
        }
        // This one may be: wait for the next word, or decide now at a mark.
        if became == nil, let contraction = twins.contraction(of: pending.word) {
            let wordBefore = Twins.context(before: caught.dropLast(pending.word.count))
            if mark == " " {
                twin = (pending.word, wordBefore)
            } else if corrected == nil, twins.isMeant(pending.word, before: wordBefore, after: ".") {
                corrected = (pending.word, contraction + mark)
                edit = Self.change(pending.word, to: contraction + mark)
            }
        }
        return edit
    }

    /// A word left waiting as it may be a contraction ("its"), decided by the word after it: what's
    /// typed up to that word ("its ") and what it becomes ("it's "); nil to leave it.
    private static func twinned(_ waiting: (typed: String, before: String)?, before text: Substring, next: String,
                                twins: Twins?) -> (typed: String, now: String)? {
        guard let waiting, let twins, text.hasSuffix(waiting.typed + " "), let contraction = twins.contraction(of: waiting.typed),
              twins.isMeant(waiting.typed, before: waiting.before, after: Twins.context(after: next)) else { return nil }
        return (waiting.typed + " ", contraction + " ")
    }

    /// A swipe, and the words it might be, best first. It's typed with a space after it, and one
    /// in front if it needs one. A word half typed on the keys is finished first.
    public mutating func swipe(_ found: [String], before: String?, after: String?, at now: Date, help: Help?) -> LiveEdit {
        guard let word = found.first else { return LiveEdit(delete: 0, type: "") }
        let waiting = letters.isEmpty ? twin : nil
        var ended = letters.isEmpty ? LiveEdit(delete: 0, type: "") : mark(" ", before: before, after: after, at: now, help: help)
        forget()
        // A word typed before it that may be a contraction ("its" swiped "going": it's going).
        if let before, let twinned = Self.twinned(waiting, before: Substring(before), next: word, twins: help?.twins) {
            ended = Self.change(twinned.typed, to: twinned.now)
        }
        let lead = ended.type.hasSuffix(" ") ? "" : Tidy.spaceInFront(of: word, after: before)
        let trail = Self.space(before: after)
        swiped = (lead, word, trail, Array(found.dropFirst()))
        spaceAdded = trail.isEmpty ? nil : word + trail
        return LiveEdit(delete: ended.delete, type: ended.type + lead + word + trail)
    }

    /// Delete: one character, or straight after a correction, back to what was typed; straight
    /// after a swipe, the whole word.
    public mutating func delete(before: String?) -> LiveEdit {
        if let corrected, before?.hasSuffix(corrected.became) == true {
            forget()
            // Put back this once, and offered for the dictionary, but corrected again next time: the
            // delete may only have been for the space ("cant " to "can't ", then delete, then "?"),
            // and the word then stayed uncorrected until the keyboard was closed (17 Dec 2026).
            // A contraction decided by the word after it: the first of the two is the one offered.
            lastKept = corrected.typed.split(separator: " ").first.map(String.init) ?? corrected.typed
            return Self.change(corrected.became, to: corrected.typed)
        }
        if let swiped, isAfterSwipe(before) {
            forget()
            return LiveEdit(delete: (swiped.lead + swiped.word + swiped.trail).count, type: "")
        }
        corrected = nil
        spaceAdded = nil
        lastSpace = nil
        swiped = nil
        if !letters.isEmpty {
            letters.removeLast()
            points.removeLast()
            landings.removeLast()
        }
        return LiveEdit(delete: 1, type: "")
    }

    private mutating func keep(_ word: String) {
        kept.insert(word.lowercased())
        lastKept = word
    }

    /// A word that's just been put back or chosen as typed, once.
    public mutating func takeKept() -> String? {
        defer { lastKept = nil }
        return lastKept
    }

    // MARK: Suggestions

    /// Up to three words for the bar above the keys.
    public func suggestions(before: String?, after: String?, help: Help?) -> [Suggestion] {
        if let swiped, isAfterSwipe(before) { return swiped.others.prefix(3).map { Suggestion(text: $0, kind: .word) } }
        // An empty box says nil.
        if let help, Self.word(before: before ?? "").isEmpty { return next(before: before ?? "", after: after, help: help) }
        guard let help, let before, let (word, reading) = reading(before: before, after: after, help: help),
              TypingWords.letters(word) != nil, word.dropFirst().allSatisfy(\.isLowercase) else { return [] }
        let capital = word.first?.isUppercase == true
        let endings = help.autocorrect.endings(of: word).map { capital ? Autocorrect.capitalised($0) : $0 }
        // As on Apple's keyboard: what was typed, in quotes, on the left, and the likeliest word in
        // the middle, where the correction goes too.
        var list = [Suggestion(text: word, kind: .asTyped)]
        if let correction = reading.correction {
            list.append(Suggestion(text: correction, kind: .correction))
        } else if let contraction = help.twins?.contraction(of: word) {
            // Never changed by itself without the next word, but always there to tap.
            list.append(Suggestion(text: contraction, kind: .word))
        }
        // It's probably only the start of a word so far, so how it might end comes first.
        for other in endings + reading.others where list.count < 3 && other != word && !list.contains(where: { $0.text == other }) {
            list.append(Suggestion(text: other, kind: .word))
        }
        // Nothing else to offer: what was typed by itself would only be in the way.
        return list.count > 1 ? list : []
    }

    /// Between words, the likeliest next.
    private func next(before: String, after: String?, help: Help) -> [Suggestion] {
        if let after = after?.first, after.isLetter || after.isNumber { return [] }
        let found = help.nextWords?.words(after: before, british: help.autocorrect.british) ?? []
        let capital = LetterKeys.wantsCapital(before: before, capitals: help.capitals)
        return found.map { Suggestion(text: help.capitals == .all ? $0.uppercased() : capital ? Autocorrect.capitalised($0) : $0, kind: .word) }
    }

    /// A suggestion was tapped: it takes the word's place, with a space after it.
    public mutating func pick(_ suggestion: Suggestion, before: String?, after: String?, help: Help? = nil) -> LiveEdit {
        let before = before ?? ""
        if let old = swiped, isAfterSwipe(before) {
            forget()
            swiped = (old.lead, suggestion.text, old.trail, [old.word] + old.others.filter { $0 != suggestion.text })
            spaceAdded = old.trail.isEmpty ? nil : suggestion.text + old.trail
            return Self.change(old.word + old.trail, to: suggestion.text + old.trail)
        }
        let caught = caughtUp(before)
        let word = Self.word(before: caught)
        let waiting = twin
        forget()
        if suggestion.kind == .asTyped { keep(word) }
        let space = Self.space(before: after)
        spaceAdded = space.isEmpty ? nil : suggestion.text + space
        // A word before it that may be a contraction, as when the word's typed (mark).
        if let twinned = Self.twinned(waiting, before: caught.dropLast(word.count), next: suggestion.text, twins: help?.twins) {
            return Self.change(twinned.typed + word, to: twinned.now + suggestion.text + space)
        }
        return Self.change(word, to: suggestion.text + space)
    }

    /// The space after a swiped or picked word: none if one is there already, or a comma or full stop is.
    private static func space(before after: String?) -> String {
        guard let next = after?.first else { return " " }
        return next.isWhitespace || ".,!?;:)]}".contains(next) ? "" : " "
    }

    /// Only what's different is deleted and typed again.
    static func change(_ old: String, to new: String) -> LiveEdit {
        let same = zip(old, new).prefix { $0 == $1 }.count
        return LiveEdit(delete: old.count - same, type: String(new.dropFirst(same)))
    }
}

/// What's in one of the three places above the keys (SPEC.md 9.2).
public enum BarChoice: Equatable, Sendable {
    case word(Suggestion)
    /// Take the last dictation back out.
    case undo

    /// Always three, so words keep their places. Straight after a dictation, undo comes first.
    /// One word by itself goes in the middle.
    public static func places(_ suggestions: [Suggestion], canUndo: Bool) -> [BarChoice?] {
        var choices: [BarChoice?] = (canUndo ? [.undo] : []) + suggestions.prefix(canUndo ? 2 : 3).map { .word($0) }
        if choices.count == 1, !canUndo { choices.insert(nil, at: 0) }
        return choices + Array(repeating: nil, count: 3 - choices.count)
    }
}
