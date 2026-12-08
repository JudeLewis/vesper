import Foundation

/// The Milky Way in the app's skies (SPEC.md 9.1): where each star is, and how the band follows
/// your voice. Places are 0 to 1 across and down.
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
