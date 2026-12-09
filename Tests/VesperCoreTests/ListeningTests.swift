import Foundation
import Testing
@testable import VesperCore

private let now = Date(timeIntervalSince1970: 1_800_000_000)

@Suite("9.2 The Vesper keyboard: listening")
struct ListeningTests {
    @Test func theKeysGiveWayOnlyWhileTalkingAndWriting() {
        #expect(Listening.screen(in: .listening) == .listening)
        #expect(Listening.screen(in: .writing(preparing: nil)) == .writing)
        for state in [KeyboardState.needsFullAccess, .needsApp, .ready(preparing: nil), .ready(preparing: 4)] {
            #expect(Listening.screen(in: state) == nil)
        }
    }

    @Test func theKeysComeBackWhileTheSpeechModelGetsReady() {
        #expect(Listening.screen(in: .writing(preparing: 40)) == nil)
    }

    @Test func aSoundAsItStartsAndStops() {
        #expect(Listening.sound(from: .ready(preparing: nil), to: .listening) == .start)
        #expect(Listening.sound(from: .needsApp, to: .listening) == .start)
        #expect(Listening.sound(from: .listening, to: .writing(preparing: nil)) == .stop)
        #expect(Listening.sound(from: .listening, to: .writing(preparing: 40)) == .stop)
    }

    @Test func noSoundOtherwise() {
        // Thrown away, or the app has gone.
        #expect(Listening.sound(from: .listening, to: .ready(preparing: nil)) == nil)
        #expect(Listening.sound(from: .listening, to: .needsApp) == nil)
        #expect(Listening.sound(from: .writing(preparing: nil), to: .ready(preparing: nil)) == nil)
        #expect(Listening.sound(from: .listening, to: .listening) == nil)
        // Opened on a recording that was already going.
        #expect(Listening.sound(from: nil, to: .listening) == nil)
        #expect(Listening.sound(from: nil, to: .writing(preparing: nil)) == nil)
    }

    @Test func theLastFewWords() {
        #expect(Listening.lastWords(of: "") == "")
        #expect(Listening.lastWords(of: "Hi Sam.") == "Hi Sam.")
        #expect(Listening.lastWords(of: "Hi Sam,\n\nlunch?") == "Hi Sam, lunch?")
        #expect(Listening.lastWords(of: "one two three four", limit: 10) == "\u{2026}three four")
    }

    @Test func neverPartOfAWordUnlessThereIsNothingElse() {
        let long = String(repeating: "a", count: 100)
        #expect(Listening.lastWords(of: "so \(long)") == "\u{2026}\(long)")
    }

    @Test func filesFromBeforeThereWereSoundsStillRead() throws {
        let old = #"{"session":true,"phase":"idle","recording":0,"heartbeat":0}"#
        let status = try JSONDecoder().decode(PhoneStatus.self, from: Data(old.utf8))
        #expect(status.session)
        #expect(status.sounds == nil)
        #expect(status.heard == nil)
    }
}

@Suite("9.3 Keyboard sessions: the Dynamic Island")
struct IslandTests {
    private var session: PhoneSession {
        var session = PhoneSession()
        session.start(at: now)
        return session
    }

    @Test func nothingWithTheMicrophoneOff() {
        #expect(IslandGlance(session: PhoneSession(), phase: .idle, since: nil) == nil)
        #expect(IslandGlance(session: PhoneSession(), phase: .recording, since: now) == nil)
    }

    @Test func saysWhenItGoesOffAndHowLongItsListened() {
        let idle = IslandGlance(session: session, phase: .idle, since: now)
        #expect(idle?.endsAt == now.addingTimeInterval(PhoneSession.idleLimit))
        // The last recording's time is no use once it's over.
        #expect(idle?.since == nil)
        #expect(IslandGlance(session: session, phase: .recording, since: now)?.since == now)
    }

    @Test func saysOffIfTheAppGoesQuiet() throws {
        func stale(_ phase: DictationPhase, saidAt: Date = now) throws -> TimeInterval {
            let glance = try #require(IslandGlance(session: session, phase: phase, since: now))
            return glance.stale(saidAt: saidAt).timeIntervalSince(saidAt)
        }
        #expect(try stale(.idle) > PhoneSession.idleLimit)
        #expect(try stale(.recording) > PhoneSession.longestRecording)
        // Writing after a recording longer than the session's ten minutes.
        #expect(try stale(.transcribing, saidAt: now.addingTimeInterval(14 * 60)) > 60)
    }

