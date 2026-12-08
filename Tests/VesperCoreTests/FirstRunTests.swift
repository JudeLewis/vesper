import Foundation
import Testing
@testable import VesperCore

@Suite("9.5 Setting up on iPhone: the first run")
struct FirstRunTests {
    private var allDone: FirstRunFacts {
        var facts = FirstRunFacts()
        facts.microphone = .allowed
        facts.keyboardOn = true
        facts.keyboardOpened = true
        facts.modelReady = true
        return facts
    }

    /// The screens seen, pressing on from the first.
    private func screens(_ facts: FirstRunFacts) -> [FirstRunStep] {
        var seen = [FirstRunStep.welcome]
        while seen.last != .done { seen.append(FirstRun.next(after: seen.last!, facts)) }
        return seen
    }

    @Test func opensOnlyTheFirstTime() {
        #expect(FirstRun.opens(finished: false, startedBefore: false, usedBefore: false))
        #expect(FirstRun.opens(finished: false, startedBefore: true, usedBefore: true))
        #expect(!FirstRun.opens(finished: true, startedBefore: true, usedBefore: true))
        // Had Vesper before the first run existed.
        #expect(!FirstRun.opens(finished: false, startedBefore: false, usedBefore: true))
    }

    @Test func someoneNewSeesTheSetUpFirst() {
        #expect(FirstRun.next(after: .welcome, FirstRunFacts()) == .microphone)
        var facts = FirstRunFacts()
        facts.microphone = .allowed
        #expect(FirstRun.next(after: .microphone, facts) == .keyboard)
        facts.keyboardOn = true
        #expect(FirstRun.next(after: .keyboard, facts) == .gettingReady)
        facts.modelReady = true
        #expect(FirstRun.next(after: .gettingReady, facts) == .switching)
        facts.keyboardOpened = true
        #expect(FirstRun.next(after: .switching, facts) == .message)
    }

    @Test func setUpAlreadyDoneIsLeftOut() {
        #expect(screens(allDone) == [.welcome, .switching, .message, .email, .whisper, .done])
    }

    @Test func noPracticeWithoutTheMicrophoneOrKeyboard() {
        #expect(screens(FirstRunFacts()) == [.welcome, .microphone, .keyboard, .done])
        var refused = allDone
        refused.microphone = .refused
        #expect(screens(refused) == [.welcome, .microphone, .done])
        #expect(FirstRun.title(of: .done, refused) != FirstRun.title(of: .done, allDone))
    }

    @Test func skippingTheWaitOrTheSwitchSkipsThePractice() {
        var waiting = allDone
        waiting.modelReady = false
        #expect(FirstRun.next(after: .gettingReady, waiting) == .done)
        var notSwitched = allDone
        notSwitched.keyboardOpened = false
        #expect(FirstRun.next(after: .switching, notSwitched) == .done)
    }

    @Test func practiceGoesOnOnceThereIsText() {
        for step in FirstRunStep.allCases where step.isPractice {
            #expect(!FirstRun.isDone(step, allDone))
            #expect(!step.goesOnByItself)
            #expect(FirstRun.phrase(for: step) != nil)
        }
        var written = allDone
        written.written = true
        #expect(FirstRun.isDone(.message, written))
    }

    @Test func goingBack() {
        #expect(FirstRun.back(from: .welcome, allDone) == nil)
        #expect(FirstRun.back(from: .switching, allDone) == .welcome)
        #expect(FirstRun.back(from: .email, allDone) == .message)
        // The keyboard is up already, so there'd be no switch to wait for.
        #expect(FirstRun.back(from: .message, allDone) == .welcome)
        #expect(FirstRun.back(from: .done, allDone) == nil)
        #expect(FirstRun.back(from: .keyboard, FirstRunFacts()) == .microphone)
    }

    @Test func carriesOnWhereItLeftOff() {
        #expect(FirstRun.resume(nil, FirstRunFacts()) == .welcome)
        #expect(FirstRun.resume("nonsense", FirstRunFacts()) == .welcome)
        #expect(FirstRun.resume("keyboard", FirstRunFacts()) == .keyboard)
        // Turned on meanwhile.
        #expect(FirstRun.resume("keyboard", allDone) == .switching)
        // The keyboard has to come up again first.
        #expect(FirstRun.resume("email", allDone) == .switching)
        var waiting = allDone
        waiting.modelReady = false
        #expect(FirstRun.resume("email", waiting) == .gettingReady)
        #expect(FirstRun.resume("done", allDone) == .done)
    }

    @Test func theLineAtTheTopOnlyGoesForwards() {
        let progress = FirstRunStep.allCases.map(\.progress)
        #expect(progress == progress.sorted())
        #expect(progress.first == 0 && progress.last == 1)
    }

    @Test func theKeyboardSaysWhenItOpened() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "vesper-first-run-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = LinkStore(folder: folder)
        #expect(store.keyboardOpened() == nil)
        let now = Date(timeIntervalSince1970: 1_000_000)
        store.saveKeyboardOpened(at: now)
        #expect(store.keyboardOpened() == now)
    }
}

@Suite("9.5 Setting up on iPhone: the flock")
struct FlockTests {
    @Test func theSameBirdsEachTime() {
        #expect(Flock(count: 50).birds == Flock(count: 50).birds)
        #expect(Flock(count: 0).birds.isEmpty)
    }

    @Test func staysOnScreenHoweverLoud() {
        for bird in Flock(count: 200).birds {
            for time in stride(from: 0.0, to: 30, by: 1.7) {
                let place = Flock.place(bird, time: time) { _ in 5 }
                #expect((0...1).contains(place.down))
                #expect((-0.02...1.02).contains(place.across))
            }
        }
    }

    @Test func spreadsOutAsYouGetLouder() {
        func spread(_ loudness: Double) -> Double {
            Flock(count: 200).birds.map { abs(Flock.place($0, time: 3) { _ in loudness }.down - 0.5) }.reduce(0, +)
        }
        #expect(spread(1) > spread(0.4) * 1.3)
        #expect(spread(0.4) > spread(0))
    }

    @Test func swellsQuicklyAndSettlesSlowly() {
        var voice = FlockVoice()
        #expect(voice.loudness(0) == 0)
        for frame in 0...6 { voice.hear(1, at: Double(frame) / 30) }
        let loud = voice.loudness(0)
        #expect(loud > 0.8)
        for frame in 7...13 { voice.hear(0, at: Double(frame) / 30) }
        #expect(voice.loudness(0) > 0.3)
        // The middle heard it first; the ends are still to come.
        #expect(voice.loudness(0.2) > voice.loudness(0))
        for frame in 14...200 { voice.hear(0, at: Double(frame) / 30) }
        #expect(voice.loudness(0) < 0.01)
        #expect(voice.loudness(9) < 0.01)
    }
}
