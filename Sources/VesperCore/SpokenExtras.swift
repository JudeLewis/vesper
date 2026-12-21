import Foundation

/// "Literal" before a spoken command keeps it as words (SPEC.md 4.6): "literal comma" writes
/// "comma", "literal new line" writes "new line". Only before a command, so "a literal
/// translation" stays as said. Idea from FluidVoice (researched 18 Nov 2026).
public enum Literal {
    /// Put inside each protected word, so no rule recognises it; taken out at the very end.
    static let joiner: Character = "\u{2060}"

    private static let commands = [
        "question mark", "exclamation mark", "exclamation point", "full stop", "period", "semicolon", "semi colon", "colon", "comma", "commer",
        "ellipsis", "dot dot dot", "new line", "new paragraph", "press enter", "press return", "scratch that",
        "open bracket", "close bracket", "open square bracket", "close square bracket", "open quote", "close quote",
        "end quote", "unquote", "quote", "forward slash", "open paren", "close paren",
    ]

    nonisolated(unsafe) private static let regex: NSRegularExpression? = {
        let phrases = commands.sorted { $0.count > $1.count }.map { NSRegularExpression.escapedPattern(for: $0) }
        return try? NSRegularExpression(
            pattern: "(?<![\\p{L}\\p{N}])literal[,.]? (\(phrases.joined(separator: "|")))(?![\\p{L}\\p{N}])", options: [.caseInsensitive])
    }()

    /// "literal" and then any emoji's name and "emoji": "literal thumbs up emoji".
    nonisolated(unsafe) private static let emojiRegex = try? NSRegularExpression(
        pattern: "(?<![\\p{L}\\p{N}])literal[,.]? ((?:[\\p{L}\\p{N}'\u{2019}-]+ ){1,\(Emoji.longestName)}emoji)(?![\\p{L}\\p{N}])",
        options: [.caseInsensitive])

    /// A word with the hidden mark after its first letter: "c\u{2060}omma".
    private static func hide(_ phrase: Substring) -> String {
        phrase.split(separator: " ", omittingEmptySubsequences: false).map { word in
            word.isEmpty ? "" : String(word.prefix(1)) + String(joiner) + word.dropFirst()
        }.joined(separator: " ")
    }

    /// The protected phrases in `text`, as plain words: ["comma", "new line"].
    public static func phrases(in text: String) -> [String] {
        guard text.contains(joiner) else { return [] }
        let pattern = "\\S*\u{2060}\\S*(?: \\S*\u{2060}\\S*)*"
        guard let found = try? NSRegularExpression(pattern: pattern) else { return [] }
        return found.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap { match in
            Range(match.range, in: text).map { release(String(text[$0])).trimmingCharacters(in: .punctuationCharacters) }
        }
    }

    /// `phrases` protected again in the AI's answer, or nil if one of them is missing from it.
    public static func protectAgain(_ phrases: [String], in answer: String) -> String? {
        var result = answer
        var from = result.startIndex
        for phrase in phrases {
            guard let found = result.range(of: phrase, options: [.caseInsensitive], range: from..<result.endIndex) else { return nil }
            let hidden = hide(result[found])
            result.replaceSubrange(found, with: hidden)
            from = result.index(found.lowerBound, offsetBy: hidden.count)
        }
        return result
    }

    /// "literal comma" to "comma", with a hidden mark inside so the rules after leave it alone.
    public static func protect(_ text: String) -> String {
        guard let regex, let emojiRegex else { return text }
        var result = text
        let range = NSRange(text.startIndex..., in: text)
        // An emoji's name only counts if it's the whole phrase between "literal" and "emoji".
        let emoji = emojiRegex.matches(in: text, range: range).filter { match in
            guard let phrase = Range(match.range(at: 1), in: text) else { return false }
            return Emoji.emoji(named: String(text[phrase].dropLast(" emoji".count))) != nil
        }
        var found: [NSTextCheckingResult] = []
        // Where two would cover the same words, the first (and longer) one.
        for match in (regex.matches(in: text, range: range) + emoji).sorted(by: {
            ($0.range.location, -$0.range.length) < ($1.range.location, -$1.range.length)
        }) where found.last.map({ NSMaxRange($0.range) <= match.range.location }) ?? true {
            found.append(match)
        }
        for match in found.reversed() {
            guard let whole = Range(match.range, in: result), let phrase = Range(match.range(at: 1), in: result) else { continue }
            let hidden = hide(result[phrase])
            // "Literal fire emoji" at the start keeps its capital: "Fire emoji".
            let capital = result[whole].first?.isUppercase == true
            result.replaceSubrange(whole, with: capital ? hidden.prefix(1).uppercased() + hidden.dropFirst() : hidden)
        }
        return result
    }

