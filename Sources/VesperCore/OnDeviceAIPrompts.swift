import Foundation

// What Vesper asks Apple's on-device AI model (Apple Intelligence), and the
// checks on what comes back. The model itself is called from the Mac app.

/// Command Mode (SPEC.md 2.7): rewrite the selected text as asked, or write
/// something new when nothing is selected.
public enum CommandMode {
    public static func instructions(british: Bool) -> String {
        """
        You edit or write text for the user, as they ask. Reply with only the finished text: \
        no introduction, no quotation marks around it, no notes.\(british ? " Use British English spelling." : " Use American English spelling.") \
        Keep names, numbers and facts as they are unless asked to change them. Keep it short and plain \
        unless asked otherwise. Never use placeholders such as [Name]; leave them out.
        """
    }

    /// The reply, ready to paste: extras taken off, British spelling and the
    /// word list, and a space after it when it's new text at the cursor (so the
    /// next dictation doesn't run on). Empty if there's nothing left.
    public static func finish(reply: String, words: [WordEntry], british: Bool, replacingSelection: Bool) -> String {
        var text = clean(reply)
        if british { text = BritishSpelling.apply(to: text) }
        text = WordList.apply(words, to: text)
        return replacingSelection ? text : Tidy.forInsertion(text)
    }

    public static func prompt(instruction: String, selection: String?) -> String {
        guard let selection, !selection.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return "Write this: \(instruction)"
        }
        return "Instruction: \(instruction)\n\nText:\n\(selection)"
    }

    /// Takes off what small models sometimes add anyway: a "Here is..." line,
    /// or quotation marks or code fences around the whole reply.
    public static func clean(_ reply: String) -> String {
        var text = reply.trimmingCharacters(in: .whitespacesAndNewlines)
        if let firstBreak = text.firstIndex(of: "\n") {
            let firstLine = text[..<firstBreak].lowercased()
            if (firstLine.hasPrefix("here is") || firstLine.hasPrefix("here's") || firstLine.hasPrefix("sure")), firstLine.hasSuffix(":") {
                text = String(text[firstBreak...]).trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }
        if text.hasPrefix("```"), text.hasSuffix("```"), text.count >= 6 {
            text = String(text.dropFirst(3).dropLast(3))
            if let firstBreak = text.firstIndex(of: "\n"), !text[..<firstBreak].contains(" ") {
                text = String(text[text.index(after: firstBreak)...])
            }
            text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        for (open, close) in [("\"", "\""), ("\u{201C}", "\u{201D}")] where text.hasPrefix(open) && text.hasSuffix(close) && text.count >= 2 {
            let inner = text.dropFirst().dropLast()
            if !inner.contains(open) && !inner.contains(close) { text = String(inner) }
        }
        return withoutPlaceholderLines(text)
    }

    /// Short lines like "Dear [Name]," or "[Your Name]" go, however the model
    /// was told: there's no one to fill them in.
    static func withoutPlaceholderLines(_ text: String) -> String {
        let lines = text.components(separatedBy: "\n").filter { line in
            !(line.count <= 30 && line.range(of: "\\[[^\\]]+\\]", options: .regularExpression) != nil)
        }
        var result: [String] = []
        for line in lines where !(line.trimmingCharacters(in: .whitespaces).isEmpty && (result.last?.trimmingCharacters(in: .whitespaces).isEmpty ?? true)) {
            result.append(line)
        }
        return result.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// Fixing self-corrections (SPEC.md 4.8): "Monday, no wait, I mean Tuesday" to "Tuesday".
public enum SelfCorrection {
    public static let instructions = """
        You clean up dictated text. If the speaker corrects themselves, remove the mistake and the \
        correction words, keeping only what they finally meant. "Actually" or "sorry" used for emphasis or \
        politeness is not a correction. Otherwise return the text unchanged. \
        Reply with only the text.
        Examples:
        Input: Call me at five, sorry, six o'clock.
        Output: Call me at six o'clock.
        Input: The meeting is in London, no, Manchester.
        Output: The meeting is in Manchester.
        Input: Put the box on the left side, no, scratch that, on the right side of the door.
        Output: Put the box on the right side of the door.
        Input: I'll bring the cake.
        Output: I'll bring the cake.
        Input: I actually really enjoyed the film, sorry it took me so long to say.
        Output: I actually really enjoyed the film, sorry it took me so long to say.
        """

    /// The same for another language Apple's model knows (SPEC.md 4.14), with its own examples.
    public static func instructions(for language: DictationLanguage) -> String {
        guard !language.isEnglish, let words = LanguageWords.of(language), !words.fixExamples.isEmpty else { return instructions }
        let name = language.inEnglish
        return """
            You clean up dictated text in \(name). If the speaker corrects themselves, remove the mistake and the \
            correction words, keeping only what they finally meant. A word like sorry used for politeness is not a \
            correction. Otherwise return the text unchanged. Never translate. Reply with only the text.
            Examples:
            \(words.fixExamples.map { "Input: \($0.said)\nOutput: \($0.fixed)" }.joined(separator: "\n"))
            """
    }

    /// Words people use to correct themselves. The model is only asked when
    /// one of these is in the text, so most dictations aren't slowed down.
    static let cues = ["no wait", "wait no", "i mean", "sorry", "actually", "scratch that",
                       "or rather", "rather", "correction", "let me rephrase", "no no", "no,"]

    /// The correction words of a language: English's, or another's (`LanguageWords.cues`).
    static func cues(in language: DictationLanguage) -> [String] {
        language.isEnglish ? cues : LanguageWords.of(language)?.cues ?? []
    }

    public static func mightCorrect(_ text: String, in language: DictationLanguage = .english) -> Bool {
        let plain = " " + text.lowercased().replacingOccurrences(of: "\u{2019}", with: "'") + " "
        return cues(in: language).contains { cue in
            cue.hasSuffix(",") ? plain.contains(" " + cue) : plain.range(of: "(?<![\\p{L}])" + cue + "(?![\\p{L}])", options: .regularExpression) != nil
        }
    }

    public static func prompt(_ text: String) -> String {
        "Input: \(text)\nOutput:"
    }

    /// Only a fix that takes words out is used, and only a careful one:
    /// - its words appear in what was said, in the same order, and it isn't longer;
    /// - it ends with the same word (a correction keeps what came last: "five, sorry, six" can't become "five");
    /// - it keeps what was said after the last correction words, which is what was finally meant,
    ///   bar words leading into it ("actually make it six" to "six"): "based on the word,
    ///   no, scratch that, based on the letters typed" can't lose "based on the letters typed", as
    ///   Apple's model did on 17 Dec 2026, keeping the mistake instead;
    /// - it takes out something said before the correction words, as that's the mistake (the same
    ///   day it took out only "scratch that" from "based on the word, no, scratch that, based on"),
    ///   but not much more than what came after them: it also took out half a sentence of 21 words;
    /// - it keeps every "not", "never" and "n't" (so "I don't think" can't become "I think");
    /// - it keeps spoken commands and snippet phrases (`keeping`), such as "press enter".
    /// - its emoji were all said, in order, none swapped for another; any it left out go back
    ///   (`Emoji.putBack`), unless they went with the mistake.
    /// Anything else is ignored, so what was said is kept.
    public static func accept(
        original: String, fixed reply: String, keeping phrases: [String] = [], language: DictationLanguage = .english
    ) -> String? {
        let other = language.isEnglish ? nil : LanguageWords.of(language)
        var fixed = reply.trimmingCharacters(in: .whitespacesAndNewlines)
        if fixed.lowercased().hasPrefix("output:") { fixed = String(fixed.dropFirst(7)).trimmingCharacters(in: .whitespaces) }
        guard !fixed.isEmpty, fixed.count <= original.count else { return nil }
        let said = words(original)
        let kept = words(fixed)
        guard isInOrder(kept, within: said), kept.last == said.last else { return nil }
        // Any of the corrections can be the one it made, as a later "rather" or "sorry" may be an
        // ordinary word ("no wait, Tuesday, I'd rather go early").
        let found = splits(original, in: language)
        let leadIn = other?.leadIn ?? Self.leadIn
        guard found.isEmpty || found.contains(where: { fits(kept, mistake: $0.mistake, meant: $0.meant, leadIn: leadIn) }) else { return nil }
        // A correction takes out the mistake too. Only correction words gone ("The flat is
        // actually bigger" to "The flat is bigger") means it was emphasis, not a correction.
        let gone = AITidy.differences(said, kept).removed
        guard !gone.allSatisfy((other?.correctionWords ?? correctionWords).contains) else { return nil }
        if let other {
            guard negations(in: fixed, of: other) >= negations(in: original, of: other) else { return nil }
        } else {
            guard negations(kept) >= negations(said) else { return nil }
        }
        let plainSaid = said.joined(separator: " "), plainKept = kept.joined(separator: " ")
        for phrase in commandPhrases + phrases {
            let plainPhrase = words(phrase).joined(separator: " ")
            guard !plainPhrase.isEmpty else { continue }
            if contains(plainSaid, plainPhrase) && !contains(plainKept, plainPhrase) { return nil }
        }
        // "Five, sorry, six o'clock." to "Six o'clock.": keep the capital at the start.
        let firstWord = fixed.prefix(while: { !$0.isWhitespace })
        if original.first?.isUppercase == true, let first = fixed.first, first.isLowercase,
           !firstWord.dropFirst().contains(where: \.isUppercase) {
            fixed = first.uppercased() + fixed.dropFirst()
        }
        let complete = Emoji.putBack(from: original, into: AddedDashes.remove(from: fixed, original: original), goesWithItsWord: true)
        return Emoji.onlySaid(in: complete, from: original) ? complete : nil
    }

    /// What the AI is shown: emoji said by name as pictures ("Tuesday. 😂"), except after
    /// "literal", as it took "laughing face emoji" after a correction for words to fix (11 Dec 2026).
    /// Only here: spoken edits still see the names ("change fire emoji to heart emoji").
    public static func shown(_ text: String) -> String { Emoji.apply(to: text) }

    static let commandPhrases = ["press enter", "press return", "new line", "new paragraph"]
    /// Words that can lead into a correction and go with it ("make it", "I meant", "let's say").
    static let leadIn: Set<String> = ["make", "it", "that", "i", "meant", "it's", "let's", "say", "should", "be", "is", "was"]

    /// Whether a fix keeps what was said after the correction words (`meant`), bar words leading into
    /// it, and takes out some of what came before them (`mistake`), but not much more than `meant`.
    static func fits(_ kept: [String], mistake: [String], meant: [String], leadIn words: Set<String> = leadIn) -> Bool {
        let leadIn = meant.prefix { words.contains($0) }.count
        guard (0...leadIn).contains(where: { kept.suffix(meant.count - $0).elementsEqual(meant.dropFirst($0)) }) else { return false }
        guard !mistake.isEmpty else { return true }
        let keptOfIt = zip(mistake, kept).prefix { $0 == $1 }.count
        return keptOfIt < mistake.count && mistake.count - keptOfIt <= max(3, meant.count + 2)
    }

    /// For each run of correction words ("no wait", "no, scratch that", the rest of `cues`), the
    /// words said before it, which end with the mistake, and the words after it, what was meant.
    static func splits(_ text: String, in language: DictationLanguage = .english) -> [(mistake: [String], meant: [String])] {
        let plain = text.lowercased().replacingOccurrences(of: "\u{2019}", with: "'")
        let found = cueRanges(in: plain, cues: cues(in: language))
        func joined(_ gap: Substring) -> Bool { gap.allSatisfy { $0.isWhitespace || $0.isPunctuation } }
        return found.compactMap { cue in
            // Only the last of a run: "no," in "no, scratch that" isn't one of its own.
            guard !found.contains(where: { $0.lowerBound >= cue.upperBound && joined(plain[cue.upperBound..<$0.lowerBound]) }) else { return nil }
            var start = cue.lowerBound
            while let earlier = found.first(where: { $0.upperBound <= start && joined(plain[$0.upperBound..<start]) }) {
                start = earlier.lowerBound
            }
            return (words(String(plain[..<start])), words(String(plain[cue.upperBound...])))
        }
    }

    /// The words said after the last correction words: what was finally meant.
    static func afterLastCue(_ text: String) -> [String] {
        splits(text).max { $0.meant.count > $1.meant.count }?.meant ?? []
    }

    /// The words said before the last correction words and any straight before them; nil without any.
    static func beforeLastCues(_ text: String) -> [String]? {
        splits(text).max { $0.mistake.count < $1.mistake.count }?.mistake
    }

    /// Where each of the correction words is, in lower case text.
    private static func cueRanges(in plain: String, cues: [String] = cues) -> [Range<String.Index>] {
        var found: [Range<String.Index>] = []
        for cue in cues {
            let pattern = "(?<![\\p{L}])" + NSRegularExpression.escapedPattern(for: cue) + (cue.hasSuffix(",") ? "" : "(?![\\p{L}])")
            var from = plain.startIndex
            while let range = plain.range(of: pattern, options: .regularExpression, range: from..<plain.endIndex) {
                found.append(range)
                from = range.upperBound
            }
        }
        return found
    }

    /// Not "I", "no" or "or", which can be the mistake itself ("I, no wait, we should go").
    private static let correctionWords: Set<String> = ["actually", "sorry", "mean", "wait", "rather", "correction"]

    private static func isInOrder(_ part: [String], within whole: [String]) -> Bool {
        var index = whole.startIndex
        for word in part {
            guard let found = whole[index...].firstIndex(of: word) else { return false }
            index = whole.index(after: found)
        }
        return true
    }

    /// The negations in `text`, leaving out those that start a correction ("no, espera"): in Spanish,
    /// Italian and Portuguese the word for "no" is the one for "not" too, so the fix seemed to take one away.
    static func negations(in text: String, of other: LanguageWords) -> Int {
        var plain = text.lowercased()
        // "no," as a whole word, with its comma.
        for cue in other.cues where cue.hasSuffix(",") {
            plain = plain.replacingOccurrences(
                of: "(?<![\\p{L}])" + NSRegularExpression.escapedPattern(for: cue), with: " ", options: .regularExpression)
        }
        plain = " " + words(plain).joined(separator: " ") + " "
        for cue in other.cues.map({ words($0).joined(separator: " ") }).filter({ $0.contains(" ") }).sorted(by: { $0.count > $1.count }) {
            plain = plain.replacingOccurrences(of: " " + cue + " ", with: " ")
        }
        return words(plain).filter(other.negations.contains).count
    }

    private static func negations(_ words: [String]) -> Int {
        words.filter { ["not", "never", "nor", "nothing", "nobody", "none", "cannot"].contains($0) || $0.hasSuffix("n't") }.count
    }

    static func contains(_ text: String, _ phrase: String) -> Bool {
        (" " + text + " ").contains(" " + phrase + " ")
    }

    private static func words(_ text: String) -> [String] {
        text.lowercased()
            .replacingOccurrences(of: "\u{2019}", with: "'")
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != "'" })
            .map(String.init)
    }
}

/// Whisper mode (SPEC.md 3.4): quiet recordings are made louder before the
/// model hears them, up to `maxGain` times, so the loudest moment reaches 0.9.
public enum Loudness {
    public static let whisperGain: Float = 20
    /// The start of a recording that can hold Vesper's own start sound, heard by the microphone,
    /// in seconds. The sound is far louder than a whisper, so how loud the recording is is judged
    /// after it, as is whether it's a whisper (SPEC.md 3.4).
    public static let startSound = 1.0

    /// `after`: how many samples at the start to leave out when judging how loud it is, for the
    /// start sound. They're made louder too, but no further than full scale.
    public static func boosted(_ samples: [Float], maxGain: Float, after start: Int = 0) -> [Float] {
        let gain = gain(for: samples, maxGain: maxGain, after: start)
        return gain == 1 ? samples : samples.map { min(1, max(-1, $0 * gain)) }
    }

    /// How much `boosted` multiplies by: 1 for near-total silence (boosting it
    /// would only make hiss) or audio that's loud enough already. A recording no longer
    /// than `after` is judged whole.
    public static func gain(for samples: [Float], maxGain: Float, after start: Int = 0) -> Float {
        let judged = start > 0 && start < samples.count ? samples[start...] : samples[...]
        let peak = judged.reduce(Float(0)) { max($0, abs($1)) }
        guard peak > 0.001 else { return 1 }
        return max(1, min(maxGain, 0.9 / peak))
    }
}

/// Keyboard shortcuts Vesper watches for, besides Fn.
public enum Shortcuts {
    /// Control-Command-V pastes the last dictation again (SPEC.md 2.8).
    public static func isPasteAgain(keyCode: Int64, command: Bool, control: Bool, option: Bool, shift: Bool) -> Bool {
        keyCode == 9 && command && control && !option && !shift
    }

    /// Control-Command-Z takes out the last dictation (SPEC.md 2.11).
    public static func isUndo(keyCode: Int64, command: Bool, control: Bool, option: Bool, shift: Bool) -> Bool {
        keyCode == 6 && command && control && !option && !shift
    }

    /// Control-Command-E opens the last dictation to put right (SPEC.md 4.2).
    public static func isFix(keyCode: Int64, command: Bool, control: Bool, option: Bool, shift: Bool) -> Bool {
        keyCode == 14 && command && control && !option && !shift
    }
}

/// One microphone the Mac can use.
public struct Microphone: Equatable, Sendable {
    /// Core Audio's number for it, while it's plugged in.
    public let id: UInt32
    public let uid: String
    public let name: String
    public let isBuiltIn: Bool
    /// Made by software (Zoom, Teams, BlackHole, aggregate devices), not a real microphone.
    public let isVirtual: Bool

    public init(id: UInt32 = 0, uid: String, name: String, isBuiltIn: Bool, isVirtual: Bool = false) {
        self.id = id
        self.uid = uid
        self.name = name
        self.isBuiltIn = isBuiltIn
        self.isVirtual = isVirtual
    }
}

/// Which microphone to record from (SPEC.md 3.3). Nil means the Mac's own
/// default input, as before.
public enum MicChoice {
    public static func pick(from mics: [Microphone], chosen: String?, lidClosed: Bool, defaultIsBuiltIn: Bool) -> Microphone? {
        if let chosen, let mic = mics.first(where: { $0.uid == chosen }) { return mic }
        // With the lid shut the built-in mic only hears the keyboard: if the
        // Mac's default is that mic, use a real external one instead.
        if lidClosed, defaultIsBuiltIn { return mics.first { !$0.isBuiltIn && !$0.isVirtual } }
        return nil
    }
}
