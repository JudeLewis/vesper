import Foundation

/// The iPhone app's first run (SPEC.md 9.5): one thing on each screen, set-up steps that tick
/// themselves, then practice with the real keyboard. The speech model downloads from the first
/// screen, so the wait for it comes only if it isn't ready by the practice.
public enum FirstRunStep: String, CaseIterable, Sendable {
    case welcome
    case microphone
    /// Turning the keyboard on in Settings.
    case keyboard
    /// Switching to the Vesper keyboard with 🌐. Ticks once it opens with Full Access.
    case switching
    /// The speech model getting ready, if it isn't by now.
    case gettingReady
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

    /// A quiet "Not now" under the main button: the set-up screens someone may not want to finish
    /// yet (Apple's review expects a way into the app without them). There's no Skip in the corner;
    /// the cross there (FirstRun.canClose) isn't on these screens the first time.
    public var hasNotNow: Bool { [.microphone, .keyboard, .switching, .gettingReady].contains(self) }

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
    /// The keyboard has worked here, so Vesper can type in other apps.
    var isSetUp: Bool { canDictate && keyboardOpened }
}

/// Home's card until the keyboard has worked (SPEC.md 9.1): it carries on with the first run.
public struct FinishSettingUp: Equatable, Sendable {
    public let title = "Finish setting up"
    public let line: String
    public let button: String

    /// Nil once the microphone is allowed and the keyboard has opened with Full Access at least once.
    public init?(microphone: SetUp.Microphone, keyboardOn: Bool, keyboardEverOpened: Bool) {
        if microphone != .allowed {
            line = "Vesper needs your mic and its keyboard to type for you."
            button = "Turn on the mic"
        } else if !keyboardOn || !keyboardEverOpened {
            line = "Add the Vesper keyboard to talk in any app."
            button = "Add the keyboard"
        } else {
            return nil
        }
    }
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
            // Not now on the wait, or never switched to the keyboard.
            if next.isPractice, !facts.modelReady || !facts.keyboardOpened { continue }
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
        // Only worth the wait if there's a keyboard to practise with.
        case .gettingReady: facts.isSetUp && !facts.modelReady
        case .switching, .message, .email, .whisper: facts.canDictate
        }
    }

    /// Where to carry on after the app was closed midway. The keyboard has to be brought up again
    /// before any practice.
    public static func resume(_ saved: String?, _ facts: FirstRunFacts) -> FirstRunStep {
        guard let saved = saved.flatMap(FirstRunStep.init), saved != .welcome else { return .welcome }
        let step = saved.isPractice ? .switching : saved
        return step == .done || shows(step, facts) ? step : next(after: .welcome, facts)
    }

    /// The cross in the top corner, which closes it: on every screen when it was opened from the app
    /// (Settings or Home's card), and on the practice when it opened by itself, as the keyboard works
    /// by then. "Walk me through it" once held people in the practice until they'd done it all
    /// (9 Dec 2026). The set-up screens of the first time have Not now instead.
    public static func canClose(_ step: FirstRunStep, openedByItself: Bool) -> Bool {
        !openedByItself || step.isPractice
    }

    /// Carrying on from Home's card: the first screen still to do, past the welcome.
    public static func carryOn(_ facts: FirstRunFacts) -> FirstRunStep { next(after: .welcome, facts) }

    public static func title(of step: FirstRunStep, _ facts: FirstRunFacts) -> String {
        switch step {
        case .welcome: "Talk. Vesper types."
        case .microphone: "First, your mic"
        case .keyboard: "Add the Vesper keyboard"
        case .gettingReady: "Tuning in"
        case .switching: "Switch to Vesper"
        case .message: "Try a message"
        case .email: "Now an email"
        case .whisper: "Now whisper it"
        case .done: facts.isSetUp ? "You're in!" : "Almost there"
        }
    }

    public static func line(for step: FirstRunStep, _ facts: FirstRunFacts) -> String {
        switch step {
        case .welcome: "Speak in any app and it's written for you. Nothing leaves your iPhone."
        case .microphone where facts.microphone == .refused: "Your mic is off for Vesper. Turn it on in Settings to talk."
        case .microphone: "Vesper only listens after you tap the mic, and what you say stays on this iPhone."
        case .keyboard: "Full Access only lets the keyboard talk to Vesper. It never sends anything online."
        case .gettingReady: "Vesper sets itself up on your iPhone, so nothing goes to the cloud. A few minutes the first time. Keep this screen open."
        case .switching: "Hold 🌐 under the keys and pick Vesper."
        case .message: "Tap the mic, read this out, then tap the tick."
        case .email: "Say \u{201C}new paragraph\u{201D} where you want one."
        case .whisper: "Keep it down. Vesper still hears you."
        case .done where facts.isSetUp: "Anywhere you type: hold 🌐, pick Vesper, tap the mic and talk."
        case .done: "Vesper needs your mic and its keyboard to type for you. Finish any time from Home."
        }
    }

    /// The last screen's button: no "Start talking" while the mic or keyboard is still to do.
    public static func doneButton(_ facts: FirstRunFacts) -> String {
        facts.isSetUp ? "Start talking" : "Got it"
    }

    /// The keyboard screen's three steps, which tick together once Vesper is on in Settings.
    public static let keyboardSteps = ["Open Settings and tap Keyboards", "Turn on Vesper", "Turn on Allow Full Access"]

    /// While the speech model downloads, at the bottom of the first screens.
    public static let downloading = "Downloading in the background. Wi-Fi is best for this bit."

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
