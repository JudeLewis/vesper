import Foundation
import NaturalLanguage

/// The languages you speak (SPEC.md 4.14), ticked once in Settings: each dictation finds which of
/// them each sentence is in, so nothing needs choosing before you talk. Never empty; English alone
/// to start with.
public struct SpokenLanguages: Hashable, Sendable {
    /// In Settings' order: English first, then the others by their names in English.
    public let list: [DictationLanguage]

    public init(_ languages: [DictationLanguage]) {
        let ticked = DictationLanguage.all.filter(languages.contains)
        list = ticked.isEmpty ? [.english] : ticked
    }

    /// As saved: two-letter codes with commas between ("en,fr,he"). A code no longer offered is
    /// left out; nothing at all is English alone.
    public init(saved: String?) {
        self.init((saved ?? "").split(separator: ",").compactMap { DictationLanguage(code: String($0)) })
    }

    public static let english = SpokenLanguages([.english])

    public var saved: String { list.map(\.id).joined(separator: ",") }

    /// The one language, when only one is ticked.
    public var only: DictationLanguage? { list.count == 1 ? list[0] : nil }

    public func contains(_ language: DictationLanguage) -> Bool { list.contains(language) }

    /// English is ticked, so the English extras work on English sentences.
    public var hasEnglish: Bool { contains(.english) }

    /// Hebrew alone: its own model hears everything, as there's nothing else to tell it from.
    public var hebrewOnly: Bool { only?.isHebrew == true }

    /// Hebrew with others: Ultra hears everything, and the sentences it couldn't make out go to
    /// Hebrew's own model (`LanguageMix.unsure`).
    public var hebrewToo: Bool { list.count > 1 && list.contains(where: \.isHebrew) }

    /// Bark 3.0 and Bark 3.0 Clean hear only English, so anything more needs Ultra, bar Hebrew alone.
    public var needsUltra: Bool { list.count > 1 || only?.needsUltra == true }

    /// Hebrew's model writes once you stop, so Type as I speak needs a Parakeet model.
    public var typesAsYouSpeak: Bool { !hebrewOnly }

    /// Apple's model tidies one of them (SPEC.md 4.11), so it's worth waking when listening starts.
    public var anyTidiedByAI: Bool { list.contains(where: \.isTidiedByAI) }

    /// The list with `language` ticked or not. The last one can't be unticked.
    public func with(_ language: DictationLanguage, on: Bool) -> SpokenLanguages {
        let changed = on ? list + [language] : list.filter { $0 != language }
        return changed.isEmpty ? self : SpokenLanguages(changed)
    }

    /// What tapping a language in Settings does: ticks it, or unticks it (never the last one).
    /// Tapping the other English while English is ticked only switches between UK and US (SPEC.md 4.1).
    public func choosing(_ choice: String, british: Bool) -> (languages: SpokenLanguages, british: Bool) {
        let (language, variant) = DictationLanguage.chosen(choice)
        if language.isEnglish, let variant, contains(.english), variant != british { return (self, variant) }
        return (with(language, on: !contains(language)), variant ?? british)
    }

    /// What Settings' Language line says: "English (UK)", or the names ("English (UK), Français").
    public func title(british: Bool) -> String {
        list.map { $0.title(british: british) }.joined(separator: ", ")
    }
}

/// Which language each sentence of a dictation is in, among the languages you speak (SPEC.md 4.14).
public enum LanguageMix {
    /// Sentences next to each other in one language, and that language.
    public struct Part: Equatable, Sendable {
        public var language: DictationLanguage
        public var text: String

        public init(_ language: DictationLanguage, _ text: String) {
            self.language = language
            self.text = text
        }
    }

    /// Fewer words than this and a sentence ("Thanks.", "OK, see you") takes its neighbours'
    /// language, as Apple's language check gets one in a hundred that short wrong (21 Dec 2026),
    /// unless the check is at least `sureOfShort` sure: then it was wrong about one in 300 times
    /// (4,000 sentences a language from Tatoeba), and sure of 19 in 20.
    static let fewestWords = 4
    static let sureOfShort = 0.9

