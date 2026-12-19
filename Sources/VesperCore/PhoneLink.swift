import Foundation

// iOS doesn't let a keyboard use the microphone, so on iPhone the Vesper app
// listens and writes, and the Vesper keyboard asks it to and types the result.
// They talk through two small files in their shared folder (see LinkStore).

/// What the keyboard asks the app to do.
public enum KeyboardRequestKind: String, Codable, Sendable {
    case start
    case stop
    case cancel
    /// The keyboard's "turn mic off" button: end the session now.
    case turnOff
    /// The keyboard's ✨ button: listen for an instruction for Apple
    /// Intelligence about the selected text (Command Mode, SPEC.md 9.7).
    case command
    /// The keyboard's Whisper button tapped on or off, until the mic goes off (SPEC.md 3.4).
    case whisperOn
    case whisperOff
}

public struct KeyboardRequest: Codable, Equatable, Sendable {
    /// Unique and rising: when the keyboard sent it, in milliseconds since 1970.
    public var id: Int
    public var kind: KeyboardRequestKind
    /// The tone to write it in (SPEC.md 4.7).
    public var tone: Tone?
    /// Command Mode: the text selected when ✨ was tapped, if any.
    public var selection: String?
    /// The text just before the cursor when Talk was tapped (SPEC.md 4.12): the last 300 characters.
    public var before: String?

    public init(id: Int, kind: KeyboardRequestKind, tone: Tone? = nil, selection: String? = nil, before: String? = nil) {
        self.id = id
        self.kind = kind
        self.tone = tone
        self.selection = selection
        self.before = before.map { String($0.suffix(300)) }
    }

    public static func newID(at date: Date = .now) -> Int {
        Int(date.timeIntervalSince1970 * 1000)
    }
}

/// A finished dictation, for the keyboard that asked for it.
public struct PhoneResult: Codable, Equatable, Sendable {
    /// The recording's id: the id of the keyboard's start request, or 0 for the app's own Talk button.
    public var id: Int
    /// The tidied text, ready to type in. Empty if nothing was heard.
    public var text: String
    /// Set when the recording couldn't be turned into text.
    public var problem: String?
    /// "press enter" was said at the end: type a Return after the text.
    public var pressEnter: Bool?
    /// Command Mode's answer: it goes in place of the selected text, as it is.
    public var replacesSelection: Bool?
    /// Type as I speak was on (SPEC.md 9.4): the keyboard may have typed part of it already.
    public var typedLive: Bool?
    /// A spoken edit to ask about first (SPEC.md 4.13): the question, and the text if the answer
    /// is yes. `text` and `pressEnter` above are then the dictation as it was said, for a no.
    public var edit: PhoneEdit?

    public init(
        id: Int, text: String, problem: String? = nil, pressEnter: Bool? = nil, replacesSelection: Bool? = nil, typedLive: Bool? = nil,
        edit: PhoneEdit? = nil
    ) {
        self.id = id
        self.text = text
        self.problem = problem
        self.pressEnter = pressEnter
        self.replacesSelection = replacesSelection
        self.typedLive = typedLive
        self.edit = edit
    }
}

/// A spoken edit on the iPhone (SPEC.md 4.13): "Change “Monday” to “Tuesday”?", and what to type for a yes.
public struct PhoneEdit: Codable, Equatable, Sendable {
    public var question: String
    public var text: String
    public var pressEnter: Bool

    public init(question: String, text: String, pressEnter: Bool) {
        self.question = question
        self.text = text
        self.pressEnter = pressEnter
    }

    /// What goes with the dictation written as said (`no`): the question and the changed text
    /// (`yes`), or nil when the change made no difference in the end, so there's nothing to ask.
    public static func asking(_ question: String, yes: Dictation, no: Dictation) -> PhoneEdit? {
        guard yes.text != no.text || yes.pressEnter != no.pressEnter else { return nil }
        return PhoneEdit(question: question, text: yes.text, pressEnter: yes.pressEnter)
    }
}

/// A spoken edit waiting for its answer, in the keyboard's bar or on Home (SPEC.md 4.13).
public struct EditQuestion: Equatable, Sendable {
    public let edit: PhoneEdit
    /// The dictation as it was said, for a no.
    public let said: String
    public let saidPressEnter: Bool

