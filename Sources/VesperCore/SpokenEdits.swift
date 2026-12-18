import Foundation

/// Spoken edits (SPEC.md 4.13): "delete all that, let's start again", "take out that last bit"
/// or "change Monday to Tuesday", said in the middle of a dictation in your own words.
///
/// Fixed rules find the parts that could be about the dictation itself. The clear ones need
/// nothing more; for the rest Apple's on-device AI says which is one and what it asks for.
/// Vesper always asks before changing anything: the AI is good at spotting these, but takes
/// "please delete that last line" in a message for one too, and is just as sure when it's
/// wrong (tested 7 Dec 2026).
public enum SpokenEdit {
    public enum Kind: String, Sendable {
        case none, startAgain, takeOut, changeWords
    }

    /// What the AI made of a dictation: which part is an instruction (counting from 1, 0 for
    /// none), what it asks for, and for a change the old and new words.
    public struct Reading: Equatable, Sendable {
        public var part: Int
        public var kind: Kind
        public var oldWords: String
        public var newWords: String

        public init(part: Int, kind: Kind, oldWords: String = "", newWords: String = "") {
            self.part = part
            self.kind = kind
            self.oldWords = oldWords
            self.newWords = newWords
        }
    }

    /// A change to ask about: the question on the pill, and the text if the answer is yes.
    public struct Proposal: Equatable, Sendable {
        public let question: String
        public let text: String
    }

    /// The most questions about one dictation.
    public static let mostQuestions = 3

    // MARK: Asking you

    /// How long the question waits before every word is kept.
    public static let patience: TimeInterval = 8
    /// A tap counts only this long after the question appears. A lone tap is known just under
    /// half a second after it's made, so one made before the question can't answer it.
    public static let tapDelay: TimeInterval = 0.8

    public enum Event: Sendable {
        case singleTap, escape, otherKeyOrClick, timeUp
    }

    /// The answer to the question, or nil to keep waiting. Only a single tap of Fn is a yes: a
    /// double tap may be meant to start the next dictation, so it does nothing.
    public static func answer(to event: Event, after seconds: TimeInterval) -> Bool? {
        switch event {
        case .singleTap: seconds >= tapDelay ? true : nil
        case .escape, .otherKeyOrClick, .timeUp: false
        }
    }

    /// After a no, the AI tidy-up may add marks and capitals, but every word has to stay.
    public static func keepsEveryWord(of said: String, in tidied: String) -> Bool {
        func plainWords(_ text: String) -> [String] { words(text).map { $0.replacingOccurrences(of: "'", with: "") } }
        var rest = plainWords(tidied)[...]
        for word in plainWords(said) {
            guard let found = rest.firstIndex(of: word) else { return false }
            rest = rest[(found + 1)...]
        }
        return true
    }

    // MARK: On the iPhone

    /// The iPhone writes a dictation with a spoken edit both ways before asking (SPEC.md 4.13), as
    /// its question is answered in the keyboard, another process, after the app has finished.
    /// Yes: the change, then the "no wait" fix (`fix`) and the AI tidy-up (`tidy`), as on the Mac.
    /// No: no fix, and a tidy-up only if it keeps every word, so every word said is typed.
    /// One after the other: Apple's model answers one request at a time, so two at once would
    /// share each one's time limit, and both could miss it.
    public static func bothWays(
        _ raw: String, change: Proposal, words: [WordEntry], snippets: [Snippet], british: Bool, style: WritingStyle,
        before: String?, fix: @escaping @Sendable (String) async -> String?, tidy: @escaping @Sendable (String) async -> String?
    ) async -> (yes: Dictation, no: Dictation) {
        let edited = change.text
        let yes = await Tidy.dictation(
            raw, words: words, snippets: snippets, british: british, style: style, before: before,
            fix: { _ in await fix(edited) ?? edited }, tidy: tidy)
        let no = await Tidy.dictation(
            raw, words: words, snippets: snippets, british: british, style: style, before: before,
            fix: { _ in nil },
            tidy: { text in
                guard let tidied = await tidy(text), keepsEveryWord(of: text, in: tidied) else { return nil }
                return tidied
            })
        return (yes, no)
    }

