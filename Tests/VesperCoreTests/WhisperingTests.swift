import Foundation
import Testing
@testable import VesperCore

/// Made-up sounds with the shape of the real thing: a voice is a buzz at its pitch through the
/// mouth's resonances, a whisper is breath (noise) through the same, both in syllables with gaps.
private struct Sounds {
    let rate: Double
    private var state: UInt64 = 0x9E37_79B9_7F4A_7C15

    init(rate: Double) { self.rate = rate }

    mutating func noise() -> Float {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return Float(Double(state % 2_000_001) / 1_000_000 - 1)
    }

    /// Syllables a quarter of a second long with short gaps, after a moment's quiet.
    func syllables(seconds: Double) -> [Float] {
        (0..<Int(seconds * rate)).map { index in
            let time = Double(index) / rate - 0.3
            guard time > 0 else { return 0 }
            let place = time.truncatingRemainder(dividingBy: 0.35)
            return place < 0.25 ? Float(sin(Double.pi * place / 0.25)) : 0
        }
    }

    /// The mouth's resonances, for an "ah".
    func mouth(_ x: [Float]) -> [Float] {
        var y = x
        for (frequency, width) in [(700.0, 130.0), (1200, 150), (2600, 200)] {
            let r = exp(-Double.pi * width / rate), angle = 2 * Double.pi * frequency / rate
            let a1 = Float(2 * r * cos(angle)), a2 = Float(-r * r)
            var last = (Float(0), Float(0))
            y = y.map { input in
                let out = input + a1 * last.0 + a2 * last.1
                last = (out, last.0)
                return out
            }
        }
        return y
    }

    func scaled(_ x: [Float], peak: Float) -> [Float] {
        let most = x.map(abs).max() ?? 0
        return most > 0 ? x.map { $0 * peak / most } : x
    }

    mutating func room(_ x: [Float], level: Float = 0.0005) -> [Float] { x.map { $0 + level * noise() } }

    mutating func whisper(seconds: Double = 3, peak: Float = 0.05) -> [Float] {
        let breath = (0..<Int(seconds * rate)).map { _ in noise() }
        let shaped = zip(mouth(breath), syllables(seconds: seconds)).map(*)
        return room(scaled(shaped, peak: peak))
    }

    /// A voice whose pitch glides a little, with a touch of breath in it.
    mutating func voice(seconds: Double = 3, pitch: Double = 120, peak: Float = 0.3) -> [Float] {
        var phase = 0.0
        let buzz = (0..<Int(seconds * rate)).map { index -> Float in
            let now = pitch * (1 + 0.1 * sin(2 * Double.pi * 0.7 * Double(index) / rate))
            phase += now / rate
            let pulse: Float = phase >= 1 ? 1 : 0
            if phase >= 1 { phase -= 1 }
            return pulse + 0.02 * noise()
        }
        let shaped = zip(mouth(buzz), syllables(seconds: seconds)).map(*)
        return room(scaled(shaped, peak: peak))
    }
}

@Suite("3.4 Whisper mode: hearing a whisper")
struct WhisperingTests {
    private let rates = [16_000.0, 44_100, 48_000]

    @Test func aWhisperIsHeard() {
        for rate in rates {
            var sounds = Sounds(rate: rate)
            #expect(WhisperEar.hears(sounds.whisper(), sampleRate: rate), "at \(rate)")
            #expect(WhisperEar.hears(sounds.whisper(seconds: 5, peak: 0.005), sampleRate: rate), "a faint whisper at \(rate)")
        }
    }

    @Test func aVoiceIsNotAWhisper() {
        for rate in rates {
            for pitch in [85.0, 120, 220, 280] {
                var sounds = Sounds(rate: rate)
                #expect(!WhisperEar.hears(sounds.voice(pitch: pitch), sampleRate: rate), "\(pitch) at \(rate)")
            }
            var sounds = Sounds(rate: rate)
            #expect(!WhisperEar.hears(sounds.voice(peak: 0.008), sampleRate: rate), "a quiet voice at \(rate)")
        }
    }

    @Test func roomSoundIsNotAWhisper() {
        var sounds = Sounds(rate: 48_000)
        let silence = [Float](repeating: 0, count: 144_000)
        #expect(!WhisperEar.hears(silence, sampleRate: 48_000))
        #expect(!WhisperEar.hears(sounds.room(silence, level: 0.02), sampleRate: 48_000))  // hiss or a fan
        #expect(!WhisperEar.hears(sounds.room(silence), sampleRate: 48_000))  // a quiet room
        #expect(!WhisperEar.hears([], sampleRate: 48_000))
    }

    @Test func aWhisperOverAHumIsStillAWhisper() {
        var sounds = Sounds(rate: 48_000)
        let whisper = sounds.whisper()
        let hum = whisper.indices.map { Float(0.004 * sin(2 * Double.pi * 100 * Double($0) / 48_000)) }
        let rumble = whisper.indices.map { Float(0.01 * sin(2 * Double.pi * 30 * Double($0) / 48_000)) }
        #expect(WhisperEar.hears(zip(whisper, hum).map(+), sampleRate: 48_000))
        #expect(WhisperEar.hears(zip(whisper, rumble).map(+), sampleRate: 48_000))
    }

