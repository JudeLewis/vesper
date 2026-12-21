import Foundation

/// The iPhone keyboard while you talk (SPEC.md 9.2): the keys give way to a dusk sky, with the
/// Milky Way rolling along with your voice.
public enum Listening {
    public enum Screen: Equatable, Sendable { case listening, writing }

    /// What's shown in place of the keys, or nil for the keys. Waiting for the speech model to get
    /// ready can take minutes, so the keys stay for that.
    public static func screen(in state: KeyboardState) -> Screen? {
        switch state {
        case .listening: .listening
        case .writing(nil): .writing
        case .needsFullAccess, .needsApp, .ready, .writing: nil
        }
    }

    /// What's at the top, between ✕ and ✓.
    public enum Top: Equatable, Sendable {
        /// The Whisper button (3.4).
        case whisper
        /// Command Mode's "Say what to do", with ✨.
        case command
        /// A few seconds' message, such as what went wrong.
        case note(String)
        /// Nothing while it's written out, as nothing there can be tapped.
        case nothing
    }

    public static let commandPrompt = "Say what to do"

    /// The Whisper button while you dictate; a message, when there is one, so it can be read.
    public static func top(_ screen: Screen, command: Bool, note: String?) -> Top {
        if let note { return .note(note) }
        switch screen {
        case .writing: return .nothing
        case .listening: return command ? .command : .whisper
        }
    }

    /// The small line at the bottom, after a glowing dot, beside the globe: what Vesper's doing.
    public static func status(_ screen: Screen, command: Bool) -> String {
        switch screen {
        case .listening: "Listening"
        case .writing: command ? "Thinking" : "Writing"
        }
    }

    /// Each is a sound file of that name.
    /// `ready`: once the voice model is ready after a wait of some seconds (SPEC.md 9.1).
    public enum Sound: String, CaseIterable, Sendable { case start, stop, ready }

    /// The sound for a change. `was` is nil when the keyboard has only just come up, so whatever
    /// it finds isn't news. Nothing for a recording thrown away.
    public static func sound(from was: KeyboardState?, to now: KeyboardState) -> Sound? {
        switch (was, now) {
        case (nil, _), (.listening, .listening): nil
        case (_, .listening): .start
        case (.listening, .writing): .stop
        default: nil
        }
    }

    /// The end of what's been said so far, whole words only, to fit on two lines.
    public static func lastWords(of text: String, limit: Int = 80) -> String {
        let words = text.split(whereSeparator: \.isWhitespace)
        var kept: [Substring] = []
        var length = 0
        for word in words.reversed() {
            length += word.count + (kept.isEmpty ? 0 : 1)
            guard length <= limit || kept.isEmpty else { break }
            kept.insert(word, at: 0)
        }
        return (kept.count < words.count ? "\u{2026}" : "") + kept.joined(separator: " ")
    }
}

/// What the Dynamic Island and the Lock Screen show while the microphone is on (SPEC.md 9.3).
public struct IslandGlance: Codable, Hashable, Sendable {
    public var phase: DictationPhase
    /// When this recording began.
    public var since: Date?
    /// When the microphone goes off by itself; nil if it stays on until it's turned off.
    public var endsAt: Date?

    /// It's told again this often while nothing changes, so it can go stale soon after iOS
    /// closes the app, however long the microphone stays ready.
    public static let freshFor: TimeInterval = 15 * 60
    /// How long before going stale it's told again.
    public static let renewBefore: TimeInterval = 5 * 60

    /// Nil when the microphone is off.
    public init?(session: PhoneSession, phase: DictationPhase, since: Date?) {
        guard session.isOn else { return nil }
        self.phase = phase
        self.since = phase == .recording ? since : nil
        self.endsAt = session.endsAt
    }

    /// If the app hasn't said anything newer by then, iOS has closed it and the microphone is off.
    public func stale(saidAt now: Date) -> Date {
        switch phase {
        case .idle: min(endsAt ?? .distantFuture, now.addingTimeInterval(Self.freshFor)).addingTimeInterval(30)
        case .recording: (since ?? now).addingTimeInterval(PhoneSession.longestRecording + 30)
        // Long enough for the speech model to get ready first.
        case .transcribing: now.addingTimeInterval(PhoneSession.idleLimit)
        }
    }

    /// Unchanged, but close to going stale while the app is still running: said again, with a
    /// later stale time. Not when that time wouldn't move, as near the end of a session.
    public func shouldRenew(staleAt: Date, now: Date) -> Bool {
        now >= staleAt.addingTimeInterval(-Self.renewBefore) && stale(saidAt: now) > staleAt
    }
}
