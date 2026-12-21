import Foundation
import NaturalLanguage

// Knowing what you're writing (SPEC.md 4.6, 4.9 and 4.10): emails laid out as emails,
// "scratch that", and other people's voices left out.

/// Emails (SPEC.md 4.9): the greeting and the sign-off on their own lines.
public enum EmailLayout {
    /// Mail apps, by bundle id.
    public static let apps: Set<String> = [
        "com.apple.mail", "com.microsoft.Outlook", "com.readdle.smartemail-Mac", "com.readdle.SparkDesktop",
        "com.superhuman.electron", "it.bloop.airmail2", "com.freron.MailMate", "com.mimestream.Mimestream",
        "ch.protonmail.desktop",
    ]
    /// Webmail, by the end of the browser window's title ("Inbox (3) - sam@gmail.com - Gmail").
    public static let webmail = ["Gmail", "Outlook", "Proton Mail", "Yahoo Mail", "iCloud Mail", "Fastmail"]
    /// Browsers, whose window title is worth reading.
    public static let browsers: Set<String> = [
        "com.google.Chrome", "com.apple.Safari", "org.mozilla.firefox", "company.thebrowser.Browser",
        "com.brave.Browser", "com.microsoft.edgemac", "com.operasoftware.Opera", "com.vivaldi.Vivaldi",
        "app.zen-browser.zen", "company.thebrowser.dia",
    ]

    public static func isEmail(app bundleID: String?, windowTitle: String?) -> Bool {
        guard let bundleID else { return false }
        if apps.contains(bundleID) { return true }
        guard browsers.contains(bundleID), let title = windowTitle else { return false }
        // Browsers add their own name or a profile after a dash ("… - Outlook -
        // Personal - Microsoft Edge"; Firefox uses a long dash), so any part will do.
        let parts = title.components(separatedBy: CharacterSet(charactersIn: "-\u{2014}\u{2013}|"))
            .map { $0.trimmingCharacters(in: .whitespaces) }
        return parts.contains { webmail.contains($0) }
    }

    static let greetings = [
        "good morning", "good afternoon", "good evening", "hi", "hello", "hey", "dear", "morning", "afternoon", "evening",
    ]
    static let signOffs = [
        "many thanks", "thanks so much", "thanks again", "thank you", "thanks", "cheers", "best wishes", "kind regards",
        "warm regards", "all the best", "speak soon", "take care", "yours sincerely", "yours faithfully", "regards",
        "best", "love",
    ]
    /// Capitalised, but never who an email is to: "Hi I wanted to ask".
    static let notNames: Set<String> = ["I", "I'm", "I've", "I'll", "I'd", "I\u{2019}m", "I\u{2019}ve", "I\u{2019}ll", "I\u{2019}d"]
    /// Who a greeting can be to, besides names.
    static let groups: Set<String> = ["everyone", "all", "team", "both", "there", "folks"]
    /// Sign-offs that end an email even without a name after them.
    static let signOffsAlone: Set<String> = [
        "best wishes", "kind regards", "warm regards", "all the best", "yours sincerely", "yours faithfully", "regards",
    ]

    /// "Hi Sam. Thanks for the report. Best, Alex." becomes
    /// "Hi Sam,\n\nThanks for the report.\n\nBest,\nAlex". Only line breaks and
    /// the punctuation next to them change, never the words.
    public static func apply(_ text: String) -> String {
        var result = text
        if let laidOut = signOff(result) { result = laidOut }
        if let laidOut = greeting(result) { result = laidOut }
        return result
    }

