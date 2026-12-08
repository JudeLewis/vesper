import SwiftUI
import VesperCore

extension Tone {
    /// Its place in the sky.
    var symbol: String {
        switch self {
        case .polished: "star.fill"
        case .relaxed: "sun.horizon.fill"
        case .lowKey: "moon.fill"
        case .bright: "sun.max.fill"
        }
    }
}
