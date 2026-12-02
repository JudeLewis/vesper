import AppKit
import Sparkle

/// Automatic updates (SPEC.md 10.1), with Sparkle: about once a day Vesper reads the latest
/// release's appcast.xml on GitHub, and a newer, correctly signed version can be installed
/// with one click. Vesper lives in the menu bar, so an update found by the daily check waits
/// in the menu (a gentle reminder) rather than opening a window in the middle of your work.
@MainActor
final class Updates: NSObject, SPUStandardUserDriverDelegate {
    private var controller: SPUStandardUpdaterController?
    /// The version found by the daily check, waiting in the menu.
    private(set) var waiting: String?

    override init() {
        super.init()
        guard Self.available else { return }
        controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: self)
    }

    /// Only an app with an update key in its Info.plist (every release) can update itself;
    /// `swift run` and builds made before the key existed can't.
    static var available: Bool {
        Bundle.main.bundleURL.pathExtension == "app"
            && !((Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") as? String) ?? "").isEmpty
    }

    var isOn: Bool { controller != nil }

    var checksAutomatically: Bool {
        get { controller?.updater.automaticallyChecksForUpdates ?? false }
        set { controller?.updater.automaticallyChecksForUpdates = newValue }
    }

    /// "Check for updates…" in the menu, or the waiting update: Sparkle's own window.
    func checkNow() {
        controller?.checkForUpdates(nil)
    }

    // MARK: Gentle reminders

    nonisolated var supportsGentleScheduledUpdateReminders: Bool { true }

    /// Sparkle shows the update itself only when Vesper has just opened (it's already in front).
    nonisolated func standardUserDriverShouldHandleShowingScheduledUpdate(_ update: SUAppcastItem, andInImmediateFocus immediateFocus: Bool) -> Bool {
        immediateFocus
    }

    nonisolated func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState) {
        guard !handleShowingUpdate else { return }
        let version = update.displayVersionString
        Task { @MainActor in self.waiting = version }
    }

    nonisolated func standardUserDriverDidReceiveUserAttention(forUpdate update: SUAppcastItem) {
        Task { @MainActor in self.waiting = nil }
    }

    nonisolated func standardUserDriverWillFinishUpdateSession() {
        Task { @MainActor in self.waiting = nil }
    }
}