    @Test func itWaitsForEnoughSpeech() {
        var sounds = Sounds(rate: 16_000)
        let whisper = sounds.whisper()
        var ear = WhisperEar(sampleRate: 16_000)
        // The first syllable alone is a quarter of a second of speech: not enough to judge.
        ear.hear(whisper[..<Int(0.6 * 16_000)])
        #expect(!ear.isWhispering)
        #expect(ear.speechSeconds > 0 && ear.speechSeconds < WhisperEar.enoughSpeech)
        ear.hear(whisper[Int(0.6 * 16_000)...])
        #expect(ear.isWhispering)
    }

    @Test func pieceByPieceIsTheSameAsAllAtOnce() {
        var sounds = Sounds(rate: 44_100)
        let whisper = sounds.whisper(), voice = sounds.voice()
        for samples in [whisper, voice] {
            var ear = WhisperEar(sampleRate: 44_100)
            var start = 0
            while start < samples.count {
                let end = min(samples.count, start + 4_410 + start % 777)
                ear.hear(samples[start..<end])
                start = end
            }
            #expect(ear.isWhispering == WhisperEar.hears(samples, sampleRate: 44_100))
        }
    }

    @Test func itDoesntFlickerBackAtOneVoicedSyllable() {
        var sounds = Sounds(rate: 16_000)
        var ear = WhisperEar(sampleRate: 16_000)
        ear.hear(sounds.whisper(seconds: 6))
        #expect(ear.isWhispering)
        // A little voice (about a fifth of the speech) leaves it whispering...
        ear.hear(sounds.voice(seconds: 1.6, peak: 0.05))
        #expect(ear.isWhispering)
        // ...but talking out loud for a while turns it off.
        ear.hear(sounds.voice(seconds: 6, peak: 0.05))
        #expect(!ear.isWhispering)
    }

    @Test func theStartSoundIsLeftOut() {
        let rate = 16_000.0
        var sounds = Sounds(rate: rate)
        // The two notes of the start sound, loud, then a whisper.
        let chime = (0..<Int(0.4 * rate)).map { Float(0.5 * sin(2 * Double.pi * 880 * Double($0) / rate)) }
        let quiet = [Float](repeating: 0, count: Int(0.3 * rate))
        let recording = chime + quiet + sounds.whisper(seconds: 4, peak: 0.02)
        let skip = Int(Loudness.startSound * rate)
        // Judged after it, the whisper is made 20 times louder and the sound stops at full scale.
        #expect(Loudness.gain(for: recording, maxGain: Loudness.whisperGain) < 2)
        #expect(Loudness.gain(for: recording, maxGain: Loudness.whisperGain, after: skip) == 20)
        let boosted = Loudness.boosted(recording, maxGain: Loudness.whisperGain, after: skip)
        #expect(boosted.map(abs).max() == 1)
        #expect(abs(boosted[skip + 30_000] - recording[skip + 30_000] * 20) < 0.0001)
        // A recording shorter than the sound is judged whole.
        #expect(Loudness.gain(for: [0.01, -0.02], maxGain: 20, after: skip) == 20)
        // The whisper check, given it from the same place, hears the whisper.
        var ear = WhisperEar(sampleRate: rate)
        ear.hear(recording[skip...])
        #expect(ear.isWhispering)
    }

    @Test func theChoiceIsSavedAndTheOldSwitchCarriesOver() {
        #expect(WhisperMode.saved(nil, oldSwitch: true) == .always)
        #expect(WhisperMode.saved(nil, oldSwitch: false) == .automatic)
        #expect(WhisperMode.saved("off", oldSwitch: true) == .off)
        #expect(WhisperMode.saved("always", oldSwitch: false) == .always)
        #expect(WhisperMode.saved("loud", oldSwitch: false) == .automatic)
        #expect(WhisperMode.allCases.map(\.name) == ["Automatic", "Always", "Off"])
    }

    @Test func whatShowsAndWhatsJudged() {
        #expect(WhisperMode.automatic.shows(whispering: true))
        #expect(!WhisperMode.automatic.shows(whispering: false))
        #expect(!WhisperMode.always.shows(whispering: true))
        #expect(!WhisperMode.off.shows(whispering: true))
        #expect(WhisperMode.automatic.judgedAfter(startSound: 48_000) == 48_000)
        #expect(WhisperMode.always.judgedAfter(startSound: 48_000) == 0)
        // A microphone that hasn't started yet doesn't break it.
        var ear = WhisperEar(sampleRate: 0)
        ear.hear([Float](repeating: 0.1, count: 1_000))
        #expect(!ear.isWhispering && ear.speechSeconds.isFinite)
    }