    /// What the iPhone asks about: the dictation as `Tidy.dictation` hands it to the fix, so the
    /// change is made to the same words.
    public static func askedAbout(_ raw: String, words: [WordEntry], british: Bool) -> String {
        ScratchThat.apply(Tidy.finish(raw, words: words, british: british), sentencesOnly: true)
    }

    // MARK: Asking the AI

    public static let instructions = """
        Someone is speaking a message to a typist, who types every word for a reader. Once in a while the \
        speaker breaks off and tells the typist what to do with the words just spoken:
        - startAgain: wipe everything spoken so far.
        - takeOut: take out something spoken earlier.
        - changeWords: replace some words spoken earlier with others.
        You get the message in numbered parts. Say which part is said to the typist. Usually there is none, \
        and the answer is 0.
        Words for the reader are not for the typist: requests, plans, apologies and stories about deleting, \
        changing, forgetting or starting again things in real life (files, emails, meetings, designs, \
        machines, jobs, friendships).

        Examples:
        1. I'll see you at the station. 2. Scrap all of that. 3. I'll meet you at home. -> part 2, startAgain.
        1. The logo looks old. 2. Scrap all of it and design a new one. -> part 0: the reader designs logos.
        1. The dog is fine. 2. The cat is ill. 3. Take out the bit about the cat. 4. Come and see us. -> part 3, takeOut.
        1. I've read your essay. 2. Take out the bit about the cat and it's perfect. -> part 0: the reader wrote the essay.
        1. The car is red. 2. Change red to blue. 3. It's parked outside. -> part 2, changeWords, old words "red", new words "blue".
        1. We land at six. 2. Make that eight. -> part 2, changeWords, old words "six", new words "eight".
        1. The party is on the ninth. 2. Can we change it to the tenth? 3. I'm working. -> part 0: the reader moves the party.
        1. My computer froze. 2. I deleted everything and started again. -> part 0: a story.
        """

    public static func prompt(_ text: String) -> String {
        parts(of: text).enumerated().map { "\($0.offset + 1). \(trimmed($0.element))" }.joined(separator: "\n")
    }

    /// Only a dictation with a part that could be an instruction is sent to the AI, so others
    /// aren't slowed down. Very long ones aren't either.
    public static func worthAsking(_ text: String) -> Bool {
        guard hasCue(text), words(text).count <= 500 else { return false }
        let parts = parts(of: text)
        return parts.indices.contains { couldBe(in: parts, at: $0) }
    }

    // MARK: Clear ones, without the AI

    /// The first instruction clear enough to need no AI, such as "let's start again", "delete
    /// that last sentence" or "change Monday to Tuesday".
    public static func clearProposal(in text: String) -> Proposal? {
        guard hasCue(text) else { return nil }
        let parts = parts(of: text)
        for index in parts.indices where couldBe(in: parts, at: index) {
            guard let kind = clearKind(parts[index]),
                  let proposal = proposal(for: Reading(part: index + 1, kind: kind), in: text) else { continue }
            return proposal
        }
        return nil
    }

    /// "Wait, no, can you just", then what to do.
    private static let lead = "^(?:(?:ah|er|erm|hang on|hold on|hmm?|no|oh|ok|okay|oops|right|sorry|ugh|uh|um|wait|well|whoops|actually|so|argh|and|please|just|then|go back)[\\s,.!;:]+)*(?:(?:let me|let's|let us|(?:can|could) (?:you|we|i)) )?(?:(?:please|just) )*"
    private static let removing = "(?:delete|erase|wipe|scrap|clear|remove|undo|discard|throw (?:away|out)|ditch|bin|get rid of|cut|cross|rub|strike|take out|lose)"

    /// What people call a piece of what they said.
    private static let pieces: Set<String> = ["sentence", "line", "bit", "part", "word", "phrase"]

