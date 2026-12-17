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
        #expect(status.whisper == nil && status.whisperHeard == nil)
    }

    @Test func theWhisperButtonIsAtTheTopWhileYouDictate() {
        #expect(Listening.top(.listening, command: false, note: nil) == .whisper)
        // Nothing there can be tapped while it's written out.
        #expect(Listening.top(.writing, command: false, note: nil) == .nothing)
        #expect(Listening.top(.writing, command: true, note: nil) == .nothing)
    }

    @Test func commandModeAndMessagesTakeItsPlace() {
        #expect(Listening.top(.listening, command: true, note: nil) == .command)
        #expect(Listening.commandPrompt == "Say what to do")
        #expect(Listening.top(.listening, command: false, note: "Didn't catch that. Try again?") == .note("Didn't catch that. Try again?"))
        #expect(Listening.top(.writing, command: false, note: "Mic off") == .note("Mic off"))
    }

    @Test func whatItsDoingIsSaidSmallAtTheBottom() {
        #expect(Listening.status(.listening, command: false) == "Listening")
        #expect(Listening.status(.listening, command: true) == "Listening")
        #expect(Listening.status(.writing, command: false) == "Writing")
        #expect(Listening.status(.writing, command: true) == "Thinking")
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

    @Test func silenceIsARowOfDotsStraightAway() {
        let quiet = VoiceBars.frames(Array(repeating: 0, count: VoiceBars.count), in: CGSize(width: 390, height: 120))
        #expect(quiet.count == VoiceBars.count)
        #expect(quiet.allSatisfy { $0.width == 6 && $0.height == 6 && $0.midY == 60 })
        #expect(quiet.first!.midX == 22 && abs(quiet.last!.midX - (390 - 22)) < 0.001)
    }

    @Test func barsStayInsideTheirSpace() {
        let size = CGSize(width: 390, height: 120)
        let loud = VoiceBars.frames(Array(repeating: 1, count: VoiceBars.count), in: size)
        #expect(loud.allSatisfy { $0.minY >= 0 && $0.maxY <= 120 && $0.height == 120 })
        let tall = VoiceBars.frames([1], in: CGSize(width: 390, height: 400))
        #expect(tall[0].height == 142, "at most 71 above and below the middle")
    }

    /// The keyboard has no width the first time it's drawn (8 Dec 2026), and a bad sound reading
    /// mustn't make a bar vanish.
    @Test func noSpaceOrABadReadingStillDrawsDots() {
        for size in [CGSize.zero, CGSize(width: -10, height: 0), CGSize(width: 20, height: 3)] {
            let bars = VoiceBars.frames(Array(repeating: 0.5, count: VoiceBars.count), in: size)
            #expect(bars.count == VoiceBars.count)
            #expect(bars.allSatisfy { $0.width == 6 && $0.height >= 6 && $0.minX.isFinite && $0.minY.isFinite })
        }
        let odd = VoiceBars.frames([.nan, .infinity, -3, 7], in: CGSize(width: 390, height: 120))
        #expect(odd.allSatisfy { $0.height.isFinite && $0.height >= 6 && $0.height <= 120 })
        #expect(VoiceBars.frames([], in: CGSize(width: 390, height: 120)).isEmpty)
    }

    @Test func theTraceSaysWhetherTheyMoved() {
        var drawn = VoiceBars.Drawn(at: 100)
        for _ in 0..<180 { drawn.drew() }
        #expect(drawn.line(at: 103) == "the bars moved: drawn 180 times in 3.0 s")
        var still = VoiceBars.Drawn(at: 100)
        still.drew()
        #expect(still.line(at: 104.2) == "the bars didn\u{2019}t move: drawn 1 time in 4.2 s")
        #expect(VoiceBars.Drawn(at: 100).line(at: 100.4).hasPrefix("the bars moved"), "too short to tell")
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