    @Test func untilItsTurnedOffThereIsNoEndToShow() throws {
        var session = PhoneSession(keepFor: MicReady.untilOff.limit)
        session.start(at: now)
        let glance = try #require(IslandGlance(session: session, phase: .idle, since: nil))
        #expect(glance.endsAt == nil)
        // Still goes stale if iOS closes the app.
        #expect(glance.stale(saidAt: now) == now.addingTimeInterval(IslandGlance.freshFor + 30))
    }

    /// With the microphone ready for long, it's told again before it goes stale, so it only
    /// says "Vesper is off" if the app has really gone.
    @Test func itIsToldAgainBeforeGoingStale() throws {
        var long = PhoneSession(keepFor: MicReady.oneHour.limit)
        long.start(at: now)
        let glance = try #require(IslandGlance(session: long, phase: .idle, since: nil))
        let staleAt = glance.stale(saidAt: now)
        #expect(!glance.shouldRenew(staleAt: staleAt, now: now.addingTimeInterval(60)))
        let soon = staleAt.addingTimeInterval(-IslandGlance.renewBefore)
        #expect(glance.shouldRenew(staleAt: staleAt, now: soon))
        #expect(glance.stale(saidAt: soon) > staleAt)
        #expect(IslandGlance.renewBefore > KeyboardLink.heartbeatEvery * 2)

        // Ten minutes: it goes stale when the session ends, so it's never told again.
        let short = try #require(IslandGlance(session: session, phase: .idle, since: nil))
        let shortStale = short.stale(saidAt: now)
        #expect(shortStale == now.addingTimeInterval(PhoneSession.idleLimit + 30))
        #expect(!short.shouldRenew(staleAt: shortStale, now: now.addingTimeInterval(9 * 60)))
    }
}

@Suite("9.2 The Vesper keyboard: the Milky Way")
struct MilkyWayTests {
    private let sky = MilkyWay(stars: 200)

    @Test func theSameStarsEachTime() {
        #expect(sky.stars == MilkyWay(stars: 200).stars)
        #expect(MilkyWay(stars: 0).stars.isEmpty)
        #expect(Set(sky.stars.map(\.tint)).count == 3)
    }

    @Test func staysOnScreenHoweverLoud() {
        for star in sky.stars {
            #expect((0...1).contains(star.across))
            for time in stride(from: 0.0, to: 30, by: 1.7) {
                #expect((0...1).contains(MilkyWay.down(star, time: time, loudness: 1)))
                #expect((0...1).contains(MilkyWay.opacity(star, time: time)))
            }
        }
    }

    @Test func rollsMoreAsYouGetLouder() {
        func roll(_ loudness: Double) -> Double {
            stride(from: 0.0, to: 3, by: 0.1).map { abs(MilkyWay.wave(0.5, time: $0, loudness: loudness) - 0.47) }.max()!
        }
        #expect(roll(0) < 0.03)
        #expect(roll(0.5) > roll(0) * 3)
        #expect(roll(1) > 0.18)
    }

    @Test func theVoiceStartsInTheMiddle() {
        #expect(MilkyWay.delay(0.5) == 0)
        #expect(MilkyWay.delay(0) == MilkyWay.delay(1))
        #expect(MilkyWay.delay(0.2) > MilkyWay.delay(0.4))
    }
}

@Suite("9.2 The Vesper keyboard: the bars that move with your voice")
struct VoiceBarsTests {
    /// How loud it looks at the end of these sounds, each in decibels and for so many seconds.
    private func voice(_ sounds: (Double, Double)...) -> VoiceLoudness {
        var voice = VoiceLoudness()
        for (decibels, seconds) in sounds {
            for _ in 0..<Int(seconds * SoundTail.perSecond) { voice.hear(Float(decibels)) }
        }
        return voice
    }

    @Test func silenceIsFlat() {
        #expect(voice((-70, 1)).loudness(0) < 0.01)
        #expect(voice((-55, 2)).loudness(0) < 0.05, "a quiet room")
        #expect(voice((-55, 1), (-20, 1), (-55, 1)).loudness(0) < 0.05, "after talking")
    }