    static func clearKind(_ part: some StringProtocol) -> Kind? {
        let said = plain(part).trimmingCharacters(in: .whitespacesAndNewlines)
        func starts(_ pattern: String) -> Bool { said.range(of: lead + "(?:\(pattern))", options: .regularExpression) != nil }
        if starts("change .+ (?:to|for) |(?:swap|switch) .+ (?:to|for|with) |replace .+ (?:with|by) ") { return .changeWords }
        // Every word about the dictation itself: "start again tomorrow" isn't clear.
        if words(part).allSatisfy(ownWords.contains) {
            // "Can we start again?" after a row is for the reader as often as not; "can we restart that?" isn't.
            let asksUs = said.range(of: "(?:can|could) we(?![\\p{L}])", options: .regularExpression) != nil && !words(part).contains("that")
            if !asksUs, starts("(?:start|begin|go)(?:ing)? (?:again|over|afresh|anew|from (?:scratch|the (?:top|beginning|start)|here))|(?:restart|redo)(?![\\p{L}])") { return .startAgain }
            if starts("(?:\(removing)|forget|ignore|disregard|cancel) (?:out )?(?:all|everything|what i|(?:the|that|this) (?:whole|entire|lot))(?![\\p{L}])") { return .startAgain }
            // "Delete it" and "can you take that out" could be about anything, so those need the
            // AI: here it has to say which words.
            let namesWords = words(part).contains(where: pieces.contains)
            if namesWords, starts("\(removing) (?:out |off )?(?:that|this|the)(?![\\p{L}])|(?:take|leave) (?:that|this|the) .*(?:out|off)(?![\\p{L}])") { return .takeOut }
            if starts("don't (?:write|type) (?:that|this|it|the)(?![\\p{L}])") { return .takeOut }
        }
        // "Take out the bit about dinner": the topic has to be something said before.
        if starts("(?:\(removing)|leave out) (?:out )?(?:that|this|the) (?:last )?(?:bit|part|sentence|line|word|thing) (?:about|where|with) ") { return .takeOut }
        return nil
    }

    // MARK: What to ask you

    /// The change the AI's reading means for `text`, or nil if it doesn't hold up: the part
    /// isn't about the dictation, or the words to take out or change aren't there.
    public static func proposal(for reading: Reading, in text: String) -> Proposal? {
        let parts = parts(of: text)
        // The AI is sometimes one part out ("that sounds bad, wipe that").
        guard reading.part > 0, let at = [reading.part - 1, reading.part, reading.part - 2].first(where: {
            parts.indices.contains($0) && couldBe(in: parts, at: $0)
        }) else { return nil }
        // The whole instruction: "Wait," before it, and "Let's start again." after it.
        var first = at, last = at
        while first > 0, leadsIn(parts[first - 1]) { first -= 1 }
        while last + 1 < parts.count, continues(parts[last + 1], after: parts[last], kind: reading.kind) { last += 1 }
        let before = parts[..<first].joined(), after = parts[(last + 1)...].joined()
        let leftover = leftoverWords(parts[at], after: before)
        let ends = endsSentence(parts[last])

        switch reading.kind {
        case .none:
            return nil
        case .startAgain:
            guard leftover.count <= 1 else { return nil }
            let kept = capitalised(after)
            return Proposal(
                question: kept.isEmpty ? "Delete everything you just said?" : "Delete everything before \(quoted(kept))?", text: kept)
        case .takeOut:
            guard leftover.count <= 1, let out = takeOut(parts, instruction: at, before: first) else { return nil }
            return Proposal(question: "Take out \(quoted(out.gone))?", text: joined(out.kept, after, endingSentence: ends))
        case .changeWords:
            guard let changed = change(reading, in: before, instruction: parts[first...last].joined()) else { return nil }
            return Proposal(
                question: "Change \(quoted(changed.old)) to \(quoted(changed.new))?", text: joined(changed.text, after, endingSentence: ends))
        }
    }

