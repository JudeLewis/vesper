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

    /// A level as MonoMix gives it, for a sound of so many decibels.
    private func level(_ decibels: Double) -> Float { min(1, Float(pow(10, decibels / 20) * 8)) }

    /// How loud it looks after a second of the room, then a second of talking.
    private func heard(_ voice: Double, room: Double) -> Double {
        var heard = HeardVoice()
        for frame in 0...30 { heard.hear(level(room), at: Double(frame) / 30) }
        #expect(heard.loudness(0) < 0.1, "only the room")
        for frame in 31...60 { heard.hear(level(voice), at: Double(frame) / 30) }
        return heard.loudness(0)
    }

    @Test func aQuietVoiceMovesItToo() {
        #expect(heard(-20, room: -55) > 0.9)
        #expect(heard(-30, room: -55) > 0.8)
        #expect(heard(-38, room: -58) > 0.5)
    }

    @Test func swellsQuicklyAndSettlesSlowly() {
        var voice = HeardVoice()
        #expect(voice.loudness(0) == 0)
        for frame in 0...6 { voice.hear(1, at: Double(frame) / 30) }
        #expect(voice.loudness(0) > 0.8)
        for frame in 7...13 { voice.hear(0, at: Double(frame) / 30) }
        #expect(voice.loudness(0) > 0.3)
        // The middle heard it first; the ends are still to come.
        #expect(voice.loudness(0.2) > voice.loudness(0))
        for frame in 14...200 { voice.hear(0, at: Double(frame) / 30) }
        #expect(voice.loudness(0) < 0.01)
        #expect(voice.loudness(9) < 0.01)
    }
}
