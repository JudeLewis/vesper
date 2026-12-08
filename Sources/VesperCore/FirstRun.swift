import Foundation

/// The iPhone app's first run (SPEC.md 9.5): one thing on each screen, set-up steps that tick
/// themselves, then practice with the real keyboard.
public enum FirstRunStep: String, CaseIterable, Sendable {
    case welcome
    case microphone
    /// Turning the keyboard on in Settings.
    case keyboard
    /// The speech model getting ready, if it isn't by now.
    case gettingReady
    /// Switching to the Vesper keyboard with 🌐.
    case switching
    // Practice.
    case message
    case email
    case whisper
    case done

    public var isPractice: Bool { [.message, .email, .whisper].contains(self) }

    /// The screens with a box to type in, so the keyboard stays up from one to the next.
    public var hasTextBox: Bool { self == .switching || isPractice }

    /// Once it's done, the next screen comes by itself.
    public var goesOnByItself: Bool { [.microphone, .keyboard, .gettingReady, .switching].contains(self) }

    /// How far along the line at the top, 0 to 1.
    public var progress: Double {
        Double(Self.allCases.firstIndex(of: self)!) / Double(Self.allCases.count - 1)
    }
}

/// What's true on the iPhone now.
public struct FirstRunFacts: Equatable, Sendable {
    public var microphone = SetUp.Microphone.notAsked
    /// Vesper's keyboard is turned on in Settings.
    public var keyboardOn = false
    /// The keyboard has come up, with Full Access, since the switching screen did.
    public var keyboardOpened = false
    public var modelReady = false
    /// There's something in the practice box.
    public var written = false

    public init() {}

    var canDictate: Bool { microphone == .allowed && keyboardOn }
}

public enum FirstRun {
    /// Whether it opens by itself: the first time only, not for people who had Vesper before it existed.
    public static func opens(finished: Bool, startedBefore: Bool, usedBefore: Bool) -> Bool {
        !finished && (startedBefore || !usedBefore)
    }

    /// A set-up step that's done (it gets a tick), or a practice that worked.
    public static func isDone(_ step: FirstRunStep, _ facts: FirstRunFacts) -> Bool {
        switch step {
        case .welcome, .done: true
        case .microphone: facts.microphone == .allowed
        case .keyboard: facts.keyboardOn
        case .gettingReady: facts.modelReady
        case .switching: facts.keyboardOpened
        case .message, .email, .whisper: facts.written
        }
    }

    /// Set-up that's done already isn't shown. Without the microphone and the keyboard there's
    /// nothing to practise with, so that's skipped too.
    public static func next(after step: FirstRunStep, _ facts: FirstRunFacts) -> FirstRunStep {
        for next in FirstRunStep.allCases.drop(while: { $0 != step }).dropFirst() where shows(next, facts) {
            // Skipped the wait, or never switched to the keyboard.
            if next.hasTextBox, !facts.modelReady || (next.isPractice && !facts.keyboardOpened) { continue }
            return next
        }
        return .done
    }

    public static func back(from step: FirstRunStep, _ facts: FirstRunFacts) -> FirstRunStep? {
        guard step != .done else { return nil }
        // Not to switching: the keyboard is up already, so it would never tick.
        return FirstRunStep.allCases.prefix { $0 != step }.last { $0 != .switching && shows($0, facts) }
    }

    private static func shows(_ step: FirstRunStep, _ facts: FirstRunFacts) -> Bool {
        switch step {
        case .welcome, .done: true
        case .microphone, .keyboard: !isDone(step, facts)
        case .gettingReady: facts.canDictate && !facts.modelReady
        case .switching, .message, .email, .whisper: facts.canDictate
        }
    }

    /// Where to carry on after the app was closed midway. The keyboard has to be brought up again
    /// before any practice.
    public static func resume(_ saved: String?, _ facts: FirstRunFacts) -> FirstRunStep {
        guard let saved = saved.flatMap(FirstRunStep.init), saved != .welcome else { return .welcome }
        let step = saved.isPractice ? .switching : saved
        return step == .done || (shows(step, facts) && !(step.hasTextBox && !facts.modelReady)) ? step : next(after: .welcome, facts)
    }

    public static func title(of step: FirstRunStep, _ facts: FirstRunFacts) -> String {
        switch step {
        case .welcome: "Say it, and it's typed"
        case .microphone: "Let Vesper hear you"
        case .keyboard: "Turn on the keyboard"
        case .gettingReady: "Nearly there"
        case .switching: "Switch to Vesper"
        case .message: "Try a message"
        case .email: "Now an email"
        case .whisper: "Now whisper it"
        case .done: facts.canDictate ? "You're all set" : "Nearly set up"
        }
    }

    public static func line(for step: FirstRunStep, _ facts: FirstRunFacts) -> String {
        switch step {
        case .welcome: "In any app. Your voice never leaves your iPhone."
        case .microphone where facts.microphone == .refused: "The microphone is turned off for Vesper. Turn it on in Settings to dictate."
        case .microphone: "Vesper only writes what you say after you tap the mic, and it all stays on your iPhone."
        case .keyboard: "Full Access lets the keyboard and this app share a few small files. The keyboard sends nothing online."
        case .gettingReady: "Vesper is getting ready to understand you. The first time, it takes a few minutes. Keep this screen open; it stays awake by itself."
        case .switching: "Hold 🌐 at the bottom of the keyboard, then choose Vesper."
        case .message: "Tap the round mic, say this, then tap the tick."
        case .email: "Say the gaps between paragraphs out loud."
        case .whisper: "You can keep it down. Say this under your breath."
        case .done where facts.canDictate: "In any app, hold 🌐 and choose Vesper. Tap the mic, talk, then tap the tick."
        case .done: "To dictate, Vesper needs the microphone and its keyboard. You can carry on any time from Setting up, in the Vesper app."
        }
    }

    /// What to say.
    public static func phrase(for step: FirstRunStep) -> String? {
        switch step {
        case .message: "Running ten minutes late, save me a seat."
        case .email: "Hi Sam, new paragraph, thanks for lunch. See you Friday. New paragraph, best wishes, Alex."
        case .whisper: "Don't wake anyone, I'll be home at eleven."
        default: nil
        }
    }
}
