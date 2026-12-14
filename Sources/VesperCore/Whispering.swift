import Foundation

/// Whisper mode (SPEC.md 3.4): Automatic to start with, Always or Off.
public enum WhisperMode: String, CaseIterable, Codable, Sendable {
    /// Made louder only once Vesper hears a whisper (14 Dec 2026).
    case automatic
    /// Every recording made louder, as the old switch did.
    case always
    case off

    public var name: String {
        switch self {
        case .automatic: "Automatic"
        case .always: "Always"
        case .off: "Off"
        }
    }

    /// The line under each choice, on the Mac's menu and in the iPhone's Settings.
    public var line: String {
        switch self {
        case .automatic: "Louder when Vesper hears you whisper"
        case .always: "Every dictation made louder"
        case .off: "Never made louder"
        }
    }

    /// From the saved choice, or from the on/off switch there was before 14 Dec 2026: on is
    /// Always, and off becomes Automatic, as the switch was easy to miss.
    public static func saved(_ raw: String?, oldSwitch: Bool) -> WhisperMode {
        raw.flatMap(WhisperMode.init(rawValue:)) ?? (oldSwitch ? .always : .automatic)
    }

    /// Whether this recording is made louder: Always, or Automatic once a whisper's been heard.
    /// `turnedOff` is the keyboard's "Whispering" tapped, for this dictation only.
    public func boosts(whispering: Bool, turnedOff: Bool = false) -> Bool {
        guard !turnedOff else { return false }
        switch self {
        case .automatic: return whispering
        case .always: return true
        case .off: return false
        }
    }

    /// Whether "Whispering" shows, on the Mac's pill or the iPhone keyboard: only when Automatic
    /// heard it, as on Always it's what was asked for.
    public func shows(whispering: Bool, turnedOff: Bool = false) -> Bool {
        self == .automatic && whispering && !turnedOff
    }

    /// How many samples at the start to leave out when judging how loud to make it: the start
    /// sound's, on Automatic. Always judges the whole recording, as it did before Automatic, since
    /// a voice loud at the start would be clipped by a level set from the rest.
    public func judgedAfter(startSound: Int) -> Int { self == .automatic ? startSound : 0 }
}

/// Tells a whisper from a voice as a recording comes in (SPEC.md 3.4). A voice hums: the vocal
/// cords open and close 70 to 300 times a second, so its sound repeats itself at that pitch. A
/// whisper is breath alone, so it doesn't. Speech is only what rises well above the room's own
/// sound, so a quiet room, hiss or a fan is never taken for a whisper (boosting those can turn
/// them into words). Most of that speech without a hum is a whisper.
public struct WhisperEar: Sendable {
    /// Heard so far: whispering, by the rules below. It turns on below `whisperShare` and only off
    /// again above `voiceShare`, so it doesn't flicker on the keyboard.
    public private(set) var isWhispering = false

    /// Speech heard so far, in seconds.
    public var speechSeconds: Double { Double(speechFrames) * frameSeconds }
    /// Of that speech, the share that hums like a voice, from 0 to 1 (`--whispering` shows it).
    public private(set) var humming = 0.0

    /// Enough speech to judge by. Real dictations often start with a breath or an "s", which
    /// don't hum: at 0.6 seconds one read as 15% hum (a whisper), and by 1.2 seconds none of 20
    /// real ones was below 41% (14 Dec 2026).
    static let enoughSpeech = 1.2
    /// Of the speech, this share or less hums: whispering. Above `voiceShare`: a voice again.
    static let whisperShare = 0.2
    static let voiceShare = 0.35
    /// How far above the room's sound (its quietest tenth) speech must be, in decibels.
    static let aboveRoom: Float = 12
    /// Quieter than this is silence, however quiet the room (decibels below full scale).
    static let quietest: Float = -75
    /// How alike the sound is to itself one pitch period later, from 0 to 1, to count as a hum.
    static let hum: Float = 0.6