    /// What an instruction to take something out means: the part its words are about ("the bit
    /// about dinner"), otherwise the one just before it ("that last bit"). In the middle of a
    /// sentence, only the last few words, back to a comma. "The last word" and "the word really"
    /// are just that word. Nil if it names something else ("the last two sentences").
    private static func takeOut(_ parts: [Substring], instruction: Int, before first: Int) -> (gone: String, kept: String)? {
        guard first > 0 else { return nil }
        let before = parts[..<first].joined()
        let said = words(parts[instruction])
        guard said.allSatisfy({ !["sentences", "words", "lines", "bits", "parts", "paragraph", "paragraphs", "two", "three", "2", "3"].contains($0) }) else { return nil }
        if let word = said.firstIndex(of: "word") {
            let named = said[(word + 1)...].filter { !["please", "out", "from", "there", "that", "i", "just", "said"].contains($0) }.joined(separator: " ")
            let lastWord = said[..<word].contains("last") ? words(before).last : nil
            guard !said.contains("first"), let range = find(named.isEmpty ? lastWord ?? "" : named, in: before) else { return nil }
            let gone = String(before[range])
            var kept = before
            kept.removeSubrange(range)
            kept = kept.replacingOccurrences(of: "[ ]{2,}", with: " ", options: .regularExpression)
                .replacingOccurrences(of: " (?=[.!?,;:])", with: "", options: .regularExpression)
            return (gone, kept)
        }
        let about = said.firstIndex { ["about", "where", "with", "mentioning"].contains($0) }
        let topic = (about.map { Array(said[($0 + 1)...]) } ?? said).filter { !ownWords.contains($0) }
        // "Take out the eggs" isn't about a whole sentence.
        guard topic.isEmpty || about != nil || said.contains(where: pieces.contains) else { return nil }
        // "The walking part" is the one that says "we walk".
        func fits(_ text: Substring) -> Bool {
            let here = words(text)
            return topic.allSatisfy { word in here.contains { $0 == word || ($0.count > 3 && word.hasPrefix($0)) || (word.count > 3 && $0.hasPrefix(word)) } }
        }
        let choices = said.contains("first") ? 0..<1 : 0..<first
        guard let target = choices.last(where: { fits(parts[$0]) && !leadsIn(parts[$0]) }) else { return nil }
        let unfinished = target == first - 1 && !endsSentence(parts[target])
        var clauses = unfinished ? split(parts[target], at: "[,;:]\\s+", after: true) : [parts[target]]
        // Not just a stray "and".
        let gone = clauses.lastIndex { fits($0) && !words($0).allSatisfy(ownWords.contains) } ?? clauses.count - 1
        let taken = String(clauses.remove(at: gone))
        return (taken, parts[..<target].joined() + clauses.joined() + parts[(target + 1)..<first].joined())
    }

    /// "Change Monday to Tuesday": the last "Monday" before the instruction becomes "Tuesday".
    /// The new words must be in the instruction, so the AI can't make any up.
    private static func change(_ reading: Reading, in before: String, instruction: String) -> (text: String, old: String, new: String)? {
        var old = trimmed(reading.oldWords), new = trimmed(reading.newWords)
        // "Swap Deepa in for Claire" can go either way round, and the AI sometimes mixes them up.
        var eitherWay = true
        // Said outright, what was said wins over the AI.
        if let said = saidChange(in: instruction, before: before) {
            // "Change it to Tuesday", "change the day to Tuesday": the AI knows which word that is. But
            // "Monday's meeting" names something that wasn't said.
            let named = Set(words(said.old)).subtracting(ownWords).count
            let isThere = find(said.old, in: before) != nil || (said.eitherWay && find(said.new, in: before) != nil)
            if old.isEmpty || named > 1 || (named > 0 && isThere) { old = said.old }
            new = said.new
            eitherWay = said.eitherWay
        }
        if eitherWay, find(old, in: before) == nil, find(new, in: before) != nil { (old, new) = (new, old) }
        // "Make that 500", after "£400".
        if find(new, in: instruction) == nil, let sign = new.first, "£$€".contains(sign), old.first == sign {
            (old, new) = (String(old.dropFirst()), String(new.dropFirst()))
        }
        // "Change it to Tuesday and delete the last sentence" is two, and only one was asked about.
        guard new.range(of: "\\s(?:and|then)\\s", options: [.regularExpression, .caseInsensitive]) == nil || !hasCue(new) else { return nil }
        guard !old.isEmpty, !new.isEmpty, words(old) != words(new), words(old).count <= 6, words(new).count <= 8,
              find(new, in: instruction) != nil, let range = find(old, in: before) else { return nil }
        let found = String(before[range])
        // At the start of a sentence the new word gets a capital too.
        let startsSentence = before[..<range.lowerBound].last { !$0.isWhitespace }.map { ".!?\n".contains($0) } ?? true
        let written = startsSentence ? new.prefix(1).uppercased() + new.dropFirst() : new
        return (before.replacingCharacters(in: range, with: written), found, written)
    }