    /// The same, knowing the greetings and sign-offs of the other languages in the dictation too
    /// ("Bonjour Sophie", "Cordialement", SPEC.md 4.14).
    public static func apply(_ text: String, languages: [DictationLanguage]) -> String {
        let known = languages.compactMap(LanguageWords.of)
        guard !known.isEmpty else { return apply(text) }
        func longestFirst(_ phrases: [String]) -> [String] { phrases.enumerated().sorted { ($0.element.count, -$0.offset) > ($1.element.count, -$1.offset) }.map(\.element) }
        let opening = longestFirst(greetings + known.flatMap(\.greetings))
        let closing = longestFirst(signOffs + known.flatMap(\.signOffs))
        let alone = known.reduce(signOffsAlone) { $0.union($1.signOffsAlone) }
        let who = known.reduce(groups) { $0.union($1.groups) }
        var result = text
        if let laidOut = signOff(result, phrases: closing, alone: alone) { result = laidOut }
        if let laidOut = greeting(result, openers: opening, groups: who) { result = laidOut }
        return result
    }

    /// A letter with no capitals or small letters, as in Hebrew.
    static func isCaseless(_ character: Character) -> Bool {
        character.isLetter && !character.isUppercase && !character.isLowercase
    }

    /// The greeting at the very start, up to three capitalised names, then a
    /// comma and a blank line. "Hi, how are you?" counts too.
    static func greeting(_ text: String, openers: [String] = greetings, groups: Set<String> = groups) -> String? {
        let lower = text.lowercased()
        guard let opener = openers.first(where: { lower.hasPrefix($0) && isBoundary(text, at: $0.count) }) else { return nil }
        let afterOpener = text.index(text.startIndex, offsetBy: opener.count)
        var index = afterOpener
        var names = 0, caseless = 0
        // Names: capitalised words straight after ("Hi Sam", "Dear Mr Smith"), or "everyone", "all".
        while names < 3 {
            let rest = text[index...].drop { $0 == " " }
            let word = rest.prefix { !$0.isWhitespace && !",.!?".contains($0) }
            guard let first = word.first, first.isUppercase || groups.contains(word.lowercased()) || isCaseless(first),
                  !notNames.contains(String(word)) else { break }
            if isCaseless(first), !groups.contains(word.lowercased()) { caseless += 1 }
            index = word.endIndex
            names += 1
        }
        var afterNames = text[index...]
        var punctuation = afterNames.first.map { ",.!".contains($0) } ?? false
        // Without capitals (Hebrew), words are names only up to a comma: "שלום דני, מה נשמע".
        if caseless > 0, !punctuation {
            index = afterOpener
            names = 0
            afterNames = text[index...]
            punctuation = afterNames.first.map { ",.!".contains($0) } ?? false
        }
        guard punctuation || names > 0 else { return nil }
        let head = text[..<index]
        var body = afterNames.dropFirst(punctuation ? 1 : 0).drop { $0 == " " || $0.isNewline }
        if body.isEmpty { return head + ",\n\n" }
        // Something else starting with a greeting word is a sentence, not a greeting:
        // "Hey, can you" is a greeting, "Hello world is" isn't. A greeting is followed by a capital.
        let next = String(body.prefix(1)).uppercased()
        body = Substring(next + body.dropFirst())
        return head + ",\n\n" + body
    }

