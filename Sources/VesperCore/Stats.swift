import Foundation

/// How much has been dictated on this device (SPEC.md 6.4). Only numbers, never words.
public struct Stats: Codable, Equatable, Sendable {
    /// One of the numbers, as it's shown.
    public struct Figure: Equatable, Identifiable, Sendable {
        public let value: String
        public let label: String
        public var id: String { label }
    }

    /// Every word dictated.
    public private(set) var words = 0
    /// The words and seconds of the dictations that count towards the average speed.
    public private(set) var timedWords = 0
    public private(set) var timedSeconds = 0.0
    /// The last day with a dictation, counted from 1 January 1970, and how many in a row up to then.
    public private(set) var lastDay: Int?
    public private(set) var daysInARow = 0

    /// Slower, and the microphone was left on; faster, and something went wrong.
    static let believableSpeeds = 30.0...400.0
    /// A dictation too short to time, and how many words make an average worth showing.
    static let fewestWords = 5
    static let wordsForAverage = 50

    public init() {}

    /// A dictation, as it was said, and how long the recording was.
    public mutating func add(_ said: String, seconds: Double, at now: Date, in zone: TimeZone = .current) {
        let count = said.split(whereSeparator: \.isWhitespace).count { $0.contains { $0.isLetter || $0.isNumber } }
        guard count > 0 else { return }
        words += count
        if count >= Self.fewestWords, seconds > 0, Self.believableSpeeds.contains(Double(count) * 60 / seconds) {
            timedWords += count
            timedSeconds += seconds
        }
        let today = Self.day(now, in: zone)
        // Flying west, it can be yesterday again.
        if let lastDay, lastDay == today || lastDay == today + 1 { return }
        daysInARow = lastDay == today - 1 ? daysInARow + 1 : 1
        lastDay = today
    }

    /// Days in a row with a dictation. Today needn't have had one yet.
    public func streak(at now: Date, in zone: TimeZone = .current) -> Int {
        let today = Self.day(now, in: zone)
        guard let lastDay, (today - 1...today + 1).contains(lastDay) else { return 0 }
        return daysInARow
    }

    public var wordsAMinute: Int? {
        guard timedWords >= Self.wordsForAverage, timedSeconds > 0 else { return nil }
        return Int((Double(timedWords) * 60 / timedSeconds).rounded())
    }

    /// The numbers worth showing. Days in a row only once there are two, and not once they've
    /// been broken, so it's never a telling-off.
    public func figures(at now: Date, in zone: TimeZone = .current, locale: Locale = .current) -> [Figure] {
        func figure(_ number: Int, _ label: String) -> Figure {
            Figure(value: number.formatted(.number.locale(locale)), label: label)
        }
        guard words > 0 else { return [] }
        var all = [figure(words, words == 1 ? "word" : "words")]
        if let wordsAMinute { all.append(figure(wordsAMinute, "words a minute")) }
        let streak = streak(at: now, in: zone)
        if streak > 1 { all.append(figure(streak, "days in a row")) }
        return all
    }

    private static func day(_ date: Date, in zone: TimeZone) -> Int {
        Int(((date.timeIntervalSince1970 + Double(zone.secondsFromGMT(for: date))) / 86_400).rounded(.down))
    }
}

extension [Stats.Figure] {
    /// All on one line, for the Mac's menu.
    public var line: String { map { "\($0.value) \($0.label)" }.joined(separator: " \u{00B7} ") }
}
