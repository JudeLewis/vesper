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
