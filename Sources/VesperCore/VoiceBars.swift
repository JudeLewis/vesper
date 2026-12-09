import CoreGraphics
import Foundation

// The bars that move with your voice (SPEC.md 9.2): how loud each moment of sound is, how that's
// passed from the app to the keyboard, and how tall each bar is. Home's stars use it too.

/// The last second or so of sound, as how loud each fiftieth of a second was, in decibels. Never
/// the sound itself.
public struct SoundTail: Equatable, Sendable {
    public static let perSecond = 50.0
    /// How many moments are kept.
    public static let length = 64
    /// No sound at all.
    public static let silence: Float = -70

    /// Which recording it is: a new one starts the bars afresh.
    public private(set) var recording: Int64
    /// How many moments there have been in this recording.
    public private(set) var count: Int64 = 0
    /// The newest, oldest first.
    public private(set) var decibels: [Float] = []

    public init(recording: Int64 = 0) { self.recording = recording }

    public mutating func add(_ new: [Float]) {
        count += Int64(new.count)
        decibels = Array((decibels + new).suffix(Self.length))
    }

    /// For the shared folder: the recording, the count, then the moments, always the same size.
    public var data: Data {
        var data = Data(capacity: Self.bytes)
        withUnsafeBytes(of: recording.littleEndian) { data.append(contentsOf: $0) }
        withUnsafeBytes(of: count.littleEndian) { data.append(contentsOf: $0) }
        let padded = Array(repeating: Self.silence, count: Self.length - decibels.count) + decibels
        for value in padded { withUnsafeBytes(of: value.bitPattern.littleEndian) { data.append(contentsOf: $0) } }
        return data
    }

    public static let bytes = 16 + length * 4

    public init?(_ data: Data) {
        guard data.count == Self.bytes else { return nil }
        let (recording, count, moments) = data.withUnsafeBytes { bytes in
            (Int64(littleEndian: bytes.loadUnaligned(fromByteOffset: 0, as: Int64.self)),
             Int64(littleEndian: bytes.loadUnaligned(fromByteOffset: 8, as: Int64.self)),
             (0..<Self.length).map { Float(bitPattern: UInt32(littleEndian: bytes.loadUnaligned(fromByteOffset: 16 + $0 * 4, as: UInt32.self))) })
        }
        guard count >= 0, moments.allSatisfy(\.isFinite) else { return nil }
        self.recording = recording
        self.count = count
        decibels = Array(moments.suffix(Int(min(count, Int64(Self.length)))))
    }
}

/// The tail as a small file in the folder the app and keyboard share: written as each bit of sound
/// comes in, and read for each frame the keyboard draws. Kept open, so both cost next to nothing.
public final class SoundFile: Sendable {
    private let file: Int32

    public init?(in folder: URL, writing: Bool) {
        file = open(folder.appending(path: "sound.dat").path, writing ? O_WRONLY | O_CREAT : O_RDONLY, 0o644)
        if file < 0 { return nil }
    }

    deinit { close(file) }

    public func save(_ tail: SoundTail) {
        tail.data.withUnsafeBytes { _ = pwrite(file, $0.baseAddress, $0.count, 0) }
    }

    public func read() -> SoundTail? {
        var data = Data(count: SoundTail.bytes)
        let got = data.withUnsafeMutableBytes { pread(file, $0.baseAddress, $0.count, 0) }
        return got == SoundTail.bytes ? SoundTail(data) : nil
    }
}

/// Turns the microphone's samples into moments of loudness.
public struct SoundMeter: Sendable {
    public private(set) var tail: SoundTail
    private var sum: Float = 0
    private var samples = 0

    public init(recording: Int64 = 0) { tail = SoundTail(recording: recording) }

    /// Samples left over wait for the next lot.
    public mutating func hear(_ new: [Float], rate: Double) {
        let window = Int(rate / SoundTail.perSecond)
        guard window > 0 else { return }
        var moments: [Float] = []
        for sample in new {
            sum += sample * sample
            samples += 1
            if samples >= window {
                moments.append(max(SoundTail.silence, 10 * log10(sum / Float(samples) + 1e-12)))
                sum = 0
                samples = 0
            }
        }
        if !moments.isEmpty { tail.add(moments) }
    }
}

/// How loud the voice is and has just been, 0 to 1, as ears judge it: against how loud this voice
/// and this room have been, so a quiet voice moves the bars as much as a loud one, and silence is
/// flat. Quick enough to show each syllable.
public struct VoiceLoudness: Sendable {
    /// In seconds: how fast it rises and falls, and how much is remembered.
    private static let up = 0.022, down = 0.11, memory = 1.5
    /// In decibels: the quietest that counts as a voice, how far below the voice still shows, how
    /// far above the room it has to be, and the least between the two.
    private static let quietestVoice = -44.0, range = 24.0, aboveRoom = 7.0, gap = 16.0

    private var voice = -30.0
    private var room = -55.0
    /// Newest last, one for each moment.
    private var past: [Double] = []

    public init() {}

    public mutating func hear(_ decibels: Float) {
        let step = 1 / SoundTail.perSecond
        var target = 0.0
        // No sound at all says nothing about the room.
        if decibels > SoundTail.silence {
            let sound = Double(decibels)
            // The loudest lately and the quietest lately, each forgotten slowly.
            voice = max(sound, max(Self.quietestVoice, voice - 2.5 * step))
            room = min(sound, room + 1.5 * step, voice - Self.gap)
            if sound >= room + Self.aboveRoom { target = pow(min(1, max(0, (sound - voice + Self.range) / Self.range)), 1.9) }
        }
        let last = past.last ?? 0
        past.append(last + (target - last) * (1 - exp(-step / (target > last ? Self.up : Self.down))))
        let most = Int(Self.memory * SoundTail.perSecond) + 2
        if past.count > most { past.removeFirst(past.count - most) }
    }

