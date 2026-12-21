import Foundation

/// The card on the iPhone's Home page while the voice model downloads and tunes in (SPEC.md 9.1,
/// 21 Dec 2026). A wait feels longer when it's uncertain, unexplained, idle, or stalls near the end
/// (Maister, "The Psychology of Waiting Lines", 1985), and a bar that slows at the end feels slower
/// than one that keeps going (Harrison and others, "Rethinking the progress bar", 2007). So: one bar
/// for the whole wait that never stands still, the steps ticked off, the time left erring long so
/// it's done early, and a line saying why. The old card sat at 99% for minutes.
public enum ReadyWait {
    public enum Step: Equatable, Sendable {
        case download
        case tuneIn
        case ready
    }

    /// One step's place on the card.
    public enum Mark: Equatable, Sendable {
        case done
        case now
        case toCome
    }

    /// Everything the card shows.
    public struct Card: Equatable, Sendable {
        public var step: Step
        /// The whole bar, 0 to 1.
        public var fraction: Double
        public var timeLeft: String
        public var steps: [(name: String, mark: Mark)]

        public static func == (a: Card, b: Card) -> Bool {
            a.step == b.step && a.fraction == b.fraction && a.timeLeft == b.timeLeft
                && a.steps.map(\.name) == b.steps.map(\.name) && a.steps.map(\.mark) == b.steps.map(\.mark)
        }
    }

    /// The share of the bar that's the download, when there is one; tuning in has the rest.
    public static let downloadShare = 0.85

    /// The card now. `downloaded`: bytes so far, nil once every file is there. `downloads`: whether
    /// this wait has had a download in it. `tuningIn`: seconds since tuning in began.
    public static func card(
        downloads: Bool, downloaded: Int64?, total: Int64, bytesPerSecond: Double?, tuningIn: Double,
        expected: Double, ready: Bool = false
    ) -> Card {
        let step: Step = ready ? .ready : downloaded != nil ? .download : .tuneIn
        let share = total > 0 ? Double(downloaded ?? 0) / Double(total) : 0
        let fraction = fraction(step: step, downloads: downloads, downloaded: share, tuningIn: tuningIn, expected: expected)
        let left = secondsLeft(
            step: step, remaining: max(0, total - (downloaded ?? total)), bytesPerSecond: bytesPerSecond,
            tuningIn: tuningIn, expected: expected)
        return Card(
            step: step, fraction: fraction, timeLeft: timeLeft(left, step: step, tuningIn: tuningIn, expected: expected),
            steps: steps(downloads: downloads, step: step))
    }

    /// `card`, but never behind `previous`: the bar never goes back, even if a file has to be
    /// fetched again on the last try.
    public static func onward(_ card: Card, after previous: Card?) -> Card {
        guard let previous, previous.fraction > card.fraction else { return card }
        var card = card
        card.fraction = previous.fraction
        return card
    }

    /// The card once it's ready, for a moment before it goes.
    public static func readyCard(downloads: Bool) -> Card {
        card(downloads: downloads, downloaded: nil, total: 1, bytesPerSecond: nil, tuningIn: 0, expected: 1, ready: true)
    }

    /// The whole bar, 0 to 1. Full only once it's ready.
    public static func fraction(step: Step, downloads: Bool, downloaded: Double, tuningIn: Double, expected: Double) -> Double {
        switch step {
        case .ready: 1
        case .download: downloadShare * min(0.99, max(0, downloaded))
        case .tuneIn:
            downloads ? downloadShare + (1 - downloadShare) * tuneInFraction(tuningIn, expected: expected)
                : tuneInFraction(tuningIn, expected: expected)
        }
    }

    /// Tuning in, by time: steadily to 90% at the time expected, then ever more slowly, but never
    /// still and never full. The time expected errs long, so it's usually ready before then.
    public static func tuneInFraction(_ seconds: Double, expected: Double) -> Double {
        let expected = max(1, expected), seconds = max(0, seconds)
        if seconds <= expected { return 0.9 * seconds / expected }
        return 0.9 + 0.09 * (1 - exp(-(seconds - expected) / expected))
    }