    /// The hidden marks taken out again.
    public static func release(_ text: String) -> String {
        text.replacingOccurrences(of: String(joiner), with: "")
    }
}

/// Emoji by name (SPEC.md 4.6): "thumbs up emoji" writes 👍. Only with the word "emoji" after
/// the name, so "thumbs up" on its own stays as said. Idea from FluidVoice (researched 18 Nov 2026).
/// Every emoji's Unicode name works ("face with tears of joy emoji", EmojiNames.swift), as well as
/// the everyday names below, and "face" can be left off or added ("laughing face emoji", 11 Dec 2026).
public enum Emoji {
    /// What people say, where Unicode's name is something else.
    static let everyday: [String: String] = [
        "thumbs up": "👍", "thumbs down": "👎", "heart": "❤️", "red heart": "❤️", "smiley": "🙂", "smiley face": "🙂",
        "smiling": "😊", "smile": "😊", "grinning": "😀", "big smile": "😀", "laughing": "😂", "crying laughing": "😂",
        "laughing crying": "😂", "tears of joy": "😂", "lol": "😂", "rofl": "🤣", "crying": "😢", "sad": "🙁", "sad face": "🙁",
        "wink": "😉", "winking": "😉", "thinking": "🤔", "fire": "🔥", "party": "🎉", "party popper": "🎉",
        "celebration": "🎉", "clapping": "👏", "clap": "👏", "praying hands": "🙏", "pray": "🙏", "thank you": "🙏",
        "eyes": "👀", "tick": "✅", "check mark": "✅", "cross": "❌", "star": "⭐", "rocket": "🚀", "hundred": "💯",
        "one hundred": "💯", "shrug": "🤷", "shrugging": "🤷", "face palm": "🤦", "facepalm": "🤦", "skull": "💀",
        "sun": "☀️", "ok": "👌", "okay": "👌", "ok hand": "👌", "wave": "👋", "waving": "👋", "muscle": "💪",
        "flexed biceps": "💪", "kiss": "😘", "blowing a kiss": "😘", "angry": "😠", "heart eyes": "😍", "sunglasses": "😎",
        "cool": "😎", "upside down": "🙃", "raised hands": "🙌", "sparkles": "✨", "coffee": "☕", "cake": "🎂",
        "birthday cake": "🎂", "gift": "🎁", "present": "🎁", "dog": "🐶", "cat": "🐱", "sleeping": "😴", "sweat smile": "😅",
        "nervous": "😅", "grimacing": "😬", "mind blown": "🤯", "exploding head": "🤯", "hug": "🤗", "hugging": "🤗",
        "crying face": "😢", "sobbing": "😭", "heart break": "💔", "broken heart": "💔", "eye roll": "🙄", "rolling eyes": "🙄",
        "poo": "💩", "poop": "💩", "devil": "😈", "angel": "😇", "money": "💰", "fingers crossed": "🤞", "peace": "✌️",
        "salute": "🫡", "melting": "🫠", "shocked": "😮", "surprised": "😮", "scream": "😱", "screaming": "😱",
    ]

    /// Unicode's names, read the first time one is needed.
    nonisolated(unsafe) static let unicode: [String: String] = {
        var names: [String: String] = [:]
        for line in unicodeList.split(separator: "\n") {
            let parts = line.split(separator: "\t")
            if parts.count == 2 { names[String(parts[0])] = String(parts[1]) }
        }
        return names
    }()

    /// The most words in a name to look back for (Unicode's longest is 7: "woman with white cane facing right"...).
    static let longestName = 7

    /// The emoji for a name as said: any capitals, a "face" more or less.
    public static func emoji(named said: String) -> String? {
        let name = said.lowercased().replacingOccurrences(of: "\u{2019}", with: "'").split(separator: " ").joined(separator: " ")
        guard !name.isEmpty else { return nil }
        func look(_ name: String) -> String? { everyday[name] ?? unicode[name] }
        if let found = look(name) { return found }
        if name.hasSuffix(" face") { return look(String(name.dropLast(" face".count))) }
        return look(name + " face")
    }