    /// The sign-off at the very end: a phrase, then a name ("Thanks, Alex."),
    /// or a formal one alone ("Kind regards.").
    static func signOff(_ text: String, phrases: [String] = signOffs, alone: Set<String> = signOffsAlone) -> String? {
        var trimmed = Substring(text)
        while let last = trimmed.last, last == "." || last == " " { trimmed = trimmed.dropLast() }
        // Only the last sentence (one search back from the end, as this runs on
        // every reading while typing as you speak).
        let start = trimmed.lastIndex { ".!?\n".contains($0) }.map { trimmed.index(after: $0) } ?? trimmed.startIndex
        let sentence = trimmed[start...].drop { $0 == " " }
        let lower = sentence.lowercased()
        guard let phrase = phrases.first(where: { lower.hasPrefix($0) && isBoundary(String(sentence), at: $0.count) }) else { return nil }
        let phraseEnd = sentence.index(sentence.startIndex, offsetBy: phrase.count)
        let name = sentence[phraseEnd...].drop { ", ".contains($0) }
        let words = name.split(separator: " ")
        // Without capitals (Hebrew), a name only after a comma: "תודה, דני".
        let comma = sentence[phraseEnd...].first == ","
        let isName = !words.isEmpty && words.count <= 3
            && words.allSatisfy { word in
                (word.first?.isUppercase == true || (comma && word.first.map(isCaseless) == true)) && !word.contains(where: { ",!?".contains($0) })
            }
        guard isName || (name.isEmpty && alone.contains(phrase)) else { return nil }
        // Line breaks too: a list ends with one, which would make two blank lines (11 Dec 2026).
        let before = text[..<sentence.startIndex].trimmingCharacters(in: .whitespacesAndNewlines)
        guard !before.isEmpty else { return nil }
        let signed = sentence[..<phraseEnd] + "," + (name.isEmpty ? "" : "\n" + name)
        return before + "\n\n" + signed
    }

    /// The phrase ends at a word boundary, not inside a longer word ("Hiking", "Bestow").
    private static func isBoundary(_ text: String, at offset: Int) -> Bool {
        guard offset < text.count else { return true }
        let next = text[text.index(text.startIndex, offsetBy: offset)]
        return !next.isLetter && !next.isNumber && next != "'"
    }
}

/// "Scratch that" (SPEC.md 4.6): takes out the sentence before it.
public enum ScratchThat {
    /// `sentencesOnly`: only where "scratch that" is a sentence of its own ("Friday. No, scratch that.
    /// Monday."), as is done before the AI is asked (17 Dec 2026). The rest ("Friday, no, scratch that,
    /// Monday") are left to the AI, which keeps the rest of the sentence: "The deadline is Monday."
    public static func apply(_ text: String, sentencesOnly: Bool = false) -> String {
        var result = text
        if !sentencesOnly { while let restarted = restart(in: result) { result = restarted } }
        var searchFrom = result.startIndex
        while let range = nextCommand(in: result, from: searchFrom, sentencesOnly: sentencesOnly) {
            var before = String(result[..<range.lowerBound])
            var after = Substring(result[range.upperBound...])
            let commaAfter = after.first == ","
            // In the middle of a sentence: "keys, the one based on the word, no, scratch that, ...".
            let midSentence = before.last(where: { $0 != " " }).map { ",;:".contains($0) } ?? false
            // The words since the last sentence end (or line break) go, with the
            // punctuation the model put between them and the command; a question too ("For six? Scratch that").
            while let last = before.last, ",;:-.?! ".contains(last) { before.removeLast() }
            let sentenceStart = before.lastIndex(where: { ".!?\n".contains($0) }).map { before.index(after: $0) } ?? before.startIndex
            var kept = String(before[..<sentenceStart])
            after = after.drop { ",.;:!? ".contains($0) }
            // "Scratch that, no, Monday" and "Scratch that. No, Monday": the "no" goes with it (17 Dec
            // 2026). Not "Scratch that. No one came", or "Scratch that. Sorry, I can't come".
            if let lead = after.prefixMatch(of: commaAfter ? Self.saidAfter : Self.noAfter) { after = after[lead.range.upperBound...] }
            // In the middle of a sentence, less goes: from where the words after it were first said
            // ("based on the word, scratch that, based on the letters"), or else the last part after a
            // comma. Taking the whole sentence lost half a long one when the AI's fix wasn't used (17 Dec 2026).
            if midSentence, let cut = Self.sameStart(as: after, in: before[sentenceStart...]) {
                kept = String(before[..<cut]).trimmingCharacters(in: .whitespaces)
            }
            if kept.last?.isNewline == true { after = after.drop { $0.isWhitespace } }
            var next = String(after)
            // A capital to start the sentence, unless the word has one inside ("iPhone").
            if kept.isEmpty || kept.last.map({ ".!?\n".contains($0) }) == true,
               !next.prefix(while: { !$0.isWhitespace }).dropFirst().contains(where: \.isUppercase) {
                next = next.prefix(1).uppercased() + next.dropFirst()
            }
            let joiner = kept.isEmpty || kept.last?.isNewline == true || next.isEmpty || next.first?.isNewline == true ? "" : " "
            result = kept + joiner + next
            searchFrom = result.index(result.startIndex, offsetBy: kept.count + joiner.count)
        }
        return result
    }

