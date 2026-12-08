import Foundation

/// The AI tidy-up in pieces (SPEC.md 4.11): a sentence or more at a time, most of them while
/// you're still talking, so only the end of the dictation is left to wait for.
public enum TidyPieces {
    /// A piece is whole sentences, at least this many words together. Each piece is one question
    /// to Apple's model, which answers one at a time (about 0.6 seconds for this many words) and
    /// limits how often an iPhone app in the background may ask.
    static let enoughWords = 18

    /// The text in pieces. Joined together they are the text again, and saying more only ever
    /// changes the last one (or adds to them). Brackets and quotes are never split.
    public static func split(_ text: String) -> [String] {
        var pieces: [String] = []
        var piece = ""
        for sentence in SpokenEdit.sentences(of: text) {
            // A small letter means the sentence before hadn't really ended ("(so they say.) was fine").
            if sentence.first?.isLowercase == false, AITidy.words(piece).count >= enoughWords, isWhole(piece) {
                pieces.append(piece)
                piece = ""
            }
            piece += sentence
        }
        if !piece.isEmpty { pieces.append(piece) }
        return pieces
    }

    /// The text in parts, each marked if the speaker may be correcting themselves there (SPEC.md
    /// 4.8): the sentence with "no wait" in it, with the one before (the mistake) and the one
    /// after ("No, wait. Tuesday."). Joined together they are the text again.
    static func corrections(in text: String) -> [(text: String, mightCorrect: Bool)] {
        let sentences = SpokenEdit.sentences(of: text)
        var marked = [Bool](repeating: false, count: sentences.count)
        for index in sentences.indices where SelfCorrection.mightCorrect(String(sentences[index])) {
            for near in max(0, index - 1)...min(sentences.count - 1, index + 1) { marked[near] = true }
        }
        var parts: [(text: String, mightCorrect: Bool)] = []
        for index in sentences.indices {
            if let last = parts.last, last.mightCorrect == marked[index] {
                parts[parts.count - 1].text += sentences[index]
            } else {
                parts.append((String(sentences[index]), marked[index]))
            }
        }
        return parts
    }

    /// A tidied piece put back in place, with the space that followed it. Nil if the answer lost
    /// the end of its last sentence, which would run it into the next piece.
    static func putBack(_ answer: String, for piece: String, isLast: Bool) -> String? {
        let space = String(piece.reversed().prefix { $0.isWhitespace }.reversed())
        let plain = piece.dropLast(space.count)
        func ends(_ text: some StringProtocol) -> Bool {
            text.last { !"\"\u{201D})".contains($0) }.map { ".!?".contains($0) } ?? false
        }
        guard isLast || !ends(plain) || ends(answer) else { return nil }
        return answer + space
    }

    /// No bracket or quote left open.
    private static func isWhole(_ piece: String) -> Bool {
        func count(_ character: Character) -> Int { piece.filter { $0 == character }.count }
        return count("(") == count(")") && count("[") == count("]")
            && count("\u{201C}") == count("\u{201D}") && count("\"").isMultiple(of: 2)
    }
}