    /// The text in parts, one for each run of sentences in the same language. One language
    /// ticked gives one part. `last` is the language of the last dictation, for a dictation too
    /// short to tell.
    public static func parts(of text: String, among languages: SpokenLanguages, last: DictationLanguage? = nil) -> [Part] {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        if let only = languages.only { return [Part(only, trimmed)] }
        let sentences = Self.sentences(trimmed)
        var found = sentences.map { language(of: $0, among: languages) }
        // A short sentence goes with the one before it, or else the one after.
        for index in found.indices where found[index] == nil {
            found[index] = found[..<index].last { $0 != nil } ?? found[(index + 1)...].first { $0 != nil } ?? nil
        }
        let fallback = guess(trimmed, among: languages, last: last)
        var parts: [Part] = []
        for (sentence, language) in zip(sentences, found) {
            let language = language ?? fallback
            if parts.last?.language == language {
                parts[parts.count - 1].text += " " + sentence
            } else {
                parts.append(Part(language, sentence))
            }
        }
        return parts
    }

    /// The language of most of the text: the first part's if they're even.
    public static func main(of parts: [Part]) -> DictationLanguage? {
        let words = Dictionary(parts.map { ($0.language, $0.text.split(separator: " ").count) }, uniquingKeysWith: +)
        return parts.map(\.language).max { (words[$0] ?? 0) < (words[$1] ?? 0) }
    }

    /// The sentences: after a full stop, question or exclamation mark (or three dots) and a space,
    /// or at a line break. A short "sentence" a wrong split makes ("Mr.") only takes its neighbours'
    /// language, so no harm comes of it.
    static func sentences(_ text: String) -> [String] {
        var result: [String] = []
        var current = ""
        let characters = Array(text)
        for (index, character) in characters.enumerated() {
            if character.isNewline {
                if !current.trimmingCharacters(in: .whitespaces).isEmpty { result.append(current.trimmingCharacters(in: .whitespaces)) }
                current = ""
                continue
            }
            current.append(character)
            let ends = ".?!\u{2026}".contains(character)
            let next = index + 1 < characters.count ? characters[index + 1] : nil
            if ends, next == nil || next!.isWhitespace {
                result.append(current.trimmingCharacters(in: .whitespaces))
                current = ""
            }
        }
        if !current.trimmingCharacters(in: .whitespaces).isEmpty { result.append(current.trimmingCharacters(in: .whitespaces)) }
        return result
    }

    /// The sentence's language among those ticked, or nil if it's too short to tell. Hebrew is
    /// known by its letters, as it only ever comes from Hebrew's own model.
    static func language(of sentence: String, among languages: SpokenLanguages) -> DictationLanguage? {
        if languages.contains(.hebrew), sentence.unicodeScalars.contains(where: isHebrewLetter) { return .hebrew }
        let others = languages.list.filter { !$0.isHebrew }
        if others.count == 1, !sentence.unicodeScalars.contains(where: isHebrewLetter) { return words(in: sentence) > 0 ? others[0] : nil }
        guard words(in: sentence) >= fewestWords else { return recognised(sentence, among: others, atLeast: sureOfShort) }
        return recognised(sentence, among: others)
    }

    /// A dictation with no sentence long enough to tell: Apple's check if it's fairly sure, or else
    /// the language of the last dictation, or the first ticked.
    static func guess(_ text: String, among languages: SpokenLanguages, last: DictationLanguage?) -> DictationLanguage {
        if languages.contains(.hebrew), text.unicodeScalars.contains(where: isHebrewLetter) { return .hebrew }
        let others = languages.list.filter { !$0.isHebrew }
        if others.count == 1 { return others[0] }
        if let sure = recognised(text, among: others, atLeast: 0.8) { return sure }
        if let last, languages.contains(last), !last.isHebrew { return last }
        return others.first ?? languages.list[0]
    }

    /// Languages Apple's check can't name: told to choose between English and Estonian, it said
    /// English, 99.99% sure, for an Estonian sentence (and the same for these others, 21 Dec 2026).
    static let unnamed: Set<String> = ["et", "lv", "lt", "mt", "sl"]
    /// A language it can name wins when it's its first choice of all it knows, or close behind.
    static let closeBehind = 0.2