    nonisolated(unsafe) private static let regex = try? NSRegularExpression(
        pattern: "(?<![\\p{L}\\p{N}])emoji(?![\\p{L}\\p{N}])", options: [.caseInsensitive])

    public static func apply(to text: String) -> String {
        guard let regex else { return text }
        var result = text
        for match in regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).reversed() {
            guard let word = Range(match.range, in: result), let (start, emoji) = name(before: word.lowerBound, in: result),
                  !afterLiteral(start, in: result) else { continue }
            // One space before it, and a comma the model guessed there goes: "That's great 👍".
            var from = start
            let before = result[..<start]
            if before.hasSuffix(", ") { from = result.index(start, offsetBy: -2) } else if before.hasSuffix(" ") { from = result.index(before: start) }
            result.replaceSubrange(from..<word.upperBound, with: from == start ? emoji : " " + emoji)
        }
        return result
    }

    /// Straight after the word "literal", which keeps a name as words (`Literal`). Literal runs first
    /// in the usual order, but the "no wait" fix sees emoji as pictures before it has (`Tidy.dictation`).
    private static func afterLiteral(_ start: String.Index, in text: String) -> Bool {
        var before = text[..<start]
        guard before.hasSuffix(" ") else { return false }
        before = before.dropLast()
        if before.hasSuffix(",") || before.hasSuffix(".") { before = before.dropLast() }
        guard before.lowercased().hasSuffix("literal") else { return false }
        let wordStart = before.index(before.endIndex, offsetBy: -"literal".count)
        return wordStart == before.startIndex || !(before[before.index(before: wordStart)].isLetter)
    }

    /// Emoji the on-device AI left out of its answer, put back after the word they came after: it
    /// dropped the emoji from short dictations ending in one (12 Dec 2026), and from "no wait"
    /// fixes. Where a mark came between that word and the emoji ("Tuesday. 😆"), it goes after the
    /// answer's marks there too; where none did ("great 👍"), straight after the word. One with no
    /// word before it goes back at the start. If the answer took out its word, it goes after the
    /// last word before that the answer kept; for the "no wait" fix (`goesWithItsWord`) it stays
    /// out, as it went with the mistake. An answer with an emoji that wasn't said, or with no
    /// words, is left as it is, for the checks after.
    public static func putBack(from original: String, into answer: String, goesWithItsWord: Bool = false) -> String {
        let said = pictures(in: original), written = pictures(in: answer)
        guard said.count > written.count else { return answer }
        let heard = AITidy.wordRanges(original), kept = AITidy.wordRanges(answer)
        guard !kept.isEmpty else { return answer }
        // Each said word's place in the answer: the same word, or the last of the words put in its place.
        var place: [Int: Int] = [:]
        var i = 0, j = 0
        for run in AITidy.changes(heard.map(\.word), kept.map(\.word)) {
            while i < run.said.lowerBound { place[i] = j; i += 1; j += 1 }
            if !run.kept.isEmpty { for index in run.said { place[index] = run.kept.upperBound - 1 } }
            i = run.said.upperBound; j = run.kept.upperBound
        }
        while i < heard.count { place[i] = j; i += 1; j += 1 }
        func wordBefore(_ range: Range<String.Index>, in words: [(word: String, range: Range<String.Index>)]) -> Int? {
            words.lastIndex { $0.range.upperBound <= range.lowerBound }
        }
        // The answer's word each said emoji belongs after (-1: the start), or nil if it went with its word.
        let belongs: [Int?] = said.map { picture in
            guard let word = wordBefore(picture.range, in: heard) else { return -1 }
            if let target = place[word] { return target }
            if goesWithItsWord { return nil }
            return (0..<word).reversed().lazy.compactMap { place[$0] }.first ?? -1
        }
        let after = written.map { wordBefore($0.range, in: kept) ?? -1 }
        // Each emoji in the answer matched to a said one: where it belongs first, then anywhere.
        var matched = [Int?](repeating: nil, count: written.count)
        for byPlace in [true, false] {
            for (index, picture) in said.enumerated() where !matched.contains(index) {
                if let found = written.indices.first(where: {
                    matched[$0] == nil && plain(written[$0].emoji) == plain(picture.emoji) && (!byPlace || after[$0] == belongs[index])
                }) { matched[found] = index }
            }
        }
        guard !matched.contains(nil) else { return answer }
        var inserts: [(at: Int, text: String)] = []
        for (index, picture) in said.enumerated() where !matched.contains(index) {
            guard let target = belongs[index] else { continue }
            guard target >= 0 else { inserts.append((0, picture.emoji + " ")); continue }
            var at = kept[target].range.upperBound
            let word = wordBefore(picture.range, in: heard).map { heard[$0].range.upperBound } ?? original.startIndex
            if original[word..<picture.range.lowerBound].contains(where: \.isPunctuation) {
                while at < answer.endIndex, answer[at].isPunctuation { at = answer.index(after: at) }
            }
            // After any the answer kept there that were said before it ("Great 🎉 👍").
            while let next = answer[at...].firstIndex(where: { $0 != " " }), let kept = written.firstIndex(where: { $0.range.lowerBound == next }),
                  let earlier = matched[kept], earlier < index {
                at = answer.index(after: next)
            }
            inserts.append((answer.distance(from: answer.startIndex, to: at), " " + picture.emoji))
        }
        var result = "", copied = 0
        let characters = Array(answer)
        for insert in inserts.enumerated().sorted(by: { ($0.element.at, $0.offset) < ($1.element.at, $1.offset) }).map(\.element) {
            result += String(characters[copied..<insert.at]) + insert.text
            copied = insert.at
        }
        return result + String(characters[copied...])
    }

    /// Every emoji in `answer` was said, in the same order: none added, and none swapped for another.
    public static func onlySaid(in answer: String, from original: String) -> Bool {
        var said = pictures(in: original).map { plain($0.emoji) }[...]
        for emoji in pictures(in: answer).map({ plain($0.emoji) }) {
            guard let found = said.firstIndex(of: emoji) else { return false }
            said = said[(found + 1)...]
        }
        return true
    }

    /// The emoji in `text`, in order, each with where it is.
    static func pictures(in text: String) -> [(emoji: String, range: Range<String.Index>)] {
        text.indices.filter { AITidy.isEmoji(text[$0]) }.map { (String(text[$0]), $0..<text.index(after: $0)) }
    }

    /// With or without the mark that asks for an emoji's picture ("\u{2764}\u{FE0F}" and "\u{2764}").
    private static func plain(_ emoji: String) -> String { emoji.replacingOccurrences(of: "\u{FE0F}", with: "") }

    /// The longest emoji name just before `end` (the word "emoji"), and where it starts.
    private static func name(before end: String.Index, in text: String) -> (String.Index, String)? {
        guard end > text.startIndex, text[text.index(before: end)] == " " else { return nil }
        // The words before, back to any punctuation.
        var starts: [String.Index] = []
        var index = text.index(before: end)
        while starts.count < longestName, index > text.startIndex {
            let wordEnd = index
            var wordStart = wordEnd
            while wordStart > text.startIndex {
                let previous = text[text.index(before: wordStart)]
                guard previous.isLetter || previous.isNumber || "'\u{2019}-".contains(previous) else { break }
                wordStart = text.index(before: wordStart)
            }
            guard wordStart < wordEnd else { break }
            starts.append(wordStart)
            guard wordStart > text.startIndex, text[text.index(before: wordStart)] == " " else { break }
            index = text.index(before: wordStart)
        }
        let nameEnd = text.index(before: end)
        for start in starts.reversed() {
            if let emoji = emoji(named: String(text[start..<nameEnd])) { return (start, emoji) }
        }
        return nil
    }
}

