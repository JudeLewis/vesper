import Foundation

/// The iPhone app's Home page (SPEC.md 9.1).
public enum HomePage {
    /// Night owls get "Good evening" until 5 in the morning.
    public static func greeting(hour: Int) -> String {
        switch hour {
        case 5..<12: "Good morning"
        case 12..<18: "Good afternoon"
        default: "Good evening"
        }
    }

    /// In a word or two, at the top. The keyboard says to wait until it says Ready.
    public static func status(problem: Bool, gettingReady: Bool, downloading: Bool = false) -> String {
        if problem { return "Needs a hand" }
        if gettingReady, downloading { return "Downloading" }
        return gettingReady ? "Tuning in" : "Ready"
    }

    /// While Hebrew's own model downloads beside Parakeet's (SPEC.md 4.14), so it isn't taken for the main one
    /// downloading again.
    public static func hebrewLine(percent: Int) -> String {
        "Downloading the Hebrew model: \(percent)%. You can talk meanwhile."
    }

    /// The last few words in the dictionary, newest first and each once.
    public static func newestWords(_ words: [String], most: Int = 3) -> [String] {
        var found: [String] = []
        for word in words.reversed() where !word.isEmpty && !found.contains(word) { found.append(word) }
        return Array(found.prefix(most))
    }
}
