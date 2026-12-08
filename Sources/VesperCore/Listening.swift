import Foundation

/// The iPhone keyboard while you talk (SPEC.md 9.2): the keys give way to the logo's dusk sky,
/// with its starlings following your voice.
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

    /// Each is a sound file of that name.
    public enum Sound: String, CaseIterable, Sendable { case start, stop }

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
    /// When the microphone goes off by itself.
    public var endsAt: Date

    /// Nil when the microphone is off.
    public init?(session: PhoneSession, phase: DictationPhase, since: Date?) {
        guard let endsAt = session.endsAt else { return nil }
        self.phase = phase
        self.since = phase == .recording ? since : nil
        self.endsAt = endsAt
    }

    /// If the app hasn't said anything newer by then, iOS has closed it and the microphone is off.
    public func stale(saidAt now: Date) -> Date {
        switch phase {
        case .idle: endsAt.addingTimeInterval(30)
        case .recording: (since ?? now).addingTimeInterval(PhoneSession.longestRecording + 30)
        // Long enough for the speech model to get ready first.
        case .transcribing: now.addingTimeInterval(PhoneSession.idleLimit)
        }
    }
}