    public init(edit: PhoneEdit, said: String, saidPressEnter: Bool) {
        self.edit = edit
        self.said = said
        self.saidPressEnter = saidPressEnter
    }

    public var question: String { edit.question }

    /// What to type: the changed text for a yes, every word as said for a no.
    public func answer(_ yes: Bool) -> (text: String, pressEnter: Bool) {
        yes ? (edit.text, edit.pressEnter) : (said, saidPressEnter)
    }

    /// Whether a key pressed while the question waits answers no, as another key does on the
    /// Mac. Shift, the globe and the page keys only change the keyboard, so they don't.
    public static func answersNo(_ key: KeyKind) -> Bool {
        switch key {
        case .letter, .character, .space, .newLine, .delete: true
        case .shift, .globe, .page: false
        }
    }

    /// Said when a yes leaves nothing to type ("delete all that" with nothing after).
    public static let deleted = "Deleted. It\u{2019}s all in Recent in Vesper"
    /// Said when undo drops a question: nothing of it was typed.
    public static let notTyped = "Not typed. It\u{2019}s in Recent in Vesper"
}

/// What the app tells the keyboard. Only the app writes it.
public struct PhoneStatus: Codable, Equatable, Sendable {
    /// The microphone is on and the keyboard can talk without opening the app.
    public var session = false
    public var phase = DictationPhase.idle
    /// The id of the recording being made or written, 0 if the app's own.
    public var recording = 0
    /// While the speech model gets ready: 0 (the app shows no number). Nil once it's ready.
    public var preparing: Int?
    /// Updated every couple of seconds while the session is on. If it goes
    /// quiet, iOS has closed the app and the keyboard must open it again.
    public var heartbeat = Date.distantPast
    public var result: PhoneResult?
    /// The recording being made or written is a Command Mode instruction.
    public var command: Bool?
    /// Apple Intelligence is on, so the keyboard shows ✨.
    public var ai: Bool?
    /// Type as I speak (SPEC.md 9.4): the words so far of the recording being made, tidied.
    public var live: LiveText?
    /// The last few words said, for the keyboard to show while it listens (SPEC.md 9.2).
    public var heard: String?
    /// Whether the keyboard makes its sounds (SPEC.md 9.2).
    public var sounds: Bool?
    /// Whisper is on for this session, so recordings are made louder and the keyboard's Whisper
    /// button is filled in (SPEC.md 3.4).
    public var whisper: Bool?
    /// When Whisper mode's Automatic heard a whisper and turned it on, for "Heard you whisper".
    public var whisperHeard: Date?

    public init() {}
}

/// The words so far of one recording, for Type as I speak on the keyboard (SPEC.md 9.4).
public struct LiveText: Codable, Equatable, Sendable {
    public var id: Int
    public var text: String

    public init(id: Int, text: String) {
        self.id = id
        self.text = text
    }
}

/// Type as I speak on the keyboard (SPEC.md 9.4): what the keyboard has typed for the recording
/// being made, and each change to make as the app hears more. It stops for good, leaving what's
/// typed, if the text before the cursor no longer ends with it (you moved the cursor or typed)
/// or a change would delete too much.
public struct KeyboardLive: Equatable, Sendable {
    public private(set) var recording = 0
    public private(set) var typed = ""
    public private(set) var stopped = false

    public init() {}

    /// The change that makes what's typed for `id` read `target`, or nil for none. The finished
    /// text (`final`) may change any amount, as long as the cursor is still after what was typed.
    public mutating func show(_ target: String, recording id: Int, before: String?, final: Bool = false) -> LiveEdit? {
        if id != recording {
            recording = id
            typed = ""
            stopped = false
        }
        guard !stopped else { return nil }
        if !typed.isEmpty, !Self.stillAfter(typed, before: before ?? "") {
            stopped = true
            return nil
        }
        let edit = LiveEdit.from(typed, to: target)
        guard !edit.isNothing else { return nil }
        guard final || edit.isSafe(typedCount: typed.count) else {
            stopped = true
            return nil
        }
        typed = target
        return edit
    }

