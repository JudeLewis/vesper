import Foundation

/// When to put the clipboard back after a paste (SPEC.md 4.4). The text goes on the clipboard
/// as a promise, so macOS tells Vesper the moment an app takes it (as Handy does). The old
/// clipboard goes back just after that, but never sooner than 0.6 seconds, as a clipboard
/// history app may have taken it before the app you're in; and after 5 seconds if nothing
/// took it, as the paste went nowhere.
public enum ClipboardTiming {
    public static let soonest: Double = 0.6
    public static let latest: Double = 5
    /// A moment after the app took the text, to be safe.
    public static let afterTaken: Double = 0.1

    /// Seconds after the paste to put the clipboard back. `taken` is how many seconds after
    /// the paste an app took the text, or nil if nothing has yet.
    public static func restoreAfter(taken: Double?) -> Double {
        guard let taken else { return latest }
        return min(latest, max(soonest, taken + afterTaken))
    }
}
