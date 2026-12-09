import AVFoundation
import Observation
import UIKit
import VesperCore

/// The first run (SPEC.md 9.5): which screen it's on, and what's been done so far. The rules are
/// in VesperCore (FirstRun).
@MainActor
@Observable
final class FirstRunModel {
    private(set) var isShowing: Bool
    private(set) var step = FirstRunStep.welcome
    private(set) var facts = FirstRunFacts()
    /// Not from Settings or Home's card.
    private var openedByItself = true
    /// The practice box.
    var text = "" { didSet { if text != oldValue { check() } } }

    @ObservationIgnored let vesper: PhoneVesper
    @ObservationIgnored private let defaults = UserDefaults.standard
    @ObservationIgnored private var began = Date.now
    @ObservationIgnored private var goingOn: Task<Void, Never>?
    /// So closing it only turns off a mic session it started.
    @ObservationIgnored private var sessionWasOn = false
    private let feel = UINotificationFeedbackGenerator()

    init(vesper: PhoneVesper) {
        self.vesper = vesper
        let saved = defaults.string(forKey: "firstRunStep")
        isShowing = FirstRun.opens(
            finished: defaults.bool(forKey: "firstRunFinished"), startedBefore: saved != nil, usedBefore: vesper.usedBefore)
        guard isShowing else {
            defaults.set(true, forKey: "firstRunFinished")
            return
        }
        facts = look()
        show(FirstRun.resume(saved, facts))
    }

    var isDone: Bool { FirstRun.isDone(step, facts) }

    /// The cross in the top corner.
    var canClose: Bool { FirstRun.canClose(step, openedByItself: openedByItself) }

    /// Again, from the app's own screen.
    func start() {
        openedByItself = false
        sessionWasOn = vesper.sessionOn
        isShowing = true
        facts = FirstRunFacts()
        began = .now
        show(.welcome)
    }

    /// From Home's "Finish setting up" card: back in at the first thing still to do.
    func carryOn() {
        openedByItself = false
        sessionWasOn = vesper.sessionOn
        isShowing = true
        began = .now
        facts = look()
        show(FirstRun.carryOn(facts))
    }

    /// Home's card, looked at afresh: nil once the microphone is allowed and the keyboard has
    /// opened with Full Access.
    func finishSettingUp() -> FinishSettingUp? {
        let now = look()
        return FinishSettingUp(microphone: now.microphone, keyboardOn: now.keyboardOn, keyboardEverOpened: vesper.keyboardOpened != nil)
    }

    /// The keyboard opened the app from another one, so someone's in the middle of dictating.
    /// It's back the next time the app starts, if it isn't finished.
    func getOutOfTheWay() {
        goingOn?.cancel()
        isShowing = false
        vesper.practisingWhisper = false
    }

    /// The cross. It counts as finished, so it doesn't open by itself again; Home's card stays
    /// until the keyboard works. A mic session the practice started ends, as before it began.
    func close() {
        getOutOfTheWay()
        if !sessionWasOn { vesper.endSession("first run closed") }
        finish()
    }

    func goOn() {
        goingOn?.cancel()
        let next = FirstRun.next(after: step, facts)
        if step == .done { finish() } else { show(next) }
    }

    func goBack() {
        goingOn?.cancel()
        if let back = FirstRun.back(from: step, facts) { show(back) }
    }

    func allowMicrophone() {
        Task {
            _ = await AVAudioApplication.requestRecordPermission()
            check()
        }
    }

    func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
    }

    /// Looks again at what's been done. Called every second, as iOS doesn't say when Settings change.
    func check() {
        guard isShowing else { return }
        // Only here: the session goes on in other apps.
        vesper.practisingWhisper = step == .whisper && UIApplication.shared.applicationState == .active
        let wasDone = isDone
        let new = look()
        if facts != new { facts = new }
        guard step.goesOnByItself || step.isPractice, isDone, !wasDone else { return }
        feel.notificationOccurred(.success)
        guard step.goesOnByItself else { return }
        let step = step
        goingOn = Task {
            // Long enough to see the tick.
            try? await Task.sleep(for: .seconds(1))
            if !Task.isCancelled, self.step == step { goOn() }
        }
    }

    private func show(_ new: FirstRunStep) {
        if new != step { text = "" }
        if new == .switching {
            began = .now
            facts.keyboardOpened = false
        }
        step = new
        facts = look()
        defaults.set(new.rawValue, forKey: "firstRunStep")
        vesper.practisingWhisper = new == .whisper
        // So the keyboard can listen straight away, with no trip through the start link.
        if new.hasTextBox, !vesper.sessionOn { Task { _ = await vesper.startSession() } }
        // Done already (the model became ready as the screen came up).
        if new.goesOnByItself, isDone { goOn() }
    }

    private func finish() {
        defaults.set(true, forKey: "firstRunFinished")
        isShowing = false
    }

    private func look() -> FirstRunFacts {
        var facts = FirstRunFacts()
        facts.microphone = switch AVAudioApplication.shared.recordPermission {
        case .granted: .allowed
        case .denied: .refused
        default: .notAsked
        }
        // The keyboards turned on in Settings. Vesper's own is the only one looked for.
        let keyboards = defaults.stringArray(forKey: "AppleKeyboards") ?? []
        facts.keyboardOn = keyboards.contains { $0.hasPrefix((Bundle.main.bundleIdentifier ?? "") + ".keyboard") }
        facts.keyboardOpened = self.facts.keyboardOpened || (step.hasTextBox && vesper.keyboardOpened.map { $0 >= began } ?? false)
        // It can only have come up if it's on, should iOS stop saying.
        if facts.keyboardOpened { facts.keyboardOn = true }
        facts.modelReady = vesper.preparing == nil && vesper.modelProblem == nil
        facts.written = !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return facts
    }
}