    private static func saidChange(in instruction: String, before: String) -> (old: String, new: String, eitherWay: Bool)? {
        // Up to the end of the clause: the marks inside "4:45" and "£1,000" aren't one.
        guard let clause = instruction.range(
            of: "(?<![\\p{L}])(?:change|swap|replace|switch)\\s.+?(?=[.!?,;:]+(?:\\s|$)|\\n|$)", options: [.regularExpression, .caseInsensitive])
        else { return nil }
        let said = instruction[clause].split(whereSeparator: \.isWhitespace).map(String.init)
        let verb = said[0].lowercased()
        let joiners = ["change": ["to", "for"], "replace": ["with", "by"]][verb] ?? ["for", "with", "to"]
        func without(_ pattern: String, _ text: String) -> String {
            text.replacingOccurrences(of: pattern, with: "", options: [.regularExpression, .caseInsensitive])
        }
        var choices: [(old: String, new: String, eitherWay: Bool)] = []
        for joiner in joiners {
            for index in said.indices.dropFirst(2) where said[index].lowercased() == joiner && index + 1 < said.count {
                var old = without("^(?:(?:it|that|this) )?(?:from )|^the word ", said[1..<index].joined(separator: " "))
                var new = without("\\s+(?:please|instead|then)$", said[(index + 1)...].joined(separator: " "))
                if new.range(of: "[ap]\\.m$", options: [.regularExpression, .caseInsensitive]) != nil { new += "." }
                // "Swap Deepa in for Claire", "swap Claire out for Deepa".
                if verb == "swap" || verb == "switch" {
                    if old.lowercased().hasSuffix(" in") { (old, new) = (new, String(old.dropLast(3))) }
                    old = without(" out$", old)
                }
                choices.append((old, new, verb != "change"))
            }
        }
        // "Change the trip to Rome to a week in Paris": the most words that were said before.
        return choices.filter { find($0.old, in: before) != nil }.max { $0.old.count < $1.old.count } ?? choices.first
    }

    /// The last place `phrase` comes in `text` as whole words.
    private static func find(_ phrase: String, in text: String) -> Range<String.Index>? {
        guard !phrase.isEmpty else { return nil }
        let pattern = "(?<![\\p{L}\\p{N}])" + NSRegularExpression.escapedPattern(for: phrase) + "(?![\\p{L}\\p{N}])"
        var found: Range<String.Index>?
        var from = text.startIndex
        while let range = text.range(of: pattern, options: [.regularExpression, .caseInsensitive], range: from..<text.endIndex) {
            found = range
            from = range.upperBound
        }
        return found
    }

    // MARK: The dictation in parts

    /// Sentences, and inside one that could hold an instruction, the instruction apart from the
    /// rest. The speech model leaves out all punctuation when there are no pauses ("at 3 wait
    /// delete everything I've said let's start again hi Sam"), so that's split at the words
    /// instructions start and end with. Joined together, the parts are the text again.
    public static func parts(of text: String) -> [Substring] {
        sentences(of: text).flatMap { sentence -> [Substring] in
            guard hasCue(sentence) else { return [sentence] }
            let clauses = [sentence]
                .flatMap { split($0, at: "[,;:]\\s+", after: true) }
                .flatMap { split($0, at: "(?<=[\\p{L}\\p{N}]\\s)(?<!(?:^|[^\\p{L}])(?:to|and|or|i|you|we|they|will|must|should|could|can|not|had|just|please)\\s)(?=(?:(?:and )?(?:\(starters) )+(?:(?:just|please) )*)?(?:please )?\(openers))", after: false) }
                .flatMap { split($0, at: "(?<![\\p{L}])(?:\(closers))\\s+(?!(?:\(goesOn))(?![\\p{L}]))", after: true) }
            // Clauses of the same sort go back together.
            var result: [(text: Substring, edits: Bool)] = []
            for clause in clauses {
                let said = words(clause)
                let edits = said.allSatisfy(ownWords.contains) || (hasCue(clause)
                    && Set(said).subtracting(ownWords).count <= (said.contains(where: changeCues.contains) ? 4 : 2))
                // Two instructions stay apart if one is a change, as each has its own question.
                let apart = result.last.map { edits && hasCue($0.text) && hasCue(clause)
                    && (clearKind($0.text) == .changeWords || clearKind(clause) == .changeWords) } ?? false
                if let previous = result.last, previous.edits == edits, !apart {
                    result[result.count - 1].text = text[previous.text.startIndex..<clause.endIndex]
                } else {
                    result.append((clause, edits))
                }
            }
            return result.map(\.text)
        }
    }

