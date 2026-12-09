/// iPhone (SPEC.md 9.1): what Apple Intelligence can do on this phone, and what the
/// Vesper app says when it can't help. Without it, speech to text and the fixed rules
/// work as ever; the AI tidy-up, the "no wait, I mean" fix and Command Mode don't.
public enum AIState: String, Sendable, CaseIterable {
    /// Ready to use.
    case on
    /// The iPhone's chip can't run it: older than an iPhone 15 Pro.
    case cantRun
    /// The iPhone can run it, but it's turned off in Settings.
    case turnedOff
    /// The iPhone can run it, but Vesper needs iOS 26 to use it.
    case needsUpdate
    /// It's on, but its model is still downloading, or was removed to make space.
    case gettingReady
    /// Not there, for a reason iOS didn't give.
    case unavailable
}

/// A card on Home saying why the writing isn't tidied, and what to do about it.
public struct AINotice: Equatable, Sendable {
    /// An SF Symbol.
    public let symbol: String
    public let title: String
    public let body: String
    /// Numbered steps under the words, if any.
    public let steps: [String]
    /// "Got it" hides it; one that can't be hidden goes by itself.
    public let canHide: Bool
    /// "What works without it" opens the list of what works and what needs it.
    public let explains: Bool
}

public enum AppleIntelligence {
    /// The iPhone 15 Pro and Pro Max ("iPhone16,1" and "iPhone16,2") were the first that
    /// can run Apple Intelligence; every iPhone since has a higher first number.
    public static func canRun(machine: String) -> Bool {
        guard machine.hasPrefix("iPhone"),
              let first = Int(machine.dropFirst("iPhone".count).prefix(while: \.isNumber)) else { return false }
        return first >= 16
    }

    /// Before iOS 26 Vesper can't ask Apple Intelligence anything, so the iPhone's model decides.
    public static func stateBeforeIOS26(machine: String) -> AIState {
        canRun(machine: machine) ? .needsUpdate : .cantRun
    }

    /// The card on Home, or nil when there's nothing to say.
    public static func notice(for state: AIState) -> AINotice? {
        switch state {
        case .on, .unavailable:
            nil
        case .cantRun:
            AINotice(
                symbol: "cpu",
                title: "No Apple Intelligence on this iPhone",
                body: "Vesper still types everything you say. The extra polish needs an iPhone 15 Pro or newer.",
                steps: [], canHide: true, explains: true)
        case .turnedOff:
            AINotice(
                symbol: "sparkles",
                title: "Turn on Apple Intelligence for extra polish",
                body: "Vesper will tidy grammar and fix \u{201C}no wait, I mean\u{201D} too.",
                steps: ["Open Settings.", "Tap Apple Intelligence & Siri.", "Turn it on."],
                canHide: true, explains: false)
        case .needsUpdate:
            AINotice(
                symbol: "arrow.down.circle",
                title: "Update iOS for extra polish",
                body: "Vesper needs iOS 26 to use Apple Intelligence: Settings, General, Software Update.",
                steps: [], canHide: true, explains: false)
        case .gettingReady:
            AINotice(
                symbol: "hourglass",
                title: "Apple Intelligence is downloading",
                body: "It needs about 7 GB free. Vesper types as usual meanwhile; this note goes by itself.",
                steps: [], canHide: false, explains: false)
        }
    }

    /// Whether Home shows the card. `hidden` is the state whose card "Got it" last hid,
    /// so a new reason (turned off, then downloading) shows its own card again.
    public static func showsNotice(_ state: AIState, hidden: String?) -> Bool {
        guard let notice = notice(for: state) else { return false }
        return !notice.canHide || hidden != state.rawValue
    }

    /// Under the AI switches in Settings, which can't be turned on, or nil when they work.
    public static func settingsLine(for state: AIState) -> String? {
        switch state {
        case .on: nil
        case .cantRun: "Needs an iPhone 15 Pro or newer"
        case .turnedOff: "Turn on Apple Intelligence first"
        case .needsUpdate: "Needs iOS 26 or newer"
        case .gettingReady: "Apple Intelligence is downloading"
        case .unavailable: "Apple Intelligence isn\u{2019}t available right now"
        }
    }

    /// Under the "How it writes" card in Settings.
    public static func settingsNote(for state: AIState) -> String? {
        state == .cantRun ? "Apple Intelligence needs an iPhone 15 Pro or newer. Everything else works the same." : nil
    }

    // MARK: What works without it

    public static let differenceIntro =
        "Vesper turns speech into text on every iPhone. Its tidy-up uses Apple Intelligence, which needs an iPhone 15 Pro or newer."
    public static let works = [
        "Speech to text, on your iPhone", "Punctuation you say out loud", "Numbers, times and money",
        "Your dictionary and snippets", "Tones and the keyboard",
    ]
    public static let needsIt = [
        "Tidying grammar and small slips", "Fixing \u{201C}no wait, I mean\u{201D}", "Rewriting text by voice",
    ]
    public static let differenceNote =
        "Vesper never sends your words to the cloud to make up for it. Everything stays on your iPhone."
}
