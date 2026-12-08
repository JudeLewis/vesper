import ActivityKit
import AppIntents
import VesperCore

/// The Dynamic Island and Lock Screen while the microphone is on (SPEC.md 9.3). The app says
/// what to show, and VesperIsland draws it. Never any words.
struct IslandAttributes: ActivityAttributes {
    typealias ContentState = IslandGlance
}

/// What its buttons do: iOS runs them in the app, which sets these.
@MainActor
enum IslandButtons {
    static var turnOff: () -> Void = {}
    static var finish: () -> Void = {}
}

struct IslandTurnOff: LiveActivityIntent {
    static let title: LocalizedStringResource = "Turn Vesper's microphone off"
    static let isDiscoverable = false

    @MainActor
    func perform() async throws -> some IntentResult {
        IslandButtons.turnOff()
        return .result()
    }
}

struct IslandFinish: LiveActivityIntent {
    static let title: LocalizedStringResource = "Finish dictating"
    static let isDiscoverable = false

    @MainActor
    func perform() async throws -> some IntentResult {
        IslandButtons.finish()
        return .result()
    }
}