    private let step: Int
    private let frameLength: Int
    private let lags: ClosedRange<Int>
    private let frameSeconds: Double
    /// Samples averaged so far towards the next slower one, and how many.
    private var sum: Float = 0
    private var summed = 0
    /// Rumble below a voice's pitch (traffic, a hand on the phone) is taken out first, as it
    /// repeats itself too and would sound like a hum: two gentle filters, and what they last saw.
    private let rumble: Float
    private var lows: (Float, Float, Float, Float) = (0, 0, 0, 0)
    private var frame: [Float] = []
    /// Each frame's loudness in decibels, and whether it hums.
    private var levels: [Float] = []
    private var hums: [Bool] = []
    /// How many frames were at each whole decibel, from -140 to 0, for the room's sound.
    private var counts = [Int](repeating: 0, count: 141)
    private var speechFrames = 0

    public init(sampleRate: Double) {
        // A microphone that hasn't started says 0.
        let sampleRate = sampleRate > 0 ? sampleRate : 16_000
        // About 8,000 samples a second is plenty for a voice's pitch, and quick to look through.
        step = max(1, Int((sampleRate / 8000).rounded()))
        let rate = sampleRate / Double(step)
        rumble = Float(1 / (1 + 2 * Double.pi * 150 / rate))
        frameLength = max(64, Int(rate * 0.04))
        frameSeconds = Double(frameLength) / rate
        let shortest = max(2, Int(rate / 300)), longest = min(frameLength - 16, Int(rate / 70))
        lags = shortest...max(shortest, longest)
        frame.reserveCapacity(frameLength)
    }

    /// A recording, whole: whether it's a whisper.
    public static func hears(_ samples: [Float], sampleRate: Double) -> Bool {
        var ear = WhisperEar(sampleRate: sampleRate)
        ear.hear(samples)
        return ear.isWhispering
    }

    /// The next stretch of the recording.
    public mutating func hear(_ samples: some Sequence<Float>) {
        var added = false
        for sample in samples {
            sum += sample
            summed += 1
            guard summed == step else { continue }
            frame.append(withoutRumble(sum / Float(step)))
            sum = 0
            summed = 0
            if frame.count == frameLength {
                measure()
                frame.removeAll(keepingCapacity: true)
                added = true
            }
        }
        if added { judge() }
    }

    private mutating func withoutRumble(_ x: Float) -> Float {
        let first = rumble * (lows.1 + x - lows.0)
        let second = rumble * (lows.3 + first - lows.2)
        lows = (x, first, first, second)
        return second
    }

    private mutating func measure() {
        let mean = frame.reduce(0, +) / Float(frameLength)
        let x = frame.map { $0 - mean }
        let energy = x.reduce(0) { $0 + $1 * $1 }
        let level = 10 * log10(energy / Float(frameLength) + 1e-14)
        levels.append(level)
        counts[min(140, max(0, Int((level + 140).rounded())))] += 1
        hums.append(Self.likeness(x, lags: lags) >= Self.hum)
    }

    /// How alike the frame is to itself one period later, at the most alike pitch.
    static func likeness(_ x: [Float], lags: ClosedRange<Int>) -> Float {
        var best: Float = 0
        for lag in lags where lag < x.count {
            var both: Float = 0, first: Float = 0, second: Float = 0
            for index in 0..<(x.count - lag) {
                let a = x[index], b = x[index + lag]
                both += a * b
                first += a * a
                second += b * b
            }
            guard first > 0, second > 0 else { continue }
            best = max(best, both / (first * second).squareRoot())
        }
        return best
    }

    private mutating func judge() {
        let room = Float(quietestTenth() - 140)
        let speech = max(room + Self.aboveRoom, Self.quietest)
        var frames = 0, hummingFrames = 0
        for (level, hums) in zip(levels, hums) where level >= speech {
            frames += 1
            if hums { hummingFrames += 1 }
        }
        speechFrames = frames
        humming = frames > 0 ? Double(hummingFrames) / Double(frames) : 0
        guard speechSeconds >= Self.enoughSpeech else { return }
        if isWhispering, humming > Self.voiceShare { isWhispering = false }
        if !isWhispering, humming <= Self.whisperShare { isWhispering = true }
    }

    /// The loudness of the quietest tenth of the frames, in whole decibels above -140.
    private func quietestTenth() -> Int {
        let wanted = max(1, levels.count / 10)
        var seen = 0
        for (index, count) in counts.enumerated() {
            seen += count
            if seen >= wanted { return index }
        }
        return 0
    }
}