    /// Apple's language check (NaturalLanguage, on the device), told to choose among `candidates`.
    /// With one it can't name among them, it chooses freely instead, and a sentence it gives to
    /// none of the others goes to the one it can't name.
    static func recognised(_ text: String, among candidates: [DictationLanguage], atLeast least: Double = 0) -> DictationLanguage? {
        guard !candidates.isEmpty else { return nil }
        let recogniser = NLLanguageRecognizer()
        let named = candidates.filter { !unnamed.contains($0.id) }
        guard named.count < candidates.count else {
            recogniser.languageConstraints = candidates.map { NLLanguage(rawValue: $0.id) }
            recogniser.processString(text)
            guard let best = recogniser.languageHypotheses(withMaximum: candidates.count).max(by: { $0.value < $1.value }),
                  best.value >= least else { return nil }
            return candidates.first { $0.id == best.key.rawValue }
        }
        recogniser.processString(text)
        let hypotheses = recogniser.languageHypotheses(withMaximum: 10)
        let top = hypotheses.max { $0.value < $1.value }
        let likeliest = named.map { ($0, hypotheses[NLLanguage(rawValue: $0.id)] ?? 0) }.max { $0.1 < $1.1 }
        if let (language, chance) = likeliest, chance >= least,
           top?.key.rawValue == language.id || chance >= closeBehind {
            return language
        }
        // A short one only goes by itself if it's sure; otherwise its neighbours decide.
        guard least == 0, !text.isEmpty else { return nil }
        return candidates.first { unnamed.contains($0.id) }
    }

    public static func words(in text: String) -> Int {
        text.split(whereSeparator: \.isWhitespace).filter { $0.contains(where: \.isLetter) }.count
    }

    static func isHebrewLetter(_ scalar: Unicode.Scalar) -> Bool { (0x05D0...0x05EA).contains(scalar.value) }

    // MARK: Hebrew among other languages

    /// A sentence Ultra wasn't sure of, on average, is in a language it doesn't know: on 127
    /// Hebrew sentences from public recordings its words averaged 0.30 to 0.72, against 0.84 and
    /// up for 279 of 280 English and French ones (21 Dec 2026).
    static let unsureBelow: Float = 0.75
    /// A word below this counts as a guess.
    static let guessBelow: Float = 0.7
    /// Or if this share of its words were guesses: half or more in every Hebrew sentence measured,
    /// and over 0.4 in only 1 of the 280 English and French ones (two words, "see example.").
    static let guessesOver = 0.4

    /// The runs of sentences (as ranges of `words`) Ultra wasn't sure of, which go to Hebrew's
    /// model when Hebrew is ticked with other languages. An English or French sentence sent there
    /// by mistake comes back as said, as Hebrew's model writes English in English. Speech Ultra
    /// wrote nothing for (`withUnheard`) is a run of its own, or part of the unsure run beside it.
    public static func unsure(_ words: [HeardWord]) -> [Range<Int>] {
        var runs: [Range<Int>] = []
        var start = 0
        func close(_ end: Int) {
            guard end > start else { return }
            let sentence = words[start..<end]
            let confidences = sentence.compactMap(\.confidence)
            if !confidences.isEmpty {
                let mean = confidences.reduce(0, +) / Float(confidences.count)
                let guesses = Double(confidences.filter { $0 < guessBelow }.count) / Double(confidences.count)
                if mean < unsureBelow || guesses > guessesOver {
                    if let last = runs.last, last.upperBound == start { runs[runs.count - 1] = last.lowerBound..<end } else { runs.append(start..<end) }
                }
            }
            start = end
        }
        for (index, word) in words.enumerated() {
            if word.isUnheard { close(index) }
            if word.isUnheard || word.text.last.map({ ".?!\u{2026}".contains($0) }) == true { close(index + 1) }
        }
        close(words.count)
        return runs
    }

    /// Speech this long or more, with no word written over it, is heard again by Hebrew's model.
    /// Ultra writes nothing at all for Hebrew said soon after English: on a public recording of an
    /// English sentence, half a second's pause, then a Hebrew one, it wrote only the English
    /// (21 Dec 2026). With two seconds' pause it wrote the Hebrew as guesses.
    static let unheardFor = 0.6
    /// How loud speech is, against the words' usual loudness, to count.
    static let unheardLoudness: Float = 0.25
    /// Quieter than this is never speech, however quiet the words were (about -54 dB).
    static let unheardFloor: Float = 0.002
    static let unheardFrame = 0.03