    /// Sentences, each with the space after it. "Dr. Smith" and "e.g. this" aren't the end of one.
    static func sentences(of text: String) -> [Substring] {
        split(text[...], at: "(?<!(?:^|[^\\p{L}])(?:dr|mr|mrs|ms|prof|st))(?:(?<!(?:[ap]\\.m|e\\.g|i\\.e|etc|vs))|(?!\\.\\s+(?-i:[\\p{Ll}])))[.!?]+[\"\u{201D})]*\\s+|\\n+", after: true)
    }

    private static let starters = "(?:no|wait|hang on|hold on|oh|hmm|ugh|um|actually|sorry|right|okay|ok)"
    private static let openers = "(?:(?:can|could) (?:you|we) (?:just )?)?(?:(?:let me|let's|let us|i'll|i'm going to|i'm gonna) (?:just )?(?:start|begin|try|redo|restart|rephrase)|(?:delete|erase|wipe|scrap|clear|remove|undo|discard|throw away|get rid of|forget|ignore|disregard|take out|leave out|cross out|bin|ditch) (?:all|everything|that|this|it|what|the (?:last|whole|bit|part|lot))|(?:change|swap|replace|switch) \\S+ (?:to|for|with)|make that |start (?:again|over|from scratch)|start afresh|begin again)"
    private static let closers = "(?:start|begin) (?:again|over|afresh)|from scratch|beforehand|so far|i(?:'ve)? (?:just )?said|all of that|all that|the whole thing|(?:last|previous) (?:bit|sentence|line|part)"
    /// Words that carry an instruction on after one of the closers.
    private static let goesOn = "and|so|then|before|beforehand|so far|about|was|is|that|to|up to|with|in|on|for|again|from|please|let's|let me|start|begin|now"

    private static func split(_ text: Substring, at pattern: String, after: Bool) -> [Substring] {
        var result: [Substring] = []
        var start = text.startIndex
        var from = text.startIndex
        while from < text.endIndex,
              let range = text.range(of: pattern, options: [.regularExpression, .caseInsensitive], range: from..<text.endIndex) {
            let cut = after ? range.upperBound : range.lowerBound
            if cut > start, cut < text.endIndex {
                result.append(text[start..<cut])
                start = cut
            }
            from = range.upperBound > from ? range.upperBound : text.index(after: from)
        }
        result.append(text[start...])
        return result
    }

    // MARK: Which parts could be an instruction

    /// Words every instruction has at least one of.
    private static let cue = "(?<![\\p{L}'])(?:delete|erase|wipe|scrap|scratch|clear|remove|undo|discard|throw|cancel|cut|bin|ditch|lose (?:that|this|it|the|all)|cross|rub|strike|(?:take|leave) (?:out|off|that|this|it|the|all)|get rid|forget|ignore|disregard|skip|drop|don't (?:include|write|type|put|say|add|send)|start(?:ing)?|begin|restart|redo|rephrase|reword|go again|from the top|try (?:that|this|it) again|never ?mind|change|swap|replace|switch|make (?:that|it)|fix|correct|(?:that|it) should(?:'ve| be| say| have)|meant|spel(?:t|led)|names?(?:'s| is))(?![\\p{L}])"