    /// Whether this recording has had anything typed live.
    public func typedSome(of id: Int) -> Bool { recording == id && !typed.isEmpty }

    /// Some apps only share part of the text before the cursor (often only since the last line
    /// break), so a shorter context counts if it's the end of what was typed: at least four
    /// characters, or everything since the last line break. An app that shares nothing can't be
    /// checked, so typing goes on.
    static func stillAfter(_ typed: String, before: String) -> Bool {
        if before.isEmpty { return true }
        if before.count >= typed.count { return before.hasSuffix(typed) }
        let sinceLineBreak = typed.split(separator: "\n", omittingEmptySubsequences: false).last.map(String.init) ?? typed
        return typed.hasSuffix(before) && (before.count >= 4 || before == sinceLineBreak)
    }
}

/// What the keyboard shows and what its Talk button does.
public enum KeyboardState: Equatable, Sendable {
    /// iOS only shares the folder with a keyboard that has Full Access.
    case needsFullAccess
    /// No session: Talk opens the Vesper app to turn the microphone on.
    case needsApp
    case ready(preparing: Int?)
    case listening
    case writing(preparing: Int?)
}

/// The Vesper app's words while the speech model gets ready (SPEC.md 9.1). The card is seen on
/// the very first open as well as after an update, and after an update nothing downloads, so
/// it says neither "only after an update" nor "downloading". No number either: the speech
/// library counts each model file from 0 to 1 in turn, so its own jumps back.
public enum AppGettingReady {
    public static let explanation =
        "A few minutes the first time and after updates. Keep this screen open."

    /// What the card on Home says (17 Dec 2026): a download, counted from the files on the phone
    /// (not the speech library's own number, which jumps back), or getting ready for the chip.
    public enum Stage: Equatable, Sendable {
        case downloading(percent: Int, retrying: Bool)
        case gettingReady
    }

    /// `downloaded` is nil once every file is there; then it's getting ready for the chip. Never 100%
    /// before the last file is in, and a download that stopped says it's trying again.
    public static func stage(downloaded: Int64?, of total: Int64, retrying: Bool = false) -> Stage {
        guard let downloaded else { return .gettingReady }
        let percent = total > 0 ? Int(min(99, max(0, downloaded * 100 / total))) : 0
        return .downloading(percent: percent, retrying: retrying)
    }

    public static func title(_ stage: Stage) -> String {
        switch stage {
        case .downloading: "Downloading the voice model"
        case .gettingReady: "Tuning in"
        }
    }

    /// `megabytes`: Ultra's 600, or Hebrew's own model's 900 (SPEC.md 4.14).
    public static func line(_ stage: Stage, megabytes: Int = 600) -> String {
        switch stage {
        case .downloading(_, retrying: true): "The download paused. Trying again\u{2026}"
        case .downloading: "Once, about \(megabytes) MB. Wi-Fi is best. Keep this screen open."
        case .gettingReady: explanation
        }
    }

    /// A download that stops is tried again after these waits, carrying on from where it stopped,
    /// before Vesper asks for help: on 17 Dec 2026 one stopped at 91% and the app just said so.
    public static let retryWaits: [Duration] = [.seconds(5), .seconds(15), .seconds(30)]
    /// Whether try `attempt` (from 0) is the last, the only one that checks the files and fetches
    /// any that won't load (`ModelLoad.way`).
    public static func isLastTry(_ attempt: Int) -> Bool { attempt >= retryWaits.count }
    public static let stuck = "The download is stuck. Try another Wi-Fi, then tap Try again."

    /// What Home says once trying again hasn't worked: Wi-Fi only if the download is what stopped.
    public static func problem(downloaded: Bool) -> String {
        downloaded ? "Vesper couldn\u{2019}t get ready. Tap Try again." : stuck
    }

    /// How long to wait for the voice model on the Neural Engine before using it on the main
    /// processor meanwhile. Once it's been got ready it's there in under half a second, so this
    /// only happens after an install, when it takes minutes.
    public static let standInAfter: Duration = .seconds(3)
}