    /// `words`, with a stand-in for each stretch of speech Ultra wrote nothing for: no text,
    /// spanning the speech, with a confidence of 0, so `unsure` sends it to Hebrew's model.
    public static func withUnheard(_ words: [HeardWord], in samples: [Float], sampleRate: Double) -> [HeardWord] {
        guard sampleRate > 0, !samples.isEmpty else { return words }
        let size = max(1, Int(unheardFrame * sampleRate))
        let frames = stride(from: 0, to: samples.count, by: size).map { from in
            let frame = samples[from..<min(samples.count, from + size)]
            return (frame.reduce(Float(0)) { $0 + $1 * $1 } / Float(frame.count)).squareRoot()
        }
        let seconds = Double(size) / sampleRate
        func time(_ frame: Int) -> Double { (Double(frame) + 0.5) * seconds }
        // The words' usual loudness, or the loud part of the recording if Ultra wrote nothing.
        // Compared one by one: a word whose times are the wrong way round would stop a range.
        let inWords = frames.indices.filter { frame in words.contains { $0.start <= time(frame) && time(frame) <= $0.end } }.map { frames[$0] }.sorted()
        let all = frames.sorted()
        let usual = inWords.isEmpty ? all[Int(Double(all.count - 1) * 0.9)] : inWords[inWords.count / 2]
        let loud = max(unheardFloor, usual * unheardLoudness)
        let length = Double(samples.count) / sampleRate
        var result: [HeardWord] = []
        for index in 0...words.count {
            // The stretch between two words, a little in from each, as their times are rough.
            let from = index > 0 ? words[index - 1].end + 0.1 : 0
            let to = index < words.count ? words[index].start - 0.1 : length
            let voiced = frames.indices.filter { frames[$0] >= loud && (from...max(from, to)) ~= time($0) }
            if let first = voiced.first, let last = voiced.last, Double(voiced.count) * seconds >= unheardFor {
                let start = max(from, Double(first) * seconds - 0.15), end = min(max(from, to), Double(last + 1) * seconds + 0.15)
                result.append(HeardWord("", start: start, end: max(start, end), confidence: 0))
            }
            if index < words.count { result.append(words[index]) }
        }
        return result
    }

    /// Where to cut the recording for a run of `words`: from halfway between the word before and
    /// the run's first word, to halfway between its last word and the next, so none of the
    /// neighbours' words are heard again.
    public static func span(of run: Range<Int>, in words: [HeardWord], length: Double) -> ClosedRange<Double> {
        let start = run.lowerBound > 0 ? (words[run.lowerBound - 1].end + words[run.lowerBound].start) / 2 : 0
        let end = run.upperBound < words.count ? (words[run.upperBound - 1].end + words[run.upperBound].start) / 2 : length
        return max(0, start)...max(max(0, start), min(length, end))
    }

    /// The text with each unsure run's words swapped for what Hebrew's model heard there
    /// (`heard[i]` for `runs[i]`); an empty answer keeps the words Ultra wrote. Where Ultra wrote
    /// nothing, only Hebrew is taken: anything else there was most likely another voice or noise.
    public static func text(of words: [HeardWord], replacing runs: [Range<Int>], with heard: [String]) -> String {
        var pieces: [String] = []
        var at = 0
        for (run, hebrew) in zip(runs, heard) {
            pieces += words[at..<run.lowerBound].map(\.text)
            let answer = hebrew.trimmingCharacters(in: .whitespacesAndNewlines)
            let unheardOnly = words[run].allSatisfy(\.isUnheard)
            let taken = !answer.isEmpty && (!unheardOnly || isMostlyHebrew(answer))
            // Hebrew's model often leaves off the last full stop, which would join its sentence to
            // the next one, in another language.
            let ended = answer.last.map { ".?!\u{2026}:;".contains($0) } ?? true
            pieces += taken ? [ended ? answer : answer + "."] : words[run].map(\.text)
            at = run.upperBound
        }
        pieces += words[at...].map(\.text)
        return pieces.filter { !$0.isEmpty }.joined(separator: " ")
    }

    /// Half or more of its letters are Hebrew.
    static func isMostlyHebrew(_ text: String) -> Bool {
        let letters = text.unicodeScalars.filter { CharacterSet.letters.contains($0) }
        return !letters.isEmpty && letters.filter(isHebrewLetter).count * 2 >= letters.count
    }

    /// Words to show while you talk, with Hebrew ticked among others: the sentences Ultra wasn't
    /// sure of are left out, as Hebrew's model writes them once you stop (SPEC.md 2.9).
    public static func sure(_ words: [HeardWord]) -> [HeardWord] {
        let runs = unsure(words)
        return words.indices.filter { index in !runs.contains { $0.contains(index) } }.map { words[$0] }
    }
}

extension HeardWord {
    /// A stand-in for speech the speech model wrote nothing for (`LanguageMix.withUnheard`).
    var isUnheard: Bool { text.isEmpty }
}