/// Asks the AI about a dictation while it's still being said, remembers the answers, and uses
/// them once it's finished (SPEC.md 4.11). The finished text is what it would have been anyway:
/// an answer only counts for exactly the words it was asked about.
public actor TidyAhead {
    /// The checked answer, or nil to keep the words as they are. `first` is the start of the
    /// dictation, which may carry on from the text before the cursor.
    public typealias Ask = @Sendable (_ text: String, _ first: Bool) async throws -> String?

    /// For the trace: how much was done early, never the words.
    public struct Report: Equatable, Sendable {
        public var pieces = 0
        /// Answered before you stopped talking.
        public var early = 0
        public var changed = 0
        /// Not answered in time.
        public var late = 0
        public var fixed = false
        /// The first thing that went wrong.
        public var problem: String?
    }

    private struct Question: Hashable {
        var text: String
        var first: Bool
        var fix: Bool
    }

    /// What went wrong with a question.
    public enum Trouble: Sendable {
        /// Only those words: asking again would get the same.
        case words
        /// It took too long; another time it may not.
        case slow
        /// The model is off, or asked too often: the next question would fail too.
        case model
    }

    private let fix: Ask
    private let tidy: Ask
    private let trouble: @Sendable (Error) -> Trouble
    private var asked: [Question: Asked] = [:]
    private var answers: [Question: Answer] = [:]
    /// No more questions for now.
    private var gaveUp = false
    private var piecesBefore: Set<String> = []
    /// Set once you stop talking.
    private var deadline: ContinuousClock.Instant?
    private var earlyAnswers: Set<Question> = []
    public private(set) var report = Report()

    private struct Asked {
        var task: Task<String?, Never>
        /// Asked while you were still talking.
        var early: Bool
        /// Failed, but worth asking again.
        var again = false
    }

    private struct Answer {
        var text: String?
    }

    public init(fix: @escaping Ask, tidy: @escaping Ask, trouble: @escaping @Sendable (Error) -> Trouble = { _ in .model }) {
        self.fix = fix
        self.tidy = tidy
        self.trouble = trouble
    }

    /// How long to wait for what's left once you stop. With nothing done early it's what one
    /// question about it all would be given; otherwise less, as there's less left to do.
    static func limit(for text: String, doneEarly: Bool) -> Double {
        doneEarly ? max(2.5, min(8, Double(AITidy.words(text).count) / 40)) : AITidy.timeLimit(for: text)
    }

    // MARK: While talking

    /// The text so far with its corrections fixed, up to the first one that isn't finished.
    public func fixSoFar(_ text: String) async -> String? {
        let parts = TidyPieces.corrections(in: text)
        var result = ""
        for (index, part) in parts.enumerated() {
            guard part.mightCorrect else { result += part.text; continue }
            // More may follow that the correction needs, so it waits until something else has been said.
            guard index < parts.count - 1, !Task.isCancelled else { break }
            result += await answer(to: part.text, first: false, fix: true, isLast: false)
        }
        return result
    }

    /// Asks about the pieces that were the same last time too: the speech model changes its mind
    /// about the newest words. The last piece is still being said.
    public func tidySoFar(_ text: String) async {
        let pieces = TidyPieces.split(text)
        let before = piecesBefore
        piecesBefore = Set(pieces)
        for (index, piece) in pieces.dropLast().enumerated() where before.contains(piece) {
            guard !Task.isCancelled else { return }
            _ = await answer(to: piece, first: index == 0, fix: false, isLast: false)
        }
    }

    // MARK: Once finished

    /// The dictation has ended, so what's left gets only so long. A model that was too busy is
    /// tried once more, as it says no straight away.
    public func stopped(_ text: String) {
        gaveUp = false
        earlyAnswers = Set(answers.keys)
        deadline = .now + .seconds(Self.limit(for: text, doneEarly: earlyAnswers.contains { !$0.fix }))
    }

    public func fixed(_ text: String) async -> String? {
        let began = ContinuousClock.now
        // It has its own time limit (OnDeviceAI), so it doesn't use up the tidy-up's.
        defer { deadline? += ContinuousClock.now - began }
        var result = ""
        let parts = TidyPieces.corrections(in: text)
        for (index, part) in parts.enumerated() {
            result += part.mightCorrect ? await answer(to: part.text, first: false, fix: true, isLast: index == parts.count - 1) : part.text
        }
        guard result != text else { return nil }
        report.fixed = true
        return result
    }

    public func tidied(_ text: String) async -> String? {
        let pieces = TidyPieces.split(text)
        report.pieces = pieces.count
        var result = ""
        for (index, piece) in pieces.enumerated() {
            let question = question(piece, first: index == 0, fix: false)
            if earlyAnswers.contains(question) { report.early += 1 }
            let written = await answer(to: piece, first: index == 0, fix: false, isLast: index == pieces.count - 1)
            if written != piece { report.changed += 1 }
            if answers[question] == nil { report.late += 1 }
            result += written
        }
        return result == text ? nil : result
    }

    // MARK: Asking

    private func question(_ piece: String, first: Bool, fix: Bool) -> Question {
        Question(text: piece.trimmingCharacters(in: .whitespacesAndNewlines), first: first, fix: fix)
    }

    /// The piece as the AI would have it, or as it was if there's no answer (in time).
    private func answer(to piece: String, first: Bool, fix: Bool, isLast: Bool) async -> String {
        let question = question(piece, first: first, fix: fix)
        guard !question.text.isEmpty, let answer = await answer(to: question) else { return piece }
        return TidyPieces.putBack(answer, for: piece, isLast: isLast) ?? piece
    }

    private func answer(to question: Question) async -> String? {
        if let known = answers[question] { return known.text }
        guard let task = asked[question]?.task ?? start(question) else { return nil }
        if let answer = await value(of: task) { return answer }
        // Once more, now that you've stopped, if it went wrong while you talked.
        guard deadline != nil, let asked = asked[question], asked.early, asked.again, let task = start(question) else { return nil }
        return await value(of: task)
    }

    private func start(_ question: Question) -> Task<String?, Never>? {
        guard !gaveUp else { return nil }
        if let deadline, ContinuousClock.now >= deadline { return nil }
        let ask = question.fix ? fix : tidy
        let early = deadline == nil
        let task = Task { () -> String? in
            do {
                let answer = try await ask(question.text, question.first)
                answers[question] = Answer(text: answer)
                return answer
            } catch {
                failed(question, early: early, error)
                return nil
            }
        }
        asked[question] = Asked(task: task, early: early)
        return task
    }

    private func failed(_ question: Question, early: Bool, _ error: Error) {
        if report.problem == nil { report.problem = "\(error)" }
        let trouble = trouble(error)
        guard trouble != .words else { return }
        asked[question]?.again = true
        // A question from while you talked that fails once you've stopped still leaves one more try.
        if trouble == .model, !(early && deadline != nil) { gaveUp = true }
    }

    /// The task's answer, or nil once the deadline has passed.
    private func value(of task: Task<String?, Never>) async -> String? {
        guard let deadline else { return await task.value }
        return await withCheckedContinuation { continuation in
            let first = FirstAnswer(continuation)
            Task { await first.resume(with: task.value) }
            Task {
                try? await Task.sleep(until: deadline, clock: .continuous)
                await first.resume(with: nil)
            }
        }
    }

    private actor FirstAnswer {
        private var continuation: CheckedContinuation<String?, Never>?

        init(_ continuation: CheckedContinuation<String?, Never>) { self.continuation = continuation }

        func resume(with answer: String?) {
            continuation?.resume(returning: answer)
            continuation = nil
        }
    }
}