/// Keeping the iPhone's screen on (SPEC.md 9.1 and 9.4): you don't touch it while you talk,
/// so Auto-Lock would turn it off mid-sentence.
public enum ScreenAwake {
    /// The app (9.1): while the speech model gets ready, and while it listens or writes.
    public static func inApp(gettingReady: Bool, phase: DictationPhase) -> Bool {
        gettingReady || phase != .idle
    }

    /// The keyboard (9.4): while it's on screen showing "Listening" or "Writing". Not once it's
    /// closed, though the app goes on listening and ringing it.
    public static func inKeyboard(_ state: KeyboardState, onScreen: Bool) -> Bool {
        guard onScreen else { return false }
        return switch state {
        case .listening, .writing: true
        case .needsFullAccess, .needsApp, .ready: false
        }
    }
}

public enum KeyboardLink {
    /// How often the app updates its heartbeat during a session.
    public static let heartbeatEvery: TimeInterval = 2
    /// How old a heartbeat can be before the keyboard decides the app has gone.
    public static let aliveFor: TimeInterval = 6
    /// The link the keyboard opens to start a session.
    public static let startURL = URL(string: "murmur://start")!

    public static func isStart(_ url: URL) -> Bool {
        url.scheme == startURL.scheme && url.host == startURL.host
    }

    /// The app answers each request once. Ids come from the clock, so this
    /// checks for a different id rather than a later one, in case the clock goes back.
    public static func isNew(_ request: KeyboardRequest?, lastAnswered: Int) -> Bool {
        guard let request else { return false }
        return request.id != lastAnswered
    }

    public static func state(of status: PhoneStatus?, now: Date, fullAccess: Bool) -> KeyboardState {
        guard fullAccess else { return .needsFullAccess }
        guard let status, status.session, now.timeIntervalSince(status.heartbeat) < aliveFor else { return .needsApp }
        switch status.phase {
        case .idle: return .ready(preparing: status.preparing)
        case .recording: return .listening
        case .transcribing: return .writing(preparing: status.preparing)
        }
    }

    public enum Tap: Equatable, Sendable {
        case openApp
        case send(KeyboardRequestKind)
        case nothing
    }

    /// The "turn mic off" button shows only while a session is on and nothing is
    /// being said or written, so it can't throw a dictation away by accident.
    public static func canTurnOff(in state: KeyboardState) -> Bool {
        if case .ready = state { return true }
        return false
    }

    /// ✨ shows next to the mic when a dictation could start and Apple Intelligence is on.
    public static func showsCommand(in state: KeyboardState, ai: Bool) -> Bool {
        guard ai, case .ready = state else { return false }
        return true
    }

    /// The model can still be getting ready: the recording waits for it, as on the Mac.
    public static func tap(in state: KeyboardState) -> Tap {
        switch state {
        case .needsFullAccess, .writing: .nothing
        case .needsApp: .openApp
        case .ready: .send(.start)
        case .listening: .send(.stop)
        }
    }

    public enum Delivery: Equatable, Sendable {
        case type(String, pressEnter: Bool)
        /// A spoken edit to ask about before anything is typed (SPEC.md 4.13).
        case ask(EditQuestion)
        /// Command Mode's answer, typed over the selection as it is.
        case replace(String)
        case note(String)
        case nothing
    }

    /// Only the keyboard that asked for a dictation types it, and only once.
    public static func delivery(of result: PhoneResult?, waitingFor id: Int?) -> Delivery {
        guard let result, let id, result.id == id else { return .nothing }
        if let problem = result.problem { return .note(problem) }
        let pressEnter = result.pressEnter ?? false
        if result.text.isEmpty && !pressEnter { return .note("Didn't catch that. Try again?") }
        if result.replacesSelection == true { return .replace(result.text) }
        if let edit = result.edit { return .ask(EditQuestion(edit: edit, said: result.text, saidPressEnter: pressEnter)) }
        return .type(result.text, pressEnter: pressEnter)
    }
}

/// Which dictation this keyboard will type when it's ready.
public struct KeyboardWait: Equatable, Sendable {
    public private(set) var id: Int?

    public init() {}

