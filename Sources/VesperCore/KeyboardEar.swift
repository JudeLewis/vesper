import Foundation

// Listening in the keyboard (SPEC.md 9.8): a test, only in the build made for it. The keyboard
// listens and writes by itself, so there's no jump to the app. If it can't, the mic works as usual.

public enum KeyboardEar {
    public enum Phase: Equatable, Sendable {
        /// Not in this build, turned off, or it went wrong: the mic works as usual.
        case off
        /// The speech model is loading in the keyboard for the first time since an update.
        case gettingReady
        case ready
        case listening
        case writing
    }

    /// What the keyboard shows: its own listening, over whatever the app is doing.
    public static func state(app: KeyboardState, ear: Phase) -> KeyboardState {
        switch (ear, app) {
        case (_, .needsFullAccess): .needsFullAccess
        case (.listening, _): .listening
        case (.writing, _): .writing(preparing: nil)
        case (.ready, .needsApp): .ready(preparing: nil)
        default: app
        }
    }

    /// Whether a tap on the mic is for the keyboard's own listening. With a session on, the app
    /// already has the microphone, so it goes to the app.
    public static func takesTap(app: KeyboardState, ear: Phase) -> Bool {
        switch ear {
        case .listening: true
        case .ready: app == .needsApp
        case .off, .gettingReady, .writing: false
        }
    }
}

/// iOS closes a keyboard that uses too much memory, without warning. So the keyboard makes a note
/// before loading or using the speech model, and crosses it out afterwards: a note still there
/// next time means it was closed midway, and after two of those it stops trying.
public struct KeyboardEarNote: Codable, Equatable, Sendable {
    public static let tries = 2

    public private(set) var build: String
    /// The speech model is in use.
    public private(set) var busy = false
    public private(set) var closedMidway = 0
    /// The model that has loaded in this build, so it will be quick from now on.
    public private(set) var prepared: String?

    public init(build: String) { self.build = build }

    public var isOff: Bool { closedMidway >= Self.tries }

    /// The keyboard has been opened. Each new build starts afresh.
    public mutating func opened(build: String) {
        guard build == self.build else {
            self = KeyboardEarNote(build: build)
            return
        }
        if busy { closedMidway += 1 }
        busy = false
    }

    public mutating func started() { busy = true }

    public mutating func loaded(_ model: String) { prepared = model }

    /// Done, or the keyboard was put away: whatever happens next isn't the model's fault.
    public mutating func stopped() { busy = false }

    /// A whole dictation worked.
    public mutating func worked() {
        busy = false
        closedMidway = 0
    }
}

/// The app's choices, for the keyboard's own dictations.
public struct KeyboardEarSettings: Codable, Equatable, Sendable {
    public var on: Bool
    /// The speech model's name, once its files are in the shared folder.
    public var model: String?
    public var words: [WordEntry]
    public var snippets: [Snippet]
    public var british: Bool
    public var aiTidy: Bool
    public var fixCorrections: Bool
    public var whisper: Bool

    public init(
        on: Bool, model: String?, words: [WordEntry], snippets: [Snippet], british: Bool, aiTidy: Bool, fixCorrections: Bool, whisper: Bool
    ) {
        self.on = on
        self.model = model
        self.words = words
        self.snippets = snippets
        self.british = british
        self.aiTidy = aiTidy
        self.fixCorrections = fixCorrections
        self.whisper = whisper
    }
}

/// Sound from the keyboard's listening page: 16-bit samples, as text.
public enum KeyboardEarSound {
    public static func samples(_ base64: String) -> [Float]? {
        guard let data = Data(base64Encoded: base64), data.count.isMultiple(of: 2) else { return nil }
        return data.withUnsafeBytes { bytes in
            (0..<data.count / 2).map { Float(Int16(littleEndian: bytes.loadUnaligned(fromByteOffset: $0 * 2, as: Int16.self))) / 32_768 }
        }
    }

    /// Loudness, 0 to about 1, for the moving bars, as for the app's own microphone.
    public static func level(_ samples: [Float]) -> Float {
        guard !samples.isEmpty else { return 0 }
        return min(1, (samples.reduce(0) { $0 + $1 * $1 } / Float(samples.count)).squareRoot() * 8)
    }
}