/// Lists said out loud (SPEC.md 4.6): "My plan: one, buy milk. Two, call Sam." becomes a numbered
/// list, one point a line. The points must start at one and go up in order, at the start of the
/// text or after punctuation, with words in each, so "One of them is red" or "one, two, three, go"
/// stay as said. A list of just two said as "one ... two ..." needs a comma or full stop after
/// each number (or "first", "number one"), so "One thing though, two people can't come" stays.
/// Idea from Wispr Flow and VoiceInk (researched 18 Nov 2026). The speech model can hear "four"
/// as "for" (30 Nov 2026), so "For," or "For." straight after a third point is the fourth.
public enum SpokenLists {
    private static let markers: [String: Int] = [
        "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10,
        "first": 1, "second": 2, "third": 3, "fourth": 4, "fifth": 5, "sixth": 6, "seventh": 7, "eighth": 8, "ninth": 9,
        "tenth": 10, "firstly": 1, "secondly": 2, "thirdly": 3, "fourthly": 4, "fifthly": 5, "for": 4,
    ]
    nonisolated(unsafe) private static let regex: NSRegularExpression? = {
        let words = markers.keys.sorted { $0.count > $1.count }.joined(separator: "|")
        return try? NSRegularExpression(
            pattern: "(?:^|(?<=[.!?:;,] )|(?<=\\n))(number )?(\(words)|[1-9]|10)(?![\\p{L}\\p{N}])([,.:)])? *", options: [.caseInsensitive])
    }()

