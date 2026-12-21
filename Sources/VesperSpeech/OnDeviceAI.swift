import Foundation
import FoundationModels
import VesperCore

/// Apple's on-device AI model (Apple Intelligence): free, private, works
/// offline. Used for Command Mode and for fixing self-corrections, on the Mac
/// and in the iPhone app. The prompts and the checks on replies live in VesperCore.
public enum OnDeviceAI {
    public enum Problem: Error {
        case unavailable
        case tooLong
        case refused
        case failed
        case tooSlow
        /// iOS limits how much an app in the background may ask the model.
        case busy
    }

    public static var isAvailable: Bool {
        if #available(macOS 26, iOS 26, *) { return SystemLanguageModel.default.isAvailable }
        return false
    }

    /// iPhone (SPEC.md 9.1): whether Apple Intelligence can be used, and if not, why.
    public static var state: AIState {
        if #available(macOS 26, iOS 26, *) {
            switch SystemLanguageModel.default.availability {
            case .available: return .on
            case .unavailable(.deviceNotEligible): return .cantRun
            case .unavailable(.appleIntelligenceNotEnabled): return .turnedOff
            case .unavailable(.modelNotReady): return .gettingReady
            default: return .unavailable
            }
        }
        #if os(iOS)
        return AppleIntelligence.stateBeforeIOS26(machine: machine)
        #else
        return .unavailable
        #endif
    }

    #if os(iOS)
    /// The iPhone's model, such as "iPhone16,1"; in the simulator, the iPhone it plays.
    private static var machine: String {
        if let played = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] { return played }
        var info = utsname()
        uname(&info)
        return withUnsafeBytes(of: &info.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
    }
    #endif

    /// Command Mode (SPEC.md 2.7 and 9.7): the reply to a spoken instruction about
    /// the selected text, or new text when nothing is selected. Cleaned up, with
    /// British spelling (if on) and the word list; a space after it only if `addSpace`.
    public static func command(
        _ instruction: String, selection: String?, words: [WordEntry], british: Bool, addSpace: Bool
    ) async throws -> String {
        let reply = try await respond(
            instructions: CommandMode.instructions(british: british),
            prompt: CommandMode.prompt(instruction: instruction, selection: selection), within: 20)
        let text = CommandMode.finish(reply: reply, words: words, british: british, replacingSelection: !addSpace)
        guard !text.isEmpty else { throw Problem.failed }
        return text
    }

    /// "Monday, no wait, I mean Tuesday" (SPEC.md 4.8): the fixed text, or nil to
    /// keep what was said (no correction word, or the reply did more than take
    /// words out). Throws if the model is off, slow or won't answer.
    public static func fixSelfCorrection(
        in finished: String, keeping phrases: [String], language: DictationLanguage = .english
    ) async throws -> String? {
        guard SelfCorrection.mightCorrect(finished, in: language), knows(language) else { return nil }
        guard isAvailable else { throw Problem.unavailable }
        let shown = SelfCorrection.shown(finished)
        let reply = try await respond(
            instructions: SelfCorrection.instructions(for: language), prompt: SelfCorrection.prompt(shown), within: 3)
        guard let fixed = SelfCorrection.accept(original: shown, fixed: reply, keeping: phrases, language: language),
              fixed != shown else { return nil }
        return fixed
    }

    /// Whether Apple's model is asked about a language (SPEC.md 4.14): one Vesper has instructions
    /// for, and that this Mac or iPhone's model lists among its own.
    public static func knows(_ language: DictationLanguage) -> Bool {
        guard language.isTidiedByAI else { return false }
        if language.isEnglish { return true }
        guard #available(macOS 26, iOS 26, *) else { return false }
        return SystemLanguageModel.default.supportsLocale(Locale(identifier: language.id))
    }

    /// Spoken edits (SPEC.md 4.13): the change to ask about if something in the dictation is an
    /// instruction about the dictation itself ("delete all that, let's start again"), or nil. The
    /// model is only asked when the fixed rules aren't sure, and what it says is checked by
    /// them. Throws if the model is off, slow or won't answer.
    public static func spokenEdit(in text: String) async throws -> SpokenEdit.Proposal? {
        if let clear = SpokenEdit.clearProposal(in: text) { return clear }
        guard SpokenEdit.worthAsking(text) else { return nil }
        guard #available(macOS 26, iOS 26, *), isAvailable else { throw Problem.unavailable }
        let reading = try await limited(to: 3) {
            let session = newSession(instructions: SpokenEdit.instructions)
            let reading = try await session.respond(
                to: SpokenEdit.prompt(text), generating: EditReading.self, options: GenerationOptions(sampling: .greedy)).content
            return SpokenEdit.Reading(
                part: reading.part, kind: SpokenEdit.Kind(rawValue: reading.kind.rawValue) ?? .none,
                oldWords: reading.oldWords, newWords: reading.newWords)
        }
        return SpokenEdit.proposal(for: reading, in: text)
    }

    /// The AI tidy-up (SPEC.md 4.11): `text` with punctuation, capitals and small slips
    /// fixed, or nil to keep it as it is (too short or long, or the reply did more than
    /// tidy). Throws if the model is off, slow or won't answer.
    public static func tidy(
        _ text: String, keeping phrases: [String], british: Bool, before: String? = nil, language: DictationLanguage = .english
    ) async throws -> String? {
        guard let review = try await tidyReviewed(text, keeping: phrases, british: british, before: before, language: language)?.review,
              let tidied = review.text, tidied != text else { return nil }
        return tidied
    }

    /// The same, with the model's own reply and what the final check made of it (AITidy.review),
    /// for the log and the test mode. Nil when the text wasn't worth asking about.
    public static func tidyReviewed(
        _ text: String, keeping phrases: [String], british: Bool, before: String? = nil, language: DictationLanguage = .english
    ) async throws -> (reply: String, review: AITidy.Review)? {
        guard AITidy.worthAsking(text), knows(language) else { return nil }
        guard isAvailable else { throw Problem.unavailable }
        let reply = try await respond(
            instructions: AITidy.instructions(british: british, language: language), prompt: AITidy.prompt(text, before: before),
            within: AITidy.timeLimit(for: text), exact: true)
        return (reply, AITidy.review(original: text, tidied: reply, keeping: phrases, before: before, language: language))
    }

    /// Wakes the model while you're still talking, so the tidy-up afterwards doesn't wait
    /// for it to load: after a pause the first answer took over 2.5 seconds (17 Nov 2026).
    /// The session made here is the one the next tidy-up uses.
    public static func warmUpTidy(british: Bool, language: DictationLanguage = .english) {
        guard #available(macOS 26, iOS 26, *), SystemLanguageModel.default.isAvailable, knows(language) else { return }
        let instructions = AITidy.instructions(british: british, language: language)
        let session = newSession(instructions: instructions)
        session.prewarm()
        Warm.shared.keep(session, for: instructions)
    }

    @available(macOS 26, iOS 26, *)
    private static func newSession(instructions: String) -> LanguageModelSession {
        // The gentler safety setting Apple provides for rewriting the user's
        // own text; the default one blocked harmless shopping lists (2 Nov 2026).
        LanguageModelSession(model: SystemLanguageModel(guardrails: .permissiveContentTransformations), instructions: instructions)
    }

    /// One warmed-up session, used once. Kept straight away (a lock, not an actor), so
    /// even a very short dictation finds it.
    @available(macOS 26, iOS 26, *)
    private final class Warm: @unchecked Sendable {
        static let shared = Warm()
        private let lock = NSLock()
        private var kept: (instructions: String, session: LanguageModelSession)?

        func keep(_ session: LanguageModelSession, for instructions: String) {
            lock.withLock { kept = (instructions, session) }
        }

        func take(for instructions: String) -> LanguageModelSession? {
            lock.withLock {
                guard let kept, kept.instructions == instructions else { return nil }
                self.kept = nil
                return kept.session
            }
        }
    }

    /// The model's reply, or `Problem.tooSlow` after `seconds`.
    /// `exact` picks the model's most likely words every time, for tidying rather than writing.
    public static func respond(instructions: String, prompt: String, within seconds: Double, exact: Bool = false) async throws -> String {
        guard #available(macOS 26, iOS 26, *), SystemLanguageModel.default.isAvailable else { throw Problem.unavailable }
        return try await limited(to: seconds) {
            let session = Warm.shared.take(for: instructions) ?? newSession(instructions: instructions)
            let options = exact ? GenerationOptions(sampling: .greedy) : GenerationOptions()
            return try await session.respond(to: prompt, options: options).content
        }
    }

    /// Gives up after `seconds`, so a slow or stuck model can't leave Vesper
    /// unable to start the next dictation. Not a task group: that would still
    /// wait for the model to notice it was cancelled.
    @available(macOS 26, iOS 26, *)
    private static func limited<Answer: Sendable>(to seconds: Double, _ ask: @escaping @Sendable () async throws -> Answer) async throws -> Answer {
        let work = Task {
            do {
                return try await ask()
            } catch let error as LanguageModelSession.GenerationError {
                switch error {
                case .exceededContextWindowSize: throw Problem.tooLong
                case .guardrailViolation, .refusal: throw Problem.refused
                case .rateLimited, .concurrentRequests: throw Problem.busy
                default: throw Problem.failed
                }
            } catch {
                // Xcode 27 and later: older ones don't know these errors.
                #if compiler(>=6.4)
                if #available(macOS 27, iOS 27, *) { throw newProblem(error) }
                #endif
                throw Problem.failed
            }
        }
        return try await withCheckedThrowingContinuation { continuation in
            let first = FirstAnswer(continuation)
            Task { await first.resume(with: await work.result) }
            Task {
                try? await Task.sleep(for: .seconds(seconds))
                work.cancel()
                await first.resume(with: .failure(Problem.tooSlow))
            }
        }
    }

    #if compiler(>=6.4)
    /// macOS and iOS 27 have their own errors instead of `GenerationError`. Not knowing them, Vesper
    /// called "asked too often in the background" a plain failure until 7 Dec 2026.
    @available(macOS 27, iOS 27, *)
    private static func newProblem(_ error: Error) -> Problem {
        switch error {
        case LanguageModelError.contextSizeExceeded: .tooLong
        case LanguageModelError.guardrailViolation, LanguageModelError.refusal: .refused
        case LanguageModelError.rateLimited, LanguageModelSession.Error.concurrentRequests: .busy
        case LanguageModelError.timeout: .tooSlow
        case SystemLanguageModel.Error.assetsUnavailable: .unavailable
        default: .failed
        }
    }
    #endif

    /// Whichever comes first, the answer or the time limit, is the one used.
    private actor FirstAnswer<Answer: Sendable> {
        private var continuation: CheckedContinuation<Answer, Error>?

        init(_ continuation: CheckedContinuation<Answer, Error>) {
            self.continuation = continuation
        }

        func resume(with result: Result<Answer, Error>) {
            continuation?.resume(with: result)
            continuation = nil
        }
    }

    /// What to show (the Mac's pill, the iPhone keyboard) when it didn't work: the same words on
    /// both (BRAND_GUIDE.md), short enough for the keyboard's bar.
    public static func message(for error: Error) -> String {
        #if os(macOS)
        let settings = "System Settings"
        #else
        let settings = "Settings"
        #endif
        return switch error as? Problem {
        case .unavailable: "This needs Apple Intelligence. Turn it on in \(settings)"
        case .tooLong: "That's a lot of text. Select less and try again"
        case .refused: "Apple's AI won't do that one"
        case .tooSlow: "That took too long. Try again?"
        case .busy: "Apple Intelligence is busy. Try again in a moment"
        default: "That didn't work. Try again?"
        }
    }
}

/// The shape of the model's answer about a spoken edit (SPEC.md 4.13).
@available(macOS 26, iOS 26, *)
@Generable
private struct EditReading {
    @Generable
    enum Kind: String {
        case none, startAgain, takeOut, changeWords
    }

    @Guide(description: "The number of the part said to the typist, or 0 if every part is for the reader")
    var part: Int
    @Guide(description: "What it asks the typist to do; none if part is 0")
    var kind: Kind
    @Guide(description: "For changeWords, the earlier words to change, copied exactly; otherwise empty")
    var oldWords: String
    @Guide(description: "For changeWords, the words to put instead, copied exactly; otherwise empty")
    var newWords: String
}