    /// Stop picks up the recording the app is making, so a keyboard that was
    /// closed and opened again while listening still types the text.
    public mutating func sent(_ request: KeyboardRequest, recording: Int?) {
        switch request.kind {
        case .start, .command: id = request.id
        case .stop: if let recording, recording != 0 { id = recording }
        case .cancel, .turnOff: id = nil
        case .whisperOn, .whisperOff: break
        }
    }

    /// The keyboard closed: text that finishes later isn't typed anywhere.
    public mutating func keyboardClosed() { id = nil }

    /// What to do with the app's latest result. Once used, it's not used again.
    public mutating func deliver(_ result: PhoneResult?) -> KeyboardLink.Delivery {
        let delivery = KeyboardLink.delivery(of: result, waitingFor: id)
        if delivery != .nothing { id = nil }
        return delivery
    }
}

/// The keyboard's Undo: takes the last dictation back out, as long as the
/// cursor is still straight after it. After Command Mode it also puts back
/// the text that was selected.
public struct LastTyped: Equatable, Sendable {
    public private(set) var text: String?
    public private(set) var replaced: String?

    public struct Undo: Equatable, Sendable {
        /// How many characters to delete.
        public var delete: Int
        /// What to type back in their place.
        public var retype: String
    }

    public init() {}

    public mutating func typed(_ text: String, replacing: String? = nil) {
        self.text = text.isEmpty ? nil : text
        replaced = text.isEmpty ? nil : replacing
    }

    /// Nil if the text before the cursor doesn't end with the dictation (the
    /// cursor moved, or it was edited). iOS often shows a keyboard only the
    /// current line or a short tail, so a tail of at least a few characters
    /// that ends the dictation counts too.
    public mutating func undo(before: String?) -> Undo? {
        guard canUndo(before: before), let text else { return nil }
        let undo = Undo(delete: text.count, retype: replaced ?? "")
        self.text = nil
        replaced = nil
        return undo
    }

    /// Whether the cursor is still straight after the dictation, so the undo button shows.
    public func canUndo(before: String?) -> Bool {
        guard let text, let before else { return false }
        return before.hasSuffix(text) || (before.count >= 4 && !before.contains("\n") && text.hasSuffix(before))
    }
}

/// How long the microphone stays ready after the last dictation (SPEC.md 9.3), chosen in the
/// app's Settings. Longer means fewer trips to the app from the keyboard, with the orange dot
/// showing all the while and a little more battery used.
public enum MicReady: String, CaseIterable, Sendable {
    case tenMinutes, oneHour, untilOff

    /// Where a new copy starts.
    public static let standard = MicReady.tenMinutes

    /// Nil: until it's turned off.
    public var limit: TimeInterval? {
        switch self {
        case .tenMinutes: 10 * 60
        case .oneHour: 60 * 60
        case .untilOff: nil
        }
    }

    /// In the Settings choice.
    public var name: String {
        switch self {
        case .tenMinutes: "10 minutes"
        case .oneHour: "1 hour"
        case .untilOff: "Until I turn it off"
        }
    }

    /// Home, while a session is on. It says the mic is ready, as the getting-ready card and the
    /// keyboard say to wait until the app says Ready.
    public var homeLine: String {
        switch self {
        case .tenMinutes: "Mic ready in the keyboard until 10 minutes after you last talk."
        case .oneHour: "Mic ready in the keyboard until an hour after you last talk."
        case .untilOff: "Mic ready in the keyboard until you turn it off."
        }
    }

    /// The end of the first run, with the keyboard's session on.
    public var firstRunLine: String {
        switch self {
        case .tenMinutes: "Your mic stays ready for 10 minutes. Go try it in Messages."
        case .oneHour: "Your mic stays ready for an hour. Go try it in Messages."
        case .untilOff: "Your mic stays ready until you turn it off. Go try it in Messages."
        }
    }

    /// The saved choice, or where a new copy starts.
    public init(saved: String?) {
        self = saved.flatMap(MicReady.init(rawValue:)) ?? .standard
    }
}

/// A keyboard session: the microphone stays on so Talk works without opening
/// the app each time. It ends a while after the last dictation (MicReady), or never by itself.
public struct PhoneSession: Equatable, Sendable {
    /// While the speech model gets ready for a dictation that has finished.
    public static let idleLimit: TimeInterval = 10 * 60
    /// A recording stops by itself after this long.
    public static let longestRecording: TimeInterval = 15 * 60

