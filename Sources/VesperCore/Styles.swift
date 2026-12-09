import Foundation

/// How dictations are written (SPEC.md 4.7): the tone for each app on the Mac. The iPhone has the
/// first four (Tone), with the same names, symbols and lines; As said and Code are the Mac's own.
/// Casual (no capital or full stop at the ends) went on 9 Dec 2026, as it was too close to
/// Low-key: a saved Casual reads as Low-key.
public enum WritingStyle: String, CaseIterable, Sendable {
    /// Capitals and full stops, tidied by the AI.
    case normal
    /// Capitals, but no full stop at the end: for chats.
    case relaxed
    /// All small letters ("I" and names kept), commas rather than full stops: for quick chats.
    case veryCasual
    /// Ends with an exclamation mark.
    case bright
    /// No AI tidy-up and no "no wait" fix: your words as the speech model heard them, for notes.
    case asSaid
    /// For code and the command line: no AI, no capital at the start, no full stop at the end.
    case code

    /// Also for the menu item that holds the choice: "Tone in Messages: Relaxed".
    public var name: String {
        switch self {
        case .normal: "Polished"
        case .relaxed: "Relaxed"
        case .veryCasual: "Low-key"
        case .bright: "Bright"
        case .asSaid: "As said"
        case .code: "Code"
        }
    }

    /// What it's for, written the way the tone writes: under its name on the Mac's menu and the
    /// iPhone's Tone page.
    public var line: String {
        switch self {
        case .normal: "Proper capitals and full stops. For work."
        case .relaxed: "Capitals, no full stop at the end. For chats"
        case .veryCasual: "all small letters, barely any punctuation, for your people"
        case .bright: "Ends on a high. For good news!"
        case .asSaid: "Exactly as you said it, no AI. For notes"
        case .code: "For code and the Terminal. No AI, no capital, no full stop"
        }
    }

    /// Its place in the sky (an SF Symbol), the same on the Mac and the iPhone.
    public var symbol: String {
        switch self {
        case .normal: "star.fill"
        case .relaxed: "sun.horizon.fill"
        case .veryCasual: "moon.fill"
        case .bright: "sun.max.fill"
        case .asSaid: "quote.bubble.fill"
        case .code: "chevron.left.forwardslash.chevron.right"
        }
    }

    /// On the Mac only, below a line in its menu: the iPhone has no use for them.
    public var isMacOnly: Bool { self == .asSaid || self == .code }

    /// A saved choice, with Casual (gone on 9 Dec 2026) read as Low-key.
    public init?(saved: String) {
        self.init(rawValue: saved == "casual" ? WritingStyle.veryCasual.rawValue : saved)
    }

    /// Whether Apple Intelligence may tidy or fix the words.
    public var usesAI: Bool { self != .asSaid && self != .code }
}

/// The iPhone's tones (SPEC.md 4.7), chosen on the keyboard or in the app. A keyboard can't tell
/// which app it's in, so a tone stays until it's changed.
public enum Tone: String, Codable, CaseIterable, Sendable {
    case polished, relaxed, lowKey, bright

    public var style: WritingStyle {
        switch self {
        case .polished: .normal
        case .relaxed: .relaxed
        case .lowKey: .veryCasual
        case .bright: .bright
        }
    }

    public var name: String { style.name }

    /// The name, what it's for, and a message, each written the way the tone writes.
    public var styledName: String { write(name + ".") }

    public var line: String { style.line }

    public var symbol: String { style.symbol }

    public var sample: String { write("Hi, are you free on Friday? I\u{2019}d love to catch up.") }

    /// Short enough for a small card.
    public var shortSample: String { write("See you at six.") }

    /// Text as this tone writes it.
    public func write(_ text: String) -> String { Tidy.written(text, in: style) }
}

/// The style for each app, by bundle id. Apps not listed are Polished.
public struct AppStyles: Equatable, Sendable {
    public private(set) var styles: [String: WritingStyle]

    /// Messages and WhatsApp start relaxed (SPEC.md 4.7).
    public static let starting: [String: WritingStyle] = ["com.apple.MobileSMS": .relaxed, "net.whatsapp.WhatsApp": .relaxed]

    /// From saved settings; before 18 Nov 2026 only a list of casual apps was saved. Casual is
    /// Low-key now.
    public init(saved: [String: String]?, casualApps: [String]? = nil) {
        if let saved {
            styles = saved.compactMapValues(WritingStyle.init(saved:))
        } else if let casualApps {
            styles = Dictionary(uniqueKeysWithValues: casualApps.map { ($0, WritingStyle.veryCasual) })
        } else {
            styles = Self.starting
        }
    }

    public func style(for app: String?) -> WritingStyle {
        app.flatMap { styles[$0] } ?? .normal
    }

    public mutating func set(_ style: WritingStyle, for app: String) {
        styles[app] = style == .normal ? nil : style
    }

    /// What to save.
    public var saved: [String: String] { styles.mapValues(\.rawValue) }
}

extension Tidy {
    /// Text written in a style.
    static func written(_ text: String, in style: WritingStyle, keeping words: [WordEntry] = []) -> String {
        switch style {
        case .normal, .asSaid: text
        case .relaxed: withoutLastStop(text)
        case .code: casual(text, keeping: words)
        case .veryCasual: veryCasual(text, keeping: words)
        case .bright: bright(text)
        }
    }

    /// No full stop at the very end. Three dots stay.
    static func withoutLastStop(_ text: String) -> String {
        text.hasSuffix(".") && !text.hasSuffix("..") ? String(text.dropLast()) : text
    }

    /// Bright style: the last full stop becomes an exclamation mark. Not in the middle of a
    /// sentence, nor after a question.
    static func bright(_ text: String) -> String {
        let without = withoutLastStop(text)
        return without == text ? text : without + "!"
    }

    /// Low-key style: casual, then every word in small letters except "I", words with
    /// capitals inside (iPhone, NHS) and names in the word list, and full stops inside
    /// become commas: "Sounds good. See you at 6" becomes "sounds good, see you at 6".
    public static func veryCasual(_ text: String, keeping words: [WordEntry] = []) -> String {
        let names = Set(words.map(\.written).filter { $0.first?.isUppercase == true }.flatMap { $0.split(separator: " ").map(String.init) })
        var result = ""
        var word = ""
        func flush() {
            let plain = word.replacingOccurrences(of: "\u{2019}", with: "'")
            let isI = plain == "I" || plain.hasPrefix("I'")
            let keep = isI || word.dropFirst().contains(where: \.isUppercase) || names.contains(word)
            result += keep ? word : word.lowercased()
            word = ""
        }
        for character in casual(text, keeping: words) {
            if character.isLetter || character == "'" || character == "\u{2019}" { word.append(character) } else { flush(); result.append(character) }
        }
        flush()
        // Not after a list number ("1. buy milk") or a single letter ("e.g. this").
        return result.replacingOccurrences(
            of: "(?m)(?<=\\p{L}\\p{L}|[\\p{N})\\]\"'\u{2019}\u{201D}])(?<!^\\p{N}|^\\p{N}\\p{N})\\.(?= +\\p{Ll})", with: ",",
            options: .regularExpression)
    }
}