    public static func apply(to text: String) -> String {
        guard let regex else { return text }
        var clear: [Range<String.Index>: Bool] = [:]
        let found = regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap { match -> (Range<String.Index>, Int)? in
            guard let range = Range(match.range, in: text), let word = Range(match.range(at: 2), in: text) else { return nil }
            let key = text[word].lowercased()
            guard let number = markers[key] ?? Int(key) else { return nil }
            // "For" is only a number with a mark straight after: "For the weekend" stays.
            if key == "for", match.range(at: 3).location == NSNotFound { return nil }
            // Clearly a point: "number one", "first", or a mark straight after ("one,").
            clear[range] = match.range(at: 1).location != NSNotFound || match.range(at: 3).location != NSNotFound
                || !["one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"].contains(key)
            return (range, number)
        }
        // The first run of markers 1, 2, 3 ... in order.
        guard let start = found.firstIndex(where: { $0.1 == 1 }) else { return text }
        var run = [found[start]]
        for marker in found[(start + 1)...] where marker.1 == run.count + 1 { run.append(marker) }
        guard run.count >= 3 || (run.count == 2 && run.allSatisfy { clear[$0.0] == true }) else { return text }

        var points: [String] = []
        for (index, marker) in run.enumerated() {
            let end = index + 1 < run.count ? run[index + 1].0.lowerBound : text.endIndex
            points.append(String(text[marker.0.upperBound..<end]))
        }
        // The last point ends with its sentence; anything after starts a new line.
        var after = ""
        if let last = points.last, let stop = last.range(of: "[.!?] +\\S", options: .regularExpression) {
            let cut = last.index(before: stop.upperBound)
            after = String(last[cut...])
            points[points.count - 1] = String(last[..<cut])
        }
        let cleaned = points.map { point in
            var item = point.trimmingCharacters(in: .whitespaces)
            while let end = item.last, ",;".contains(end) { item.removeLast() }
            item = item.trimmingCharacters(in: .whitespaces)
            if let first = item.first, first.isLowercase { item = first.uppercased() + item.dropFirst() }
            return item
        }
        guard cleaned.allSatisfy({ !$0.isEmpty && $0.first?.isLetter == true || $0.first?.isNumber == true }) else { return text }

        var intro = String(text[..<run[0].0.lowerBound]).trimmingCharacters(in: .whitespaces)
        if intro.hasSuffix(",") { intro = String(intro.dropLast()) + ":" }
        let list = cleaned.enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n")
        var result = intro.isEmpty ? list : intro + "\n" + list
        if !after.isEmpty { result += "\n" + after }
        return result
    }
}

/// "Um", "uh", "erm" and "er" taken out (SPEC.md 3.1), for Parakeet Ultra, which keeps them.
/// Bark 3.0 Clean drops them itself. "Ah", "hmm" and "err" stay: they're often meant.
public enum Fillers {
    public static let words: Set<String> = ["um", "umm", "uh", "uhh", "uhm", "erm", "er"]

    /// Whether a word the speech model heard is only a filler ("um", "Uh,"). `among`: another
    /// language's (`LanguageWords.fillers`, SPEC.md 4.14).
    public static func isFiller(_ word: String, among fillers: Set<String> = words) -> Bool {
        let letters = word.filter(\.isLetter)
        // "ER" and "UM" in capitals are more likely the letters (A and E). Hebrew has no capitals.
        guard letters.count < 2 || letters != letters.uppercased() || letters == letters.lowercased() else { return false }
        return word.allSatisfy { $0.isLetter || ",.?!".contains($0) } && fillers.contains(letters.lowercased())
    }