    /// How long tuning in should take: half as long again as last time on this phone, so it's
    /// usually early, and never under 10 seconds; 20 seconds when there's no last time.
    public static func expected(last: Double?) -> Double {
        guard let last, last > 0 else { return 20 }
        return max(10, last * 1.5)
    }

    /// The seconds left, if they can be told yet: the rest of the download at its recent speed, then
    /// tuning in. Below 0 once tuning in has taken longer than expected.
    public static func secondsLeft(step: Step, remaining: Int64, bytesPerSecond: Double?, tuningIn: Double, expected: Double) -> Double? {
        switch step {
        case .ready: return 0
        case .download:
            guard let speed = bytesPerSecond, speed > 0 else { return nil }
            return Double(remaining) / speed + expected
        case .tuneIn: return expected - tuningIn
        }
    }

    /// What the card says about time, rounded up so it's done early rather than late.
    public static func timeLeft(_ seconds: Double?, step: Step, tuningIn: Double, expected: Double) -> String {
        if step == .ready { return "Ready" }
        guard let seconds else { return "Working out how long\u{2026}" }
        if step == .tuneIn {
            if tuningIn > expected + 15 { return "Taking longer than usual" }
            if seconds < 15 { return "Almost ready" }
        }
        if seconds < 60 { return "Less than a minute left" }
        let minutes = Int((seconds / 60).rounded(.up))
        return minutes <= 1 ? "About a minute left" : "About \(minutes) minutes left"
    }

    /// The steps, ticked off as they're done. No download step when there's nothing to download.
    public static func steps(downloads: Bool, step: Step) -> [(name: String, mark: Mark)] {
        let order: [Step] = downloads ? [.download, .tuneIn, .ready] : [.tuneIn, .ready]
        let at = order.firstIndex(of: step) ?? 0
        return order.enumerated().map { index, each in
            (name(each), step == .ready ? .done : index < at ? .done : index == at ? .now : .toCome)
        }
    }

    public static func name(_ step: Step) -> String {
        switch step {
        case .download: "Download"
        case .tuneIn: "Tune in"
        case .ready: "Ready"
        }
    }

    /// Why it's waiting, in a line. `megabytes`: Ultra's 600, or Hebrew's own model's 900.
    public static func why(_ step: Step, retrying: Bool, megabytes: Int = 600) -> String {
        switch step {
        case .download where retrying: "The download paused. Trying again\u{2026}"
        case .download: "Once only, about \(megabytes) MB, so Vesper works offline. Wi-Fi is best. Keep Vesper open."
        case .tuneIn: "Your iPhone gets the voice model ready for its chip, the first time and after updates. Keep Vesper open."
        case .ready: "Vesper is ready."
        }
    }

    /// A short wait isn't worth a card (a normal open takes half a second), nor a sound at its end.
    public static let cardAfter: Double = 1
    public static let soundAfter: Double = 5
    /// How long "Ready" stays on the card before it goes.
    public static let readyFor: Duration = .seconds(1.5)
}

/// How fast a download is going, from the bytes on the phone looked at about once a second,
/// smoothed over about ten seconds so the time left doesn't jump about.
public struct DownloadSpeed: Equatable, Sendable {
    private var lastBytes: Int64?
    private var lastAt: Double?
    private var looks = 0
    private var smoothed: Double?

    public init() {}

    /// Bytes a second, once it has seen the bytes grow and looked three times.
    public var bytesPerSecond: Double? { looks >= 3 ? smoothed : nil }

    /// One look: the bytes so far, at `seconds` from any fixed start.
    public mutating func add(_ bytes: Int64, at seconds: Double) {
        defer { lastBytes = bytes; lastAt = seconds }
        guard let lastBytes, let lastAt, seconds > lastAt else { return }
        let now = Double(max(0, bytes - lastBytes)) / (seconds - lastAt)
        // Nothing yet while the file list is fetched: starting from 0 would make the first time left far too long.
        guard smoothed != nil || now > 0 else { return }
        smoothed = smoothed.map { $0 + 0.15 * (now - $0) } ?? now
        looks += 1
    }
}
