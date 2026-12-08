import Foundation

/// The iPhone keyboard's emoji page (SPEC.md 9.2), from iPhone/Keyboard/emoji.txt (made by
/// scripts/make-emoji.py).
public struct EmojiList: Equatable, Sendable {
    public struct Group: Equatable, Sendable {
        public let name: String
        public let emoji: [String]
    }

    public let groups: [Group]

    /// One line for each group: its name, a tab, and its emoji.
    public init(_ file: String) {
        groups = file.split(separator: "\n").compactMap { line in
            let parts = line.split(separator: "\t")
            guard parts.count == 2 else { return nil }
            return Group(name: String(parts[0]), emoji: parts[1].split(separator: " ").map(String.init))
        }
    }

    /// With the ones used lately first, if there are any.
    public func with(recent: [String]) -> [Group] {
        (recent.isEmpty ? [] : [Group(name: Self.recentName, emoji: recent)]) + groups
    }

    public static let recentName = "Recently Used"
    public static let mostRecent = 24

    /// The emoji used lately, with one more: newest first, each once.
    public static func recent(_ recent: [String], adding emoji: String) -> [String] {
        Array(([emoji] + recent.filter { $0 != emoji }).prefix(mostRecent))
    }
}
