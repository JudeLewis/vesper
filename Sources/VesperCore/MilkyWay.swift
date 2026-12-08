import Foundation

/// The Milky Way that moves as you talk (SPEC.md 9.2): where each star is, and how the band
/// follows your voice. Places are 0 to 1 across and down.
public struct MilkyWay: Sendable {
    public enum Tint: CaseIterable, Sendable { case white, peach, lilac }

    public struct Star: Equatable, Sendable {
        public let across: Double
        /// How far from the middle of the band: -1 (above) to 1 (below), most of them near 0.
        public let spread: Double
        /// 0.5 to 1.
        public let size: Double
        public let tint: Tint
        let brightness: Double
        let drift: Double
    }

    public let stars: [Star]

    /// The same stars each time.
    public init(stars count: Int) {
        var seed: UInt64 = 77
        func random() -> Double {
            seed = seed &* 48_271 % 2_147_483_647
            return Double(seed) / 2_147_483_647
        }
        stars = (0..<max(0, count)).map { number in
            // Spread evenly across, then nudged, so there are no gaps.
            let across = (Double(number) + random()) / Double(max(1, count))
            let spread = random() + random() - 1, size = 0.5 + random() * 0.5, colour = random()
            return Star(across: across, spread: spread, size: size, tint: colour < 0.3 ? .peach : colour > 0.8 ? .lilac : .white,
                        brightness: 0.6 + random() * 0.4, drift: random() * 2 * .pi)
        }
    }

    /// How long ago the voice was heard by the part of the band this far across: it starts in the
    /// middle and runs out to the ends.
    public static func delay(_ across: Double) -> Double { abs(across - 0.5) }

    /// How far down the middle of the band is, `time` seconds in, for a voice this loud (0 to 1).
    public static func wave(_ across: Double, time: Double, loudness: Double) -> Double {
        // Steadier towards the ends.
        let swing = pow(max(0, sin(.pi * min(1, max(0, across)))), 0.8)
        return 0.47 + swing * (0.02 + 0.18 * loudness) * sin(across * 6.2 - time * 2.1)
    }

    /// How far down a star is.
    public static func down(_ star: Star, time: Double, loudness: Double) -> Double {
        wave(star.across, time: time, loudness: loudness) + star.spread * abs(star.spread) * (0.08 + 0.2 * loudness) + sin(time * 0.9 + star.drift) * 0.006
    }

    /// In points.
    public static func radius(_ star: Star, loudness: Double) -> Double { 0.35 + 1.25 * pow(star.size, 3) + 0.3 * loudness }

    /// Brightest in the middle of the band, and twinkling.
    public static func opacity(_ star: Star, time: Double) -> Double {
        (0.95 - 0.7 * min(1, abs(star.spread))) * star.brightness * (0.75 + 0.25 * sin(time * 2 + star.drift * 4))
    }
}

/// How loud the voice is and has just been, 0 to 1, smoothed so the band glides: quick to swell, slow
/// to settle. Loudness is judged as ears do, against how loud this voice and this room have been, so
/// a quiet voice moves it as much as a loud one.
public struct HeardVoice: Sendable {
    private static let memory = 1.0
    /// In decibels: the quietest room, the loudest a level can say, and the least between silence
    /// and a voice.
    private static let quietest = -60.0, loudest = -18.0, leastRange = 18.0
    /// What counts as a voice at first, and the quietest that ever does.
    private static let startingVoice = -28.0, quietestVoice = -36.0

    private var past: [(time: Double, loudness: Double)] = []
    private var voice = Self.startingVoice
    private var room = -50.0

    public init() {}

    /// `level` is as MonoMix gives it.
    public mutating func hear(_ level: Float, at time: Double) {
        guard let last = past.last else {
            past = [(time, 0)]
            return
        }
        guard time > last.time else { return }
        let target = judged(level, after: min(time - last.time, 0.2))
        let pace = target > last.loudness ? 0.07 : 0.3
        past.append((time, last.loudness + (target - last.loudness) * (1 - exp(-(time - last.time) / pace))))
        // One from before the limit is kept, for what was heard exactly that long ago.
        if let first = past.lastIndex(where: { $0.time < time - Self.memory }), first > 0 { past.removeFirst(first) }
    }

    private mutating func judged(_ level: Float, after seconds: Double) -> Double {
        // No sound yet says nothing about the room.
        guard level > 0 else { return 0 }
        let sound = min(Self.loudest, max(Self.quietest, 20 * log10(Double(level) / 8)))
        // The loudest lately, forgotten slowly; the quietest lately, the same.
        voice = max(sound, max(Self.quietestVoice, voice - 1.5 * seconds))
        room = min(sound, room + 1 * seconds, voice - Self.leastRange)
        return min(1, max(0, (sound - room - 4) / (voice - room - 4)))
    }

    /// How loud it was `ago` seconds before the last sound heard.
    public func loudness(_ ago: Double) -> Double {
        guard let last = past.last else { return 0 }
        let time = last.time - ago
        return (past.last { $0.time <= time } ?? past[0]).loudness
    }
}