    private static func hasCue(_ text: some StringProtocol) -> Bool {
        plain(text).range(of: cue, options: .regularExpression) != nil
    }

    private static let changeCues: Set<String> = [
        "change", "swap", "replace", "switch", "make", "fix", "correct", "meant", "spelt", "spelled", "name's", "name", "names",
    ]

    /// Said before or after an instruction, and nothing on their own.
    static let interjections: Set<String> = [
        "ah", "er", "erm", "hang", "hold", "hm", "hmm", "no", "oh", "ok", "okay", "on", "oops", "right", "sorry", "ugh", "uh", "um",
        "wait", "well", "whoops", "actually", "so", "argh", "yeah", "sec", "second", "moment",
    ]

    /// The words people use to talk about their own dictation.
    static let ownWords: Set<String> = interjections.union(
        """
        please just can could would you we let let's us me i i'm i'll i'd i've want to wanna need going gonna like think
        delete erase wipe scrap scratch clear remove undo discard throw away another cancel cut bin ditch lose cross rub strike take get rid of leave forget
        ignore disregard skip drop don't do not include write type put say add start starting started begin beginning restart redo
        rephrase reword go try change swap replace switch make fix correct should should've be have spelt spelled meant mean
        that that's this it it's all everything anything what whatever said saying just far before beforehand above earlier whole thing things lot
        entire entirely completely dictation stuff sentence sentences line bit part word words paragraph phrase last previous first again
        over afresh anew fresh out off back from scratch here top now then and or but the a an my one more time with for in instead about up until
        wrong rubbish bad terrible awful nonsense good sounds sounding never mind nevermind please name names name's is text
        """.split(whereSeparator: \.isWhitespace).map(String.init))

    /// Someone else's doing, or a story: never an instruction.
    private static let storyWords: Set<String> = [
        "she", "he", "they", "them", "him", "her", "his", "told", "if", "when", "wish", "had", "was", "were", "did", "your", "you've", "you're", "you'll",
    ]
    /// A change often says whose name it is ("his name's Tim").
    private static let storyWordsInChanges: Set<String> = ["if", "when", "wish", "had", "told", "your", "you've", "you're", "you'll"]
    private static let conditions: Set<String> = ["if", "when", "unless", "after", "once"]

    /// Whether the part at `index` could be about the dictation itself: something was said before
    /// it, and hardly any of its words are about anything else.
    private static func couldBe(in parts: [Substring], at index: Int) -> Bool {
        let part = parts[index]
        guard index > 0, hasCue(part) else { return false }
        // "No, scratch that" has its own rule, which doesn't ask (SPEC.md 4.6).
        guard words(part).filter({ !interjections.contains($0) }) != ["scratch", "that"] else { return false }
        let before = parts[..<index].joined()
        // Something real to change, not just "Wait," or "Right,".
        guard !words(before).allSatisfy(interjections.contains) else { return false }
        let said = words(part)
        let isChange = said.contains(where: changeCues.contains)
        guard said.allSatisfy({ !(isChange ? storyWordsInChanges : storyWords).contains($0) }) else { return false }
        // "Please ignore my last message", "can we change it to Saturday": for the reader.
        guard plain(part).range(of: "(?:my|your|the|that) (?:last |previous |earlier )?(?:message|email)(?![\\p{L}])|(?:(?:my|your) (?:last |previous |earlier )?|(?:the|that) (?:last|previous|earlier) )text(?![\\p{L}])|(?:can|could|shall|should) we (?:please )?(?:change|swap|switch|make|cancel)",
                                options: .regularExpression) == nil else { return false }
        // "If it crashes, delete it and start again."
        let sentence = parts[..<index].joined().split(omittingEmptySubsequences: false, whereSeparator: { ".!?\n".contains($0) }).last ?? ""
        if let opener = words(sentence).first, conditions.contains(opener) { return false }
        return leftoverWords(part, after: before).count <= (isChange ? 4 : 1)
    }

    /// The words that aren't ones people use about their own dictation, or that they said before.
    private static func leftoverWords(_ part: some StringProtocol, after before: String) -> Set<String> {
        let earlier = Set(words(before))
        return Set(words(part)).subtracting(ownWords).subtracting(earlier)
    }

