import Foundation

/// iPhone: the quick copy of the speech model, on the main processor, that writes until the Neural
/// Engine's copy is ready (SPEC.md 9.1). On a real iPhone it never got ready (1 Jan 2027), which cost
/// seconds and space at every open and left nothing to say why. So why is kept, and after two tries
/// in a row that didn't work it's left out, until the next version of Vesper or iOS.
public enum QuickCopy {
    public enum Outcome: Equatable, Sendable {
        case ready
        /// The Neural Engine's copy came first, or another model was chosen.
        case notNeeded
        case failed(String)
    }

    /// Two, as one may only have been short of memory for a moment.
    public static let mostFailures = 2

    /// The tries that didn't work, one after another, in one version of Vesper and iOS. A try counts from its
    /// start, so one that iOS closes Vesper in the middle of counts too.
    public struct Note: Codable, Equatable, Sendable {
        public private(set) var version: String
        public private(set) var failures: Int

        public init(version: String, failures: Int = 0) {
            self.version = version
            self.failures = failures
        }

        /// The saved note if it's for this version, or else a fresh one.
        public static func read(_ data: Data?, version: String) -> Note {
            guard let data, let note = try? JSONDecoder().decode(Note.self, from: data), note.version == version
            else { return Note(version: version) }
            return note
        }

        public var saved: Data? { try? JSONEncoder().encode(self) }

        public var isWorthTrying: Bool { failures < QuickCopy.mostFailures }

        public mutating func started() { failures += 1 }

        public mutating func ended(_ outcome: Outcome) {
            switch outcome {
            case .ready: failures = 0
            case .notNeeded: failures = max(0, failures - 1)
            case .failed: break
            }
        }
    }

    /// Why it failed, on one line for the trace: which step, and the error with its code and the one under it.
    public static func why(_ step: String, _ error: any Error) -> String {
        func line(_ error: NSError) -> String { "\(error.domain) \(error.code): \(error.localizedDescription)" }
        let error = error as NSError
        var text = "\(step): \(line(error))"
        if let under = error.userInfo[NSUnderlyingErrorKey] as? NSError { text += " (\(line(under)))" }
        return String(text.split(whereSeparator: \.isNewline).joined(separator: " ").prefix(400))
    }
}
