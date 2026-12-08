@preconcurrency import ActivityKit
import UIKit
import VesperCore

/// Tells the Dynamic Island and Lock Screen what Vesper is doing (SPEC.md 9.3).
@MainActor
final class Island {
    private var activity: Activity<IslandAttributes>?
    private var shown: IslandGlance?
    /// So changes arrive in order.
    private var last: Task<Void, Never>?

    init() {
        // Any left from before iOS closed the app.
        for old in Activity<IslandAttributes>.activities { end(old) }
        // iOS only lets one start with the app on screen: if it was refused, this is the time.
        NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.activity == nil, let glance = self.shown else { return }
                self.shown = nil
                self.show(glance)
            }
        }
    }

    /// Nil once the microphone is off. Only does anything when it's changed.
    func show(_ glance: IslandGlance?) {
        guard glance != shown else { return }
        shown = glance
        guard let glance else {
            if let activity {
                // With the microphone off, iOS would pause the app before this was done.
                let background = UIApplication.shared.beginBackgroundTask(withName: "Ending the Dynamic Island")
                end(activity)
                inTurn { UIApplication.shared.endBackgroundTask(background) }
            }
            activity = nil
            return
        }
        let content = ActivityContent(state: glance, staleDate: glance.stale(saidAt: .now))
        if let activity {
            inTurn { await activity.update(content) }
        } else {
            // The user may have turned these off for Vesper, which works without.
            activity = try? Activity.request(attributes: IslandAttributes(), content: content)
        }
    }

    private func end(_ activity: Activity<IslandAttributes>) {
        inTurn { await activity.end(nil, dismissalPolicy: .immediate) }
    }

    private func inTurn(_ change: @escaping @MainActor () async -> Void) {
        last = Task { [last] in
            await last?.value
            await change()
        }
    }
}