    /// The model sometimes leaves a correction with no punctuation at all ("send it
    /// to tom no scratch that send it to sarah", seen 3 Nov 2026), or none before it
    /// ("about scratch that. I've just", or "about Scratch. That I've just", 10 Dec 2026).
    /// Then it counts only if the words after it start the sentence again: from where
    /// those words first came, up to the command, is taken out. "Scratch that itch" isn't.
    static func restart(in text: String) -> String? {
        var searchFrom = text.startIndex
        while let range = command(in: text, from: searchFrom) {
            searchFrom = range.upperBound
            // A full stop or comma the model guessed after it; not a question ("Can you scratch that?").
            let after = text[range.upperBound...].drop { ".,".contains($0) }
            guard after.first == " " else { continue }
            // With a mark after it, it may be the verb: "I'm going to scratch that. I'm going to paint it."
            let wordBefore = text[..<range.lowerBound].split(separator: " ").last.map(plain) ?? ""
            if after.startIndex != range.upperBound, verbBefore.contains(wordBefore) { continue }
            let next = after.split(separator: " ").prefix(2).map(plain)
            let sentenceStart = text[..<range.lowerBound].lastIndex { ".!?\n".contains($0) }.map { text.index(after: $0) } ?? text.startIndex
            let before = text[sentenceStart..<range.lowerBound]
            guard next.count == 2, !before.contains(where: { ",;:".contains($0) }) else { continue }
            // Where the same two words began the earlier attempt.
            let words = before.split(separator: " ")
            guard let at = (0..<max(0, words.count - 1)).first(where: { plain(words[$0]) == next[0] && plain(words[$0 + 1]) == next[1] }) else { continue }
            let cut = words[at].startIndex
            let head = text[..<cut]
            var rest = String(after.dropFirst())
            if head.trimmingCharacters(in: .whitespaces).isEmpty || head.trimmingCharacters(in: .whitespaces).last.map({ ".!?\n".contains($0) }) == true {
                rest = rest.prefix(1).uppercased() + rest.dropFirst()
            }
            return head + rest
        }
        return nil
    }

    /// Words before "scratch" that make it the verb, not the command.
    private static let verbBefore: Set<String> = [
        "to", "can", "could", "will", "would", "should", "shall", "may", "might", "must", "i", "you", "we", "they", "he",
        "she", "it", "dont", "don't", "didnt", "wont", "cant", "didn't", "won't", "can't", "cannot", "not", "never", "please", "let's", "i'll",
        "you'll", "we'll", "they'll", "just", "also", "did", "do", "does", "shouldn't", "wouldn't", "couldn't", "mustn't",
        "gonna", "cats", "dogs", "cat", "dog",
    ]