    @Test func whenARecordingIsMadeLouder() {
        #expect(WhisperMode.automatic.boosts(whispering: true))
        #expect(!WhisperMode.automatic.boosts(whispering: false))
        #expect(WhisperMode.always.boosts(whispering: false))
        #expect(!WhisperMode.off.boosts(whispering: true))
    }
}

@Suite("3.4 Whisper mode: the iPhone keyboard's Whisper button")
struct WhisperButtonTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func eachChoiceStartsASessionItsOwnWay() {
        let session = WhisperSession()
        #expect(!session.isOn(.automatic))
        #expect(session.isOn(.always))
        #expect(!session.isOn(.off))
        #expect(session.listens(.automatic))
        #expect(!session.listens(.always) && !session.listens(.off))
    }

    @Test func aWhisperHeardStaysOnForTheSession() {
        var session = WhisperSession()
        let first = session.heardAWhisper(.automatic)
        #expect(first, "turned on: the keyboard says so")
        #expect(session.isOn(.automatic))
        #expect(!session.listens(.automatic), "nothing more to listen for")
        let again = session.heardAWhisper(.automatic)
        #expect(!again, "said once only")
        #expect(session.isOn(.automatic))
    }

    @Test func offInSettingsNeverTurnsOnByItself() {
        var session = WhisperSession()
        let heard = session.heardAWhisper(.off)
        #expect(!heard)
        #expect(!session.isOn(.off))
        session.choose(true)
        #expect(session.isOn(.off), "the button still works by hand")
    }

    @Test func aTapWinsForTheRestOfTheSession() {
        var session = WhisperSession()
        session.choose(true)
        #expect(session.isOn(.automatic))
        #expect(!session.listens(.automatic))
        session.choose(false)
        #expect(!session.isOn(.automatic))
        let heard = session.heardAWhisper(.automatic)
        #expect(!heard, "tapped off, Automatic doesn't turn it back on")
        #expect(!session.isOn(.automatic))

        var always = WhisperSession()
        always.choose(false)
        #expect(!always.isOn(.always), "Always can be tapped off too")
    }

    @Test func theFirstRunsPracticeWhisperIsLouderUnlessTappedOff() {
        var session = WhisperSession()
        #expect(session.isOn(.off, practising: true))
        session.choose(false)
        #expect(!session.isOn(.off, practising: true))
    }

    @Test func theButtonDoesntFlickBackBeforeTheAppHasHeard() {
        var button = WhisperButton()
        #expect(!button.isOn(app: false))
        let on = button.tap(app: false)
        #expect(on, "asks the app for on")
        button.app(says: false, listening: true)
        #expect(button.isOn(app: false), "the app hasn't caught up yet")
        button.app(says: true, listening: true)
        #expect(button.tapped == nil)
        #expect(button.isOn(app: true))
        let off = button.tap(app: true)
        #expect(!off, "and back off")
        #expect(!button.isOn(app: true))
    }

    @Test func aTapTheAppNeverTookIsForgottenOnceListeningEnds() {
        var button = WhisperButton()
        _ = button.tap(app: false)
        button.app(says: false, listening: false)
        #expect(!button.isOn(app: false))
    }

    @Test func heardYouWhisperShowsOnceAndOnlyWhenNew() {
        var button = WhisperButton()
        let none = button.showsHeard(nil, now: now)
        #expect(!none)
        let fresh = button.showsHeard(now, now: now.addingTimeInterval(0.5))
        #expect(fresh)
        let again = button.showsHeard(now, now: now.addingTimeInterval(0.6))
        #expect(!again, "only once")
        let later = now.addingTimeInterval(60)
        let old = button.showsHeard(later, now: later.addingTimeInterval(WhisperButton.heardFor))
        #expect(!old, "too old to be news")
        #expect(WhisperButton.heardFor == 2)
    }

    @Test func theLineUnderTheChoiceInTheIPhonesSettings() {
        #expect(WhisperMode.automatic.phoneLine == WhisperMode.automatic.line)
        #expect(WhisperMode.always.phoneLine == WhisperMode.always.line)
        #expect(WhisperMode.off.phoneLine == "Only when you tap Whisper on the keyboard")
        #expect(WhisperMode.off.line == "Never made louder", "the Mac has no button")
    }

    @Test func tappingItDoesntStopTheDictation() {
        var flow = DictationFlow()
        #expect(flow.handle(.start) == .startRecording)
        #expect(flow.handle(.whisperOn) == .nothing)
        #expect(flow.handle(.whisperOff) == .nothing)
        #expect(flow.phase == .recording)
        var wait = KeyboardWait()
        wait.sent(KeyboardRequest(id: 5, kind: .start), recording: nil)
        wait.sent(KeyboardRequest(id: 6, kind: .whisperOn), recording: 5)
        #expect(wait.deliver(PhoneResult(id: 5, text: "Hi.")) == .type("Hi.", pressEnter: false))
    }
}
