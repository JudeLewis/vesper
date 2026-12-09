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
        // The keyboard before any wait: the speech model downloads meanwhile.
        #expect(FirstRun.next(after: .keyboard, facts) == .switching)
        facts.keyboardOpened = true
        #expect(FirstRun.next(after: .switching, facts) == .gettingReady)
        facts.modelReady = true
        #expect(FirstRun.next(after: .gettingReady, facts) == .message)
        #expect(FirstRun.next(after: .switching, facts) == .message, "no wait once it's ready")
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
        notSwitched.modelReady = false
        #expect(FirstRun.next(after: .switching, notSwitched) == .done, "no wait without a keyboard to practise with")
        #expect(FirstRun.title(of: .done, notSwitched) == "Almost there")
        #expect(FirstRun.title(of: .done, allDone) == "You're in!")
    }

    @Test func noSkipButNotNowWhereSomeoneCouldGetStuck() {
        let notNow = FirstRunStep.allCases.filter(\.hasNotNow)
        #expect(notNow == [.microphone, .keyboard, .switching, .gettingReady])
        // Each one leads on, so no screen holds anyone in.
        var waiting = allDone
        waiting.modelReady = false
        for step in notNow {
            for facts in [FirstRunFacts(), waiting, allDone] { #expect(FirstRun.next(after: step, facts) != step) }
        }
    }

    @Test func theCrossClosesItFromAnyScreenOnceOpenedFromTheApp() {
        // "Walk me through it" again held people in the practice until they'd done it all (9 Dec 2026).
        for step in FirstRunStep.allCases { #expect(FirstRun.canClose(step, openedByItself: false)) }
        // The first time, only the practice: the keyboard works by then. The set-up screens have Not now.
        let firstTime = FirstRunStep.allCases.filter { FirstRun.canClose($0, openedByItself: true) }
        #expect(firstTime == [.message, .email, .whisper])
        #expect(FirstRunStep.allCases.filter(\.hasNotNow).allSatisfy { !FirstRun.canClose($0, openedByItself: true) })
    }

    @Test func homeCarriesOnUntilTheKeyboardHasWorked() throws {
        let micOff = try #require(FinishSettingUp(microphone: .notAsked, keyboardOn: false, keyboardEverOpened: false))
        #expect(micOff.button == "Turn on the mic")
        let noKeyboard = try #require(FinishSettingUp(microphone: .allowed, keyboardOn: true, keyboardEverOpened: false))
        #expect(noKeyboard.title == "Finish setting up")
        #expect(noKeyboard.button == "Add the keyboard")
        #expect(FinishSettingUp(microphone: .allowed, keyboardOn: true, keyboardEverOpened: true) == nil)
        // Carrying on starts at the first thing still to do, past the welcome.
        #expect(FirstRun.carryOn(FirstRunFacts()) == .microphone)
        var micOn = FirstRunFacts()
        micOn.microphone = .allowed
        #expect(FirstRun.carryOn(micOn) == .keyboard)
        micOn.keyboardOn = true
        #expect(FirstRun.carryOn(micOn) == .switching)
        // The last screen only says "Start talking" once Vesper can type.
        #expect(FirstRun.doneButton(micOn) == "Got it")
        #expect(FirstRun.doneButton(allDone) == "Start talking")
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
        #expect(FirstRun.resume("email", waiting) == .switching)
        #expect(FirstRun.resume("gettingReady", waiting) == .gettingReady)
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