    /// "So, um, I realised" to "So, I realised"; "Um, so I think" to "So I think". A comma
    /// before the filler stays, as it may be meant ("Hi Sam, um, how are you?").
    public static func remove(from text: String, among fillers: Set<String> = words) -> String {
        var out: [String] = []
        var capitaliseNext = false
        for token in text.split(separator: " ").map(String.init) {
            guard isFiller(token, among: fillers) else {
                var word = token
                // Not "iPhone", which has its own capital.
                if capitaliseNext, let first = word.first, first.isLowercase, !word.contains(where: \.isUppercase) {
                    word = first.uppercased() + word.dropFirst()
                }
                capitaliseNext = false
                out.append(word)
                continue
            }
            let startsSentence = out.last.map { $0.last.map { ".!?\n".contains($0) } ?? true } ?? true
            if startsSentence { capitaliseNext = true }
            guard var last = out.popLast() else { continue }
            if let end = token.last, ".?!".contains(end) {
                // "It was um." to "It was."
                if last.hasSuffix(",") { last.removeLast() }
                if let mark = last.last, !".?!".contains(mark) { last.append(end) }
                capitaliseNext = true
            }
            out.append(last)
        }
        return out.joined(separator: " ")
    }
}

/// Words for code (SPEC.md 4.6), in every app: "main dot swift" is main.swift, and "camel case
/// user name" is userName. File names only with a known ending, so "go dot com" is left to
/// the web address rule and "dot dot dot" to the ellipsis.
public enum CodeWords {
    static let endings = [
        "swift", "js", "ts", "tsx", "jsx", "py", "md", "json", "html", "css", "txt", "sh", "yml", "yaml", "plist",
        "xml", "csv", "pdf", "png", "jpg", "jpeg", "rb", "rs", "java", "kt", "toml", "sql", "log", "zip", "env",
    ]
    nonisolated(unsafe) private static let fileName: NSRegularExpression? = try? NSRegularExpression(
        pattern: "(?<![\\p{L}\\p{N}])([\\p{L}\\p{N}_-]+) dot (\(endings.joined(separator: "|")))(?![\\p{L}\\p{N}])", options: [.caseInsensitive])
    nonisolated(unsafe) private static let cased: NSRegularExpression? = try? NSRegularExpression(
        pattern: "(?<![\\p{L}\\p{N}])(camel|snake|kebab) case,? ([\\p{L}\\p{N}]+(?: [\\p{L}\\p{N}]+){0,4}?)(?=[.,;:!?]|$| (?:and|then|in|to|for|from|with|is|was)\\b)",
        options: [.caseInsensitive])

    /// Words that start an ordinary sentence about the naming style, not a name:
    /// "I prefer camel case for variables", "snake case is fine".
    private static let notAName: Set<String> = [
        "for", "is", "was", "are", "and", "or", "to", "in", "with", "the", "a", "an", "of", "on", "isn't", "works", "naming", "names",
        "style", "please", "instead", "everywhere", "here", "there", "too", "though", "but", "so", "because",
    ]

    public static func apply(to text: String) -> String {
        var result = text
        if let fileName {
            for match in fileName.matches(in: result, range: NSRange(result.startIndex..., in: result)).reversed() {
                guard let whole = Range(match.range, in: result), let name = Range(match.range(at: 1), in: result),
                      let ending = Range(match.range(at: 2), in: result) else { continue }
                // The ending in small letters, as files are written: "Main dot Swift" to "Main.swift".
                result.replaceSubrange(whole, with: result[name] + "." + result[ending].lowercased())
            }
        }
        guard let cased else { return result }
        for match in cased.matches(in: result, range: NSRange(result.startIndex..., in: result)).reversed() {
            guard let whole = Range(match.range, in: result), let kind = Range(match.range(at: 1), in: result),
                  let words = Range(match.range(at: 2), in: result) else { continue }
            let parts = result[words].lowercased().split(separator: " ").map(String.init)
            guard let first = parts.first, !notAName.contains(first) else { continue }
            let joined: String
            switch result[kind].lowercased() {
            case "camel": joined = parts.enumerated().map { $0.offset == 0 ? $0.element : $0.element.prefix(1).uppercased() + $0.element.dropFirst() }.joined()
            case "snake": joined = parts.joined(separator: "_")
            default: joined = parts.joined(separator: "-")
            }
            result.replaceSubrange(whole, with: joined)
        }
        return result
    }
}
