import Foundation
import Testing
@testable import VesperCore

private let london = TimeZone(identifier: "Europe/London")!
private let newYork = TimeZone(identifier: "America/New_York")!
private let british = Locale(identifier: "en_GB")

private func time(_ words: String) -> Date {
    let format = DateFormatter()
    format.locale = Locale(identifier: "en_US_POSIX")
    format.timeZone = london
    format.dateFormat = "yyyy-MM-dd HH:mm"
    return format.date(from: words)!
}

private func words(_ count: Int) -> String { Array(repeating: "word", count: count).joined(separator: " ") }

private extension Stats {
    mutating func dictate(_ said: String, seconds: Double = 1, _ when: String) {
        add(said, seconds: seconds, at: time(when), in: london)
    }

    mutating func dictate(_ when: String, in zone: TimeZone = london) {
        add("Hello there.", seconds: 1, at: time(when), in: zone)
    }

    func labels(_ when: String) -> [String] { figures(at: time(when), in: london, locale: british).map(\.label) }
}

@Suite("6.4 Statistics")
struct StatsTests {
    @Test func countsWords() {
        var stats = Stats()
        stats.dictate("Hi Sam, it's 3 o'clock.", "2026-12-08 09:00")
        stats.dictate("One\ntwo  three.", "2026-12-08 09:01")
        #expect(stats.words == 8)
    }

    @Test func marksOnTheirOwnAreNotWords() {
        var stats = Stats()
        stats.dictate("yes \u{2013} no & maybe ...", "2026-12-08 09:00")
        #expect(stats.words == 3)
    }

    @Test func nothingSaidIsNoDictation() {
        var stats = Stats()
        for said in ["", "  ", "..."] { stats.dictate(said, "2026-12-08 09:00") }
        #expect(stats == Stats())
        #expect(stats.labels("2026-12-08 09:00").isEmpty)
    }

    @Test func theAverageIsOverAllTheTalking() {
        var stats = Stats()
        stats.dictate(words(100), seconds: 60, "2026-12-08 09:00")
        stats.dictate(words(400), seconds: 120, "2026-12-08 09:05")
        #expect(stats.wordsAMinute == 167)
    }

    @Test func noAverageUntilThereIsEnoughToGoOn() {
        var stats = Stats()
        stats.dictate(words(49), seconds: 20, "2026-12-08 09:00")
        #expect(stats.wordsAMinute == nil)
        stats.dictate(words(5), seconds: 2, "2026-12-08 09:01")
        #expect(stats.wordsAMinute == 147)
    }

    @Test func aMicrophoneLeftOnDoesNotSlowTheAverage() {
        var stats = Stats()
        stats.dictate(words(150), seconds: 60, "2026-12-08 09:00")
        stats.dictate(words(20), seconds: 600, "2026-12-08 09:10")
        stats.dictate(words(3), seconds: 4, "2026-12-08 09:11")
        stats.dictate(words(30), seconds: 0, "2026-12-08 09:12")
        #expect(stats.wordsAMinute == 150)
        #expect(stats.words == 203)
    }

    @Test func daysInARow() {
        var stats = Stats()
        stats.dictate("2026-12-06 08:00")
        stats.dictate("2026-12-06 23:59")
        #expect(stats.streak(at: time("2026-12-06 23:59"), in: london) == 1)
        stats.dictate("2026-12-07 00:00")
        stats.dictate("2026-12-08 22:00")
        #expect(stats.streak(at: time("2026-12-08 22:00"), in: london) == 3)
    }

    @Test func todayNeedNotHaveHadOneYet() {
        var stats = Stats()
        stats.dictate("2026-12-06 08:00")
        stats.dictate("2026-12-07 08:00")
        #expect(stats.streak(at: time("2026-12-08 23:59"), in: london) == 2)
        #expect(stats.streak(at: time("2026-12-09 00:00"), in: london) == 0)
        stats.dictate("2026-12-09 10:00")
        #expect(stats.streak(at: time("2026-12-09 10:00"), in: london) == 1)
    }

    @Test func theDayIsTheOneWhereYouAre() {
        var stats = Stats()
        // Just after midnight in London is still the day before in New York.
        stats.dictate("2026-12-08 01:00", in: london)
        stats.dictate("2026-12-08 01:30", in: newYork)
        #expect(stats.streak(at: time("2026-12-08 01:30"), in: newYork) == 1)
        stats.dictate("2026-12-08 12:00", in: newYork)
        stats.dictate("2026-12-09 12:00", in: newYork)
        #expect(stats.streak(at: time("2026-12-09 12:00"), in: newYork) == 2)
    }

    @Test func theClocksChanging() {
        var stats = Stats()
        for day in ["2026-03-28 23:30", "2026-03-29 23:30", "2026-03-30 00:10"] { stats.dictate(day) }
        #expect(stats.streak(at: time("2026-03-30 00:10"), in: london) == 3)
    }

    @Test func aClockThatWasWrongIsForgotten() {
        var stats = Stats()
        stats.dictate("2036-12-08 09:00")
        #expect(stats.streak(at: time("2026-12-08 09:00"), in: london) == 0)
        stats.dictate("2026-12-08 09:00")
        #expect(stats.streak(at: time("2026-12-08 09:00"), in: london) == 1)
    }

    @Test func showsOnlyWhatIsWorthShowing() {
        var stats = Stats()
        stats.dictate("Yes.", "2026-12-06 09:00")
        #expect(stats.figures(at: time("2026-12-06 09:00"), in: london, locale: british).line == "1 word")
        stats.dictate(words(1_200), seconds: 500, "2026-12-07 09:00")
        #expect(stats.figures(at: time("2026-12-07 09:00"), in: london, locale: british).line
            == "1,201 words \u{00B7} 144 words a minute \u{00B7} 2 days in a row")
        // A run that's over is left out rather than shown as nothing.
        #expect(stats.labels("2026-12-20 09:00") == ["words", "words a minute"])
    }

    @Test func keptByTheAppAndTheKeyboardTogether() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "vesper-stats-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let (app, keyboard) = (LinkStore(folder: folder), LinkStore(folder: folder))
        #expect(app.stats() == Stats())
        app.count("Hello there.", seconds: 1, at: time("2026-12-07 09:00"))
        keyboard.count("Bye for now.", seconds: 1, at: time("2026-12-08 12:00"))
        #expect(app.stats().words == 5)
        #expect(app.stats() == keyboard.stats())
        // Never the words themselves.
        let kept = try String(contentsOf: folder.appending(path: "stats.json"), encoding: .utf8)
        #expect(!kept.contains("Hello") && !kept.contains("Bye"))
    }

    @Test func aFileThatCannotBeReadIsNotStartedAgain() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "vesper-stats-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appending(path: "stats.json")
        try "from a later version".write(to: file, atomically: true, encoding: .utf8)
        LinkStore(folder: folder).count("Hello there.", seconds: 1, at: .now)
        #expect(try String(contentsOf: file, encoding: .utf8) == "from a later version")
    }
}