    @Test func aQuietVoiceMovesThemToo() {
        for loud in [-15.0, -25, -35] { #expect(voice((-60, 1), (loud, 0.3)).loudness(0) > 0.6, "\(loud)") }
    }

    @Test func eachSyllableShows() {
        // Loud and soft, four times a second.
        var sounds = voice((-60, 1))
        var highs: [Double] = [], lows: [Double] = []
        for _ in 0..<8 {
            for _ in 0..<6 { sounds.hear(-20) }
            highs.append(sounds.loudness(0))
            for _ in 0..<6 { sounds.hear(-40) }
            lows.append(sounds.loudness(0))
        }
        #expect(highs.min()! - lows.max()! > 0.4)
    }

    @Test func soundRunsFromTheMiddleToTheEnds() {
        let start = VoiceBars.heights { $0 < 0.1 ? 1 : 0 }
        #expect(start[VoiceBars.count / 2] > 0.6)
        #expect(start[0] == 0 && start[VoiceBars.count - 1] == 0)
        let later = VoiceBars.heights { $0 > 0.5 ? 1 : 0 }
        #expect(later[VoiceBars.count / 2] == 0)
        #expect(later[0] > 0.1)
        // With Reduce Motion they stay where they are.
        #expect(VoiceBars.heights(still: true) { $0 == 0 ? 1 : 0 }.allSatisfy { $0 > 0.1 })
    }

    @Test func theyNeverLeaveTheirSpace() {
        #expect(VoiceBars.heights { _ in 1 }.allSatisfy { (0...1).contains($0) })
        for moment in 0..<100 { #expect(VoiceBars.ripple(at: Double(moment) / 10).allSatisfy { (0...0.2).contains($0) }) }
    }

    @Test func loudnessIsMeasuredFiftyTimesASecond() {
        var meter = SoundMeter(recording: 3)
        // In uneven lots, as microphones give it.
        for _ in 0..<10 { meter.hear([Float](repeating: 0.1, count: 480), rate: 48_000) }
        #expect(meter.tail.count == 5)
        #expect(meter.tail.recording == 3)
        #expect(meter.tail.decibels.allSatisfy { abs($0 - -20) < 0.01 })
        meter.hear([Float](repeating: 0, count: 960), rate: 48_000)
        #expect(meter.tail.decibels.last == SoundTail.silence)
        meter.hear([0.5], rate: 0)
        #expect(meter.tail.count == 6)
    }

    @Test func theAppPassesItToTheKeyboard() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "vesper-sound-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        #expect(SoundFile(in: folder, writing: false) == nil, "nothing there yet")
        let app = try #require(SoundFile(in: folder, writing: true))
        let keyboard = try #require(SoundFile(in: folder, writing: false))
        #expect(keyboard.read() == nil)
        var tail = SoundTail(recording: 7)
        for moments in [3, 60, 40] {
            tail.add((0..<moments).map { -Float($0) })
            app.save(tail)
            #expect(keyboard.read() == tail)
        }
        #expect(tail.count == 103 && tail.decibels.count == SoundTail.length)
        #expect(SoundTail(Data(count: 10)) == nil)
    }

    @Test func soundThatComesInLumpsIsPlayedSmoothly() {
        var player = VoicePlayer(), tail = SoundTail(recording: 1)
        var loudest = [Double]()
        // A tenth of a second at a time, drawn 60 times a second, getting louder.
        for frame in 0..<120 {
            if frame.isMultiple(of: 6) { tail.add((0..<5).map { _ in Float(-40) + Float(frame) / 6 }) }
            player.play(tail, at: Double(frame) / 60)
            loudest.append(player.loudness(0))
        }
        #expect(loudest.last! > 0.5)
        // No jumps from one frame to the next.
        #expect(zip(loudest.dropFirst(20), loudest.dropFirst(21)).allSatisfy { abs($0 - $1) < 0.25 })
    }

    @Test func aNewRecordingStartsAfresh() {
        var player = VoicePlayer(), tail = SoundTail(recording: 1)
        for frame in 0..<60 {
            tail.add([-20])
            player.play(tail, at: Double(frame) / 50)
        }
        #expect(player.loudness(0) > 0.6)
        player.play(SoundTail(recording: 2), at: 1.3)
        #expect(player.loudness(0) == 0)
    }

    @Test func aKeyboardThatFellBehindCatchesUp() {
        var player = VoicePlayer(), tail = SoundTail(recording: 1)
        tail.add([-60])
        player.play(tail, at: 0)
        tail.add([Float](repeating: -60, count: 50) + [Float](repeating: -20, count: 13))
        player.play(tail, at: 0.02)
        for frame in 1...8 { player.play(tail, at: 0.02 + Double(frame) / 60) }
        #expect(player.loudness(0) > 0.5)
    }
}