    /// How loud it was this many seconds before the newest moment.
    public func loudness(_ ago: Double) -> Double {
        let place = Double(past.count - 1) - max(0, ago) * SoundTail.perSecond
        guard place >= 0 else { return 0 }
        let before = Int(place), after = min(past.count - 1, before + 1)
        return past[before] + (past[after] - past[before]) * (place - Double(before))
    }
}

/// Plays the sound at its own speed. It comes a few moments at a time, which would look jerky.
public struct VoicePlayer: Sendable {
    /// Further behind than this many moments, it jumps forward.
    private static let furthest = 12.0

    public private(set) var voice = VoiceLoudness()
    private var recording: Int64?
    /// How many moments have been played, and how far it is to the next.
    private var played: Int64 = 0
    private var ahead = 0.0
    private var time: Double?

    public init() {}

    /// Called for each frame, with the newest sound and the time in seconds.
    public mutating func play(_ tail: SoundTail, at now: Double) {
        if tail.recording != recording || tail.count < played {
            self = VoicePlayer()
            recording = tail.recording
            // Joined part way through: only what's still there can be played.
            played = max(0, tail.count - 1)
        }
        let passed = time.map { min(0.2, max(0, now - $0)) } ?? 0
        time = now
        var due = ahead + passed * SoundTail.perSecond
        let waiting = Double(tail.count - played)
        if waiting - due > Self.furthest { due = waiting - Self.furthest / 2 }
        // Nothing new yet: it holds where it is.
        let whole = Int64(min(due, waiting))
        ahead = min(1, due - Double(whole))
        let first = tail.count - Int64(tail.decibels.count)
        for number in played..<(played + whole) where number >= first { voice.hear(tail.decibels[Int(number - first)]) }
        played += whole
    }

    /// How loud it was this many seconds ago.
    public func loudness(_ ago: Double) -> Double { voice.loudness(ago - ahead / SoundTail.perSecond) }
}

/// The bars themselves.
public enum VoiceBars {
    public static let count = 31
    /// The sound starts in the middle and takes this long, in seconds, to reach the ends.
    public static let travel = 0.75

    /// How far across each is, 0 to 1.
    public static let places = (0..<count).map { Double($0) / Double(count - 1) }

    /// Not all the same height, so they look like a voice.
    private static let heights: [Double] = {
        var seed: UInt64 = 77
        return (0..<count).map { _ in
            seed = seed &* 48_271 % 2_147_483_647
            return 0.66 + 0.34 * Double(seed) / 2_147_483_647
        }
    }()

    /// How tall each is, 0 (a dot) to 1, for a voice that was `loudness` so many seconds ago.
    /// With Reduce Motion nothing travels: they all rise and fall where they are.
    public static func heights(still: Bool = false, loudness: (Double) -> Double) -> [Double] {
        zip(places, heights).map { place, height in
            let out = abs(2 * place - 1)
            return loudness(still ? 0 : out * travel) * (1 - 0.72 * pow(out, 1.6)) * height
        }
    }

    /// While it's writing: a small ripple from the middle out.
    public static func ripple(at time: Double, still: Bool = false) -> [Double] {
        places.map { place in
            let out = abs(2 * place - 1)
            return still ? 0.06 : 0.14 * pow(max(0, sin(time * 5 - out * 5)), 2) * (1 - 0.6 * out)
        }
    }
}

extension VoiceBars {
    /// Where each bar goes in a space this size: `width` wide, rounded, centred on the middle line,
    /// and at most `tallest` above and below it. Silence is a row of dots. A space too small, as a
    /// keyboard's is the first time it's drawn, still gets dots rather than nothing.
    public static func frames(_ heights: [Double], in size: CGSize, width: Double = 6, margin: Double = 22,
                              tallest: Double = 71) -> [CGRect] {
        guard !heights.isEmpty else { return [] }
        let across = max(Double(size.width), margin * 2 + width * Double(heights.count))
        let middle = max(Double(size.height), width) / 2
        let reach = max(width / 2, min(tallest, middle))
        let gap = heights.count > 1 ? (across - margin * 2) / Double(heights.count - 1) : 0
        return heights.enumerated().map { number, height in
            let height = height.isFinite ? min(max(height, 0), 1) : 0
            let half = width / 2 + height * (reach - width / 2)
            return CGRect(x: margin + Double(number) * gap - width / 2, y: middle - half, width: width, height: half * 2)
        }
    }

    /// How the bars went in one dictation, for the keyboard's trace (SPEC.md 9.2): only how many
    /// times they were drawn, never the sound. Fewer than five a second and they looked still.
    public struct Drawn: Sendable {
        public private(set) var frames = 0
        private let began: Double

        public init(at now: Double) { began = now }

        public mutating func drew() { frames += 1 }

        public func line(at now: Double) -> String {
            let seconds = max(0, now - began)
            let drawn = "drawn \(frames) time\(frames == 1 ? "" : "s") in \(String(format: "%.1f", seconds)) s"
            if seconds >= 1, Double(frames) < seconds * 5 { return "the bars didn\u{2019}t move: " + drawn }
            return "the bars moved: " + drawn
        }
    }
}
