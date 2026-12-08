import Foundation

/// The logo's starlings, moving as you talk (SPEC.md 9.2): where each bird is, and how
/// the flock follows your voice. Places are 0 to 1 across and down.
public struct Flock: Sendable {
    public struct Bird: Equatable, Sendable {
        public let across: Double
        /// How far from the middle of the flock: -1 (top) to 1 (bottom).
        public let spread: Double
        /// 0.5 to 1.
        public let size: Double
        public let brightness: Double
        let drift: Double
    }

    public let birds: [Bird]

    /// The same birds each time.
    public init(count: Int) {
        var seed: UInt64 = 77
        func random() -> Double {
            seed = seed &* 48_271 % 2_147_483_647
            return Double(seed) / 2_147_483_647
        }
        birds = (0..<max(0, count)).map { number in
            // Spread evenly across, then nudged, so there are no gaps.
            let across = (Double(number) + random()) / Double(max(1, count))
            // Two together are more often near the middle than the edges.
            return Bird(across: across, spread: random() + random() - 1, size: 0.5 + random() * 0.5, brightness: 0.6 + random() * 0.4, drift: random() * 2 * .pi)
        }
    }

    /// Where a bird is `time` seconds in. `loudness` is how loud the voice was so many seconds ago:
    /// it starts in the middle of the flock and runs out to the ends.
    public static func place(_ bird: Bird, time: Double, loudness: (Double) -> Double) -> (across: Double, down: Double) {
        let edge = abs(bird.across - 0.5) * 2
        // Narrow at the ends, with a slow wave through it.
        let shape = sin(.pi * bird.across) * (0.35 + 0.65 * abs(sin(bird.across * 9 + time) * cos(bird.across * 4 - time * 0.6)))
        let voice = min(1, max(0, loudness(edge * 0.6)))
        let drift = sin(time * 1.3 + bird.drift) * 0.012
        let down = 0.5 + sin(bird.across * 5 + time * 0.4) * 0.06 + bird.spread * shape * (0.14 + 0.36 * voice) + drift
        return (bird.across + cos(time * 0.9 + bird.drift) * 0.008, min(0.97, max(0.03, down)))
    }
}

/// How loud the voice is and has just been, smoothed so the flock glides: quick to swell, slow to
/// settle.
public struct FlockVoice: Sendable {
    private static let memory = 1.0
    private var past: [(time: Double, loudness: Double)] = []

    public init() {}

    public mutating func hear(_ level: Float, at time: Double) {
        guard let last = past.last else {
            past = [(time, 0)]
            return
        }
        guard time > last.time else { return }
        let target = Double(min(1, max(0, level)))
        let pace = target > last.loudness ? 0.07 : 0.3
        past.append((time, last.loudness + (target - last.loudness) * (1 - exp(-(time - last.time) / pace))))
        // One from before the limit is kept, for what was heard exactly that long ago.
        if let first = past.lastIndex(where: { $0.time < time - Self.memory }), first > 0 { past.removeFirst(first) }
    }

    /// How loud it was `ago` seconds before the last sound heard.
    public func loudness(_ ago: Double) -> Double {
        guard let last = past.last else { return 0 }
        let time = last.time - ago
        return (past.last { $0.time <= time } ?? past[0]).loudness
    }
}
