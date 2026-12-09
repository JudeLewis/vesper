/// The set-up window on the Mac (SPEC.md 7.5): what macOS has to allow before Vesper
/// works, the speech model's download, what each step's button does, and when the
/// window opens by itself.
public enum SetUpStep: CaseIterable, Sendable {
    case microphone, accessibility, fnKey, speechModel
}

/// How far a step has got.
public enum StepState: Equatable, Sendable {
    case done
    /// Waiting for you: the step's button does it.
    case needsYou
    /// The speech model getting ready (downloading it the first time). No number: the speech
    /// library counts each model file from 0 to 1 in turn, twice, so its own one jumps back.
    case working
    case failed
}

/// What a step's button does.
public enum SetUpAction: Equatable, Sendable {
    /// macOS's own question (the microphone, or Accessibility the first time).
    case ask
    /// The right page of System Settings, once macOS won't ask again.
    case openSettings
    /// Try the speech model's download again.
    case tryAgain
    /// No button: the step is done, or the download is under way.
    case none
}

public struct SetUp: Equatable, Sendable {
    public enum Microphone: Equatable, Sendable { case notAsked, allowed, refused }
    public enum Model: Equatable, Sendable { case loading, ready, failed }

    public var microphone: Microphone
    /// Vesper is watching the keyboard (FnKeyMonitor started), so Accessibility, and
    /// Input Monitoring where macOS wants it, are allowed.
    public var watchingKeys: Bool
    /// Accessibility is on (AXIsProcessTrusted), whether or not the keyboard can be watched yet.
    public var accessibilityAllowed: Bool
    /// System Settings > Keyboard > "Press 🌐 key to" is Do Nothing.
    public var fnKeyDoesNothing: Bool
    public var model: Model
    /// Accessibility's own question has been shown (kept across launches): macOS doesn't show
    /// it twice, so the button opens System Settings instead.
    public var askedForAccessibility: Bool
    /// What this Mac's System Settings calls Accessibility (accessibilityName(macOS:)).
    public var accessibilityName = "Accessibility"

    /// macOS 27 renamed Accessibility, under Privacy & Security, to Device Control and Data Access.
    public static func accessibilityName(macOS major: Int) -> String {
        major >= 27 ? "Device Control and Data Access" : "Accessibility"
    }

    public init(microphone: Microphone, watchingKeys: Bool, accessibilityAllowed: Bool = false,
                fnKeyDoesNothing: Bool, model: Model, askedForAccessibility: Bool = false) {
        self.microphone = microphone
        self.watchingKeys = watchingKeys
        self.accessibilityAllowed = accessibilityAllowed
        self.fnKeyDoesNothing = fnKeyDoesNothing
        self.model = model
        self.askedForAccessibility = askedForAccessibility
    }

    /// Accessibility is on, yet the keyboard can't be watched: some macOS versions want
    /// Input Monitoring as well.
    public var needsInputMonitoring: Bool { !watchingKeys && accessibilityAllowed }

    public func state(of step: SetUpStep) -> StepState {
        switch step {
        case .microphone: microphone == .allowed ? .done : .needsYou
        case .accessibility: watchingKeys ? .done : .needsYou
        case .fnKey: fnKeyDoesNothing ? .done : .needsYou
        case .speechModel:
            switch model {
            case .ready: .done
            case .failed: .failed
            case .loading: .working
            }
        }
    }

    public func action(for step: SetUpStep) -> SetUpAction {
        switch (step, state(of: step)) {
        case (_, .done), (_, .working): .none
        case (.speechModel, _): .tryAgain
        case (.microphone, _): microphone == .refused ? .openSettings : .ask
        case (.accessibility, _): askedForAccessibility ? .openSettings : .ask
        case (.fnKey, _): .openSettings
        }
    }

    /// Something only you can do: a permission or the Fn key setting.
    public var needsYou: Bool { SetUpStep.allCases.contains { state(of: $0) == .needsYou } }

    /// The window opens by itself when Vesper starts without the microphone or the keyboard,
    /// as it can't work without them. The Fn key setting alone doesn't open it (some people
    /// keep 🌐 for something else), nor does the download: the menu shows those.
    public var opensAtLaunch: Bool { microphone != .allowed || !watchingKeys }

    /// The step to do next: the first, in order, that needs you or failed.
    public var next: SetUpStep? {
        SetUpStep.allCases.first { [.needsYou, .failed].contains(state(of: $0)) }
    }

    /// Everything done: time to try it.
    public var ready: Bool { SetUpStep.allCases.allSatisfy { state(of: $0) == .done } }

    /// The line under the window's title.
    public var headline: String {
        if ready { return "You're in! Try it in the box below." }
        if needsYou {
            let left = SetUpStep.allCases.filter { state(of: $0) == .needsYou }.count
            return left == 1 ? "One thing to set up, then double-tap Fn and talk." : "\(Self.number(left).capitalisedFirst) things to set up, then double-tap Fn and talk."
        }
        if model == .failed { return "The download stopped. Check your connection and free space, then try again." }
        return "Almost there. Vesper is tuning in."
    }

    public func title(of step: SetUpStep) -> String {
        switch step {
        case .microphone: "Microphone"
        case .accessibility: needsInputMonitoring ? "Input Monitoring" : accessibilityName
        case .fnKey: "The 🌐 Fn key"
        case .speechModel: "Tuning in"
        }
    }

    /// The sentence under a step's title: why it's needed, or how it stands.
    public func detail(of step: SetUpStep) -> String {
        switch (step, state(of: step)) {
        case (.microphone, .done): "Allowed. Vesper only listens while you talk."
        case (.microphone, _) where microphone == .refused:
            "Your mic is off for Vesper. In System Settings, turn on Vesper under Microphone."
        case (.microphone, _): "So Vesper can hear you. What you say stays on this Mac."
        case (.accessibility, .done): "Allowed, so Fn and pasting work."
        case (.accessibility, _) where needsInputMonitoring:
            "\(accessibilityName) is on, but this Mac also wants Input Monitoring before Vesper can notice the Fn key. In System Settings, turn on Vesper under Input Monitoring."
        case (.accessibility, _) where askedForAccessibility:
            "In System Settings, turn on Vesper under \(accessibilityName). This ticks itself once it's on."
        case (.accessibility, _): "So Vesper can notice the Fn key and put your words where your cursor is."
        case (.fnKey, .done): "Set to Do Nothing, so Fn is Vesper's."
        case (.fnKey, _):
            "In Keyboard settings, set \u{201C}Press 🌐 key to\u{201D} to Do Nothing, so the emoji picker doesn't open."
        case (.speechModel, .done): "Ready. Vesper turns speech into text right here on this Mac."
        case (.speechModel, .failed): "The download stopped. Check your connection and that this Mac has free space, then try again."
        // Not "downloading": after an update it's already here and only gets ready for the chip.
        case (.speechModel, _): "Getting ready. A few minutes the first time, as it includes a download."
        }
    }

    /// The step's button, or nil when it has none.
    public func buttonTitle(for step: SetUpStep) -> String? {
        switch (step, action(for: step)) {
        case (_, .none): nil
        case (_, .tryAgain): "Try Again"
        case (.fnKey, _): "Open Keyboard Settings"
        case (_, .openSettings): "Open System Settings"
        case (_, .ask): "Allow"
        }
    }

    private static func number(_ count: Int) -> String {
        ["no", "one", "two", "three", "four"][min(count, 4)]
    }
}

private extension String {
    var capitalisedFirst: String { prefix(1).uppercased() + dropFirst() }
}