    /// "scratch that", or as the model sometimes splits it, "Scratch. That" (10 Dec 2026); not
    /// inside a longer word, and not after "literal" (SPEC.md 4.6), as it may run before "literal" is
    /// dealt with.
    static func command(in text: String, from start: String.Index) -> Range<String.Index>? {
        var from = start
        while let match = text[from...].firstMatch(of: /(?i)scratch[.,]? that(?![\p{L}'\u{2019}])/) {
            let before = text[..<match.range.lowerBound]
            if before.last.map({ !$0.isLetter && !$0.isNumber }) ?? true, before.firstMatch(of: /(?i)(?:^|[^\p{L}\p{N}])literal[,.]? $/) == nil {
                return match.range
            }
            from = match.range.upperBound
        }
        return nil
    }

    /// Words said next to "scratch that" that go with it: "No, scratch that", "Oh no! Scratch that",
    /// "Hang on, scratch that" (17 Dec 2026). As SpokenEdit.interjections, which leaves it to this rule.
    static let fillers = [
        "hang on", "hold on", "no", "oh", "oops", "whoops", "sorry", "wait", "actually", "um", "uh", "er", "erm", "ah",
        "hm", "hmm", "ok", "okay", "right", "well", "yeah", "ugh", "argh",
    ]
    /// One of them just before it, with a mark after it or none.
    nonisolated(unsafe) static let oneBefore = try? Regex("(?i)\\b(?:\(fillers.joined(separator: "|")))(?:,|!+|\\.+|\u{2026})? +$")
    /// And just after it, after a comma, but only with a mark after them: "Scratch that, no, Monday",
    /// not "Scratch that, no one came".
    nonisolated(unsafe) static let saidAfter = /(?i)(?:(?:no|oh|oops|whoops|sorry|wait|um|uh|er|erm|ah|hm|hmm)[,.!]? +)*(?:no|oh|oops|whoops|sorry|wait|um|uh|er|erm|ah|hm|hmm)[,.!]+ */
    /// After a full stop, only "no" with a comma: "Scratch that. No, I'll call tonight".
    nonisolated(unsafe) static let noAfter = /(?i)(?:(?:oh|um|uh|er|erm),? +)*no, +(?=\p{L})/

    /// Where "scratch that" really starts: before a "no" or "sorry" said just before it, if those
    /// words stand alone after a mark or at the start ("Friday. No, scratch that."). "There was no
    /// scratch that I could see" isn't one, as "was" comes before.
    static func start(of range: Range<String.Index>, in text: String) -> String.Index? {
        guard let oneBefore else { return nil }
        var at = range.lowerBound
        var found: String.Index?
        // Back a word at a time, so "Tell him to wait. No, scratch that" starts at "No".
        while let lead = text[..<at].firstMatch(of: oneBefore) {
            let mark = text[..<lead.range.lowerBound].last { $0 != " " }
            // "No." after a question is the answer being changed: "Are you coming? No. Scratch that. Yes."
            // gives "Are you coming? Yes." Elsewhere it's the model's full stop in "No, scratch that".
            let ownSentence = text[lead.range].trimmingCharacters(in: .whitespaces).hasSuffix(".")
                && !text[lead.range].contains("..")
            if ownSentence, mark == "?" { break }
            at = lead.range.lowerBound
            if mark.map({ ",.;:!?\n".contains($0) }) ?? true { found = at }
        }
        return found
    }

    /// Where in `sentence` the correction after "scratch that" begins: the last place its first two
    /// words were said ("based on"), or else just after the sentence's last comma, so "If it rains,
    /// we'll stay in, scratch that, we'll go out" keeps "If it rains,". Nil to take the whole sentence.
    static func sameStart(as correction: Substring, in sentence: Substring) -> String.Index? {
        let next = correction.split(whereSeparator: \.isWhitespace).prefix(2).map(plain)
        let words = sentence.split(whereSeparator: \.isWhitespace)
        if next.count == 2, words.count > 1,
           let at = (0..<(words.count - 1)).last(where: { plain(words[$0]) == next[0] && plain(words[$0 + 1]) == next[1] }) {
            return words[at].startIndex
        }
        // A mark with a space after it, not one inside "1,000" or "10:30".
        return sentence.indices.last { ",;:".contains(sentence[$0]) && sentence[sentence.index(after: $0)...].first?.isWhitespace == true }
            .map { sentence.index(after: $0) }
    }

    private static func plain(_ word: Substring) -> String {
        word.lowercased().filter { $0.isLetter || $0.isNumber || $0 == "'" }
    }

    /// "scratch that" standing alone: punctuation, a line break or the edge of
    /// the text on both sides, so "I need to scratch that itch" is left alone.
    /// With `sentencesOnly`, a sentence end or the edge of the text on both sides, words like "no"
    /// before it included.
    static func nextCommand(in text: String, from: String.Index? = nil, sentencesOnly: Bool = false) -> Range<String.Index>? {
        var searchFrom = from ?? text.startIndex
        let edges = sentencesOnly ? ".!?\n" : ",.;:!?\n"
        while let range = command(in: text, from: searchFrom) {
            searchFrom = range.upperBound
            guard text[range.upperBound...].first.map({ edges.contains($0) }) ?? true else { continue }
            let start = start(of: range, in: text) ?? range.lowerBound
            if text[..<start].last(where: { $0 != " " }).map({ edges.contains($0) }) ?? true { return start..<range.upperBound }
        }
        return nil
    }
}

/// Other people's voices (SPEC.md 4.10): someone across the room sounds much
/// quieter than you at the Mac, so sentences much quieter than your own are left out.
/// Off to start with since 30 Nov 2026: the first version judged a sentence by its average
/// and cut the speaker's own softer first and last sentences in about one dictation in four.
public enum QuietVoices {
    /// A sentence whose loudest word is under this share of your voice (about 12 decibels
    /// quieter) is someone else's.
    public static let threshold: Float = 0.25

    /// On for a copy used before 30 Nov 2026, which had it on; off for a new one.
    public static func startsOn(usedBefore: Bool) -> Bool { usedBefore }

    public static func keep(_ words: [HeardWord]) -> [HeardWord] {
        let sentences = Self.sentences(words)
        guard sentences.count > 1 else { return words }
        let loud = words.compactMap(\.loudness).sorted()
        guard !loud.isEmpty else { return words }
        // Your voice: near the top of what was heard, so a long chat across the room doesn't set it.
        let you = loud[min(loud.count - 1, Int(Double(loud.count) * 0.9))]
        let kept = sentences.filter { sentence in
            // Its loudest word, not its average: when your voice trails off ("yes, I agree with
            // you"), one word is still near your usual level; across the room, none is.
            guard let loudest = sentence.compactMap(\.loudness).max() else { return true }
            return loudest >= you * threshold
        }.flatMap { $0 }
        // Mostly quiet means you moved away from the Mac, not that someone else did the talking.
        // The cost: someone across the room who talks for longer than you is kept too.
        return kept.count * 2 < words.count ? words : kept
    }

    /// Sentences: up to a full stop, question or exclamation mark, or a pause.
    /// A word's timing runs on to the next word, so a pause shows as over 1.5
    /// seconds from one word's start to the next.
    static func sentences(_ words: [HeardWord]) -> [[HeardWord]] {
        var result: [[HeardWord]] = []
        var current: [HeardWord] = []
        for word in words {
            if let last = current.last, word.start - last.start > 1.5 {
                result.append(current)
                current = []
            }
            current.append(word)
            if let end = word.text.last, ".!?".contains(end) {
                result.append(current)
                current = []
            }
        }
        if !current.isEmpty { result.append(current) }
        return result
    }
}

/// The text just before the cursor (SPEC.md 4.12), read when listening starts, as Wispr Flow
/// does: a dictation in the middle of a sentence starts with a small letter and a space, and
/// the AI tidy-up sees it for names.
public enum BeforeCursor {
    /// Small words that only have a capital because the speech model thinks a sentence starts.
    private static let smallWords: Set<String> = [
        "a", "an", "the", "and", "but", "or", "so", "because", "if", "when", "then", "that", "which", "who", "where",
        "while", "although", "though", "unless", "until", "after", "before", "since", "as", "also", "just", "maybe",
        "probably", "really", "very", "not", "to", "for", "with", "without", "from", "at", "on", "in", "into", "of", "by",
        "about", "like", "it", "it's", "its", "this", "these", "those", "there", "their", "they", "them", "we", "you",
        "your", "he", "she", "his", "her", "my", "our", "me", "us", "is", "are", "was", "were", "be", "been", "have",
        "has", "had", "do", "does", "did", "can", "could", "will", "would", "should", "might", "must", "some", "any",
        "all", "every", "each", "more", "most", "less", "even", "still", "only", "too", "how", "what", "why", "here",
        "now", "today", "tomorrow", "yesterday", "please", "thanks", "let", "let's", "get", "go", "going", "make",
        "see", "think", "know", "want", "need", "one", "two", "three", "anyway", "otherwise", "however",
    ]

    /// The last part of `before` to show the AI: up to 300 characters, from a word's start.
    public static func context(_ before: String?) -> String? {
        guard let before else { return nil }
        let trimmed = before.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let tail = trimmed.suffix(300)
        guard tail.count < trimmed.count, let space = tail.firstIndex(of: " ") else { return String(tail) }
        return String(tail[tail.index(after: space)...])
    }

    /// Whether the cursor is in the middle of a sentence: after a word, a number, a comma, a
    /// semicolon, a dash between words or an opening bracket, not after a full stop, a line
    /// break, nothing, or a bullet ("- " at the start of a line).
    public static func isMidSentence(_ before: String?) -> Bool {
        guard let before else { return false }
        let trimmed = before.trimmingCharacters(in: CharacterSet(charactersIn: " \t"))
        guard let last = trimmed.last else { return false }
        if "-\u{2013}\u{2014}".contains(last) {
            let rest = trimmed.dropLast()
            return rest.last == " " && rest.trimmingCharacters(in: .whitespaces).last.map { !$0.isNewline } == true
        }
        return last.isLetter || last.isNumber || ",;(".contains(last)
    }

    /// Days and months, which Apple's name spotter counts as ordinary words.
    private static let calendarWords: Set<String> = [
        "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday", "january", "february", "march",
        "april", "may", "june", "july", "august", "september", "october", "november", "december", "christmas", "easter",
    ]

    /// In the middle of a sentence, the first word loses the capital the speech model gave it
    /// ("and then we left", "bread and butter"), but not a name, a day or month, "I", a word
    /// with other capitals ("NHS", "iPhone"), or a word the word list or the text before
    /// writes with a capital. Names are spotted by Apple's NaturalLanguage (tested 18 Nov 2026:
    /// Sam, Aoife, Siobhan, London and Tesco all found); small everyday words never ask it.
    public static func continuing(_ text: String, after before: String?, keeping words: [WordEntry] = []) -> String {
        guard let before, isMidSentence(before) else { return text }
        let word = text.prefix { $0.isLetter || $0 == "'" || $0 == "\u{2019}" }
        let plain = word.lowercased().replacingOccurrences(of: "\u{2019}", with: "'")
        guard let first = word.first, first.isUppercase, !word.dropFirst().contains(where: \.isUppercase) else { return text }
        let lowered = first.lowercased() + text.dropFirst()
        if smallWords.contains(plain) { return lowered }
        let bare = plain.split(separator: "'").first.map(String.init) ?? plain
        guard bare != "i", !calendarWords.contains(bare),
              !words.contains(where: { $0.written.split(separator: " ").contains { $0.lowercased() == bare && $0.first?.isUppercase == true } }),
              !before.split(whereSeparator: { !$0.isLetter }).contains(where: { $0.lowercased() == bare && $0.first?.isUppercase == true })
        else { return text }
        let tagger = NLTagger(tagSchemes: [.nameType])
        tagger.string = text
        let (tag, _) = tagger.tag(at: text.startIndex, unit: .word, scheme: .nameType)
        return tag == .otherWord ? lowered : text
    }
}