    /// "Wait," before an instruction. As a sentence of its own only if it can't be anything else:
    /// "No." or "Okay." may be what was meant to be written.
    private static func leadsIn(_ part: Substring) -> Bool {
        let said = words(part)
        guard said.allSatisfy(interjections.contains) else { return false }
        return !endsSentence(part) || said.contains(where: hesitations.contains)
    }

    private static let hesitations: Set<String> = [
        "ah", "er", "erm", "hang", "hm", "hmm", "hold", "oh", "oops", "ugh", "uh", "um", "wait", "whoops", "actually", "argh",
    ]

    /// The instruction goes on: the rest of its sentence, or another one that says the same again
    /// ("Let's start again.", "Fix that."). Anything else is kept, as the question doesn't mention it.
    private static func continues(_ part: Substring, after previous: Substring, kind: Kind) -> Bool {
        let said = words(part)
        guard said.allSatisfy(ownWords.contains) else { return false }
        if said.isEmpty { return true }
        if !endsSentence(previous), !hasCue(part), said.count <= 3 { return true }
        func starts(_ pattern: String) -> Bool { trimmed(plain(part)).range(of: lead + pattern, options: .regularExpression) != nil }
        switch kind {
        case .startAgain:
            return clearKind(part) == .startAgain
                || starts("(?:(?:i'll|i'm going to|i'm gonna) )?(?:just )?(?:(?:start|begin|go|try|say|do) (?:(?:that|this|it|all) )*(?:again|over|afresh)|(?:rephrase|reword|redo|restart)(?![\\p{L}]))")
        case .changeWords: return starts("(?:fix|correct|change) (?:that|it)(?: please)?[.!?,;:]*$")
        case .takeOut, .none: return false
        }
    }

    private static func endsSentence(_ part: some StringProtocol) -> Bool {
        trimmed(part).last.map { ".!?".contains($0) } ?? false
    }

    // MARK: Words

    private static func plain(_ text: some StringProtocol) -> String {
        text.lowercased().replacingOccurrences(of: "\u{2019}", with: "'")
    }

    private static func words(_ text: some StringProtocol) -> [String] {
        plain(text).split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != "'" }).map(String.init)
    }

    private static func trimmed(_ text: some StringProtocol) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func capitalised(_ text: String) -> String {
        let text = trimmed(text)
        let word = text.prefix { !$0.isWhitespace }
        guard !word.dropFirst().contains(where: \.isUppercase) else { return text }
        return text.prefix(1).uppercased() + text.dropFirst()
    }

    /// What's left either side of an instruction, with one space between. If the instruction
    /// ended a sentence, what's before it ends there.
    private static func joined(_ before: String, _ after: String, endingSentence: Bool) -> String {
        var before = before
        while let last = before.last, last.isWhitespace, !last.isNewline { before.removeLast() }
        if endingSentence || after.isEmpty, let last = before.last, ",;:".contains(last) || (endingSentence && (last.isLetter || last.isNumber)) {
            if ",;:".contains(last) { before.removeLast() }
            if endingSentence { before += "." }
        }
        let rest = after.drop { $0 == " " }
        guard !before.isEmpty, !rest.isEmpty else { return capitalised(before + rest) }
        // A new sentence after a full stop; after a comma it carries on.
        let next = before.last.map { ".!?\n".contains($0) } ?? false ? capitalised(String(rest)) : String(rest)
        return capitalised(before + (before.last?.isNewline == true ? "" : " ") + next)
    }

    /// Short enough for the pill, in curly quotes.
    private static func quoted(_ text: some StringProtocol) -> String {
        let whole = trimmed(text).trimmingCharacters(in: CharacterSet(charactersIn: ".,;:!? "))
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        guard whole.count > 34 else { return "\u{201C}\(whole)\u{201D}" }
        let start = whole.prefix(32)
        let cut = start.lastIndex(of: " ").map { start[..<$0] } ?? start
        return "\u{201C}\(cut.trimmingCharacters(in: CharacterSet(charactersIn: ",;: ")))\u{2026}\u{201D}"
    }
}