    public private(set) var lastUsed: Date?
    /// How long it stays on after the last dictation; nil until it's turned off.
    public var keepFor: TimeInterval?

    public init(keepFor: TimeInterval? = MicReady.standard.limit) {
        self.keepFor = keepFor
    }

    public var isOn: Bool { lastUsed != nil }
    /// Nil when it's off, or on until it's turned off.
    public var endsAt: Date? {
        guard let keepFor else { return nil }
        return lastUsed?.addingTimeInterval(keepFor)
    }

    public mutating func start(at now: Date) { lastUsed = now }
    public mutating func used(at now: Date) { if isOn { lastUsed = now } }
    public mutating func end() { lastUsed = nil }

    /// Never ends in the middle of listening or writing.
    public func shouldEnd(at now: Date, phase: DictationPhase) -> Bool {
        guard let endsAt, phase == .idle else { return false }
        return now >= endsAt
    }
}

/// The keyboard's letters page (SPEC.md 9.2): the shift key, and a capital by itself at the
/// start of a sentence, as on Apple's keyboard. Never keeps what was typed.
public struct LetterKeys: Equatable, Sendable {
    /// Off; on for the next letter only; or caps lock.
    public enum Shift: Equatable, Sendable { case off, once, locked }

    /// What the text box asks for (UIKit's autocapitalisation, without UIKit).
    public enum Capitals: Equatable, Sendable { case none, words, sentences, all }

    /// Two taps of shift closer together than this turn caps lock on.
    public static let doubleTap: TimeInterval = 0.35

    public private(set) var shift = Shift.off
    private var lastShiftTap: Date?

    public init() {}

    /// Tap: off to one capital, one capital to off, caps lock to off. A quick second tap
    /// turns caps lock on, whatever the first did; one that ends caps lock doesn't start a pair.
    public mutating func tapShift(at now: Date) {
        if let last = lastShiftTap, now.timeIntervalSince(last) < Self.doubleTap {
            shift = .locked
            lastShiftTap = nil
            return
        }
        let wasLocked = shift == .locked
        shift = shift == .off ? .once : .off
        lastShiftTap = wasLocked ? nil : now
    }

    /// The letter as it should be typed; one capital is used up.
    public mutating func type(_ letter: String) -> String {
        lastShiftTap = nil
        guard shift != .off else { return letter }
        if shift == .once { shift = .off }
        return letter.uppercased()
    }

    /// Swiped words as they should be typed; one capital is used up. Straight after a full
    /// stop, the space that goes in first makes it a new sentence.
    public mutating func type(words: [String], before: String? = nil, capitals: Capitals = .none) -> [String] {
        lastShiftTap = nil
        if capitals == .all { return words.map { $0.uppercased() } }
        if shift == .off, let before, !Tidy.spaceInFront(of: "a", after: before).isEmpty, Self.wantsCapital(before: before + " ", capitals: capitals) { shift = .once }
        switch shift {
        case .off: return words
        case .locked: return words.map { $0.uppercased() }
        case .once:
            shift = .off
            return words.map(Autocorrect.capitalised)
        }
    }

    /// After typing, deleting or the cursor moving: a capital by itself where the text box
    /// wants one. Caps lock stays on until shift is tapped.
    public mutating func textChanged(before: String?, capitals: Capitals) {
        lastShiftTap = nil
        guard shift != .locked else { return }
        shift = Self.wantsCapital(before: before, capitals: capitals) ? .once : .off
    }

    /// Whether the next letter starts with a capital by itself. Nothing before the cursor (or
    /// nothing iOS will say) counts as the start.
    public static func wantsCapital(before: String?, capitals: Capitals) -> Bool {
        let before = before ?? ""
        switch capitals {
        case .none: return false
        case .all: return true
        case .words: return before.isEmpty || before.last!.isWhitespace
        case .sentences:
            if before.isEmpty || before.last!.isNewline { return true }
            guard before.last!.isWhitespace else { return false }
            let trimmed = before.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let end = trimmed.last else { return true }
            return ".?!".contains(end)
        }
    }
}
