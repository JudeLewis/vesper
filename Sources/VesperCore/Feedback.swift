import Foundation

/// Send feedback (SPEC.md 10.3): a short web form the person fills in and sends from their own
/// browser. They see every word first, and Vesper's maker gets nothing unless they send it.
public enum Feedback {
    /// The form's pre-filled link, ending in `=DETAILS`, the box Vesper fills in. A form made for
    /// Vesper, so no one's own email address is in the app or its code.
    public static let form = "https://docs.google.com/forms/d/e/1FAIpQLSdBFLlTWTGEUPNF79dwdhBAYBYW20vxjR0Q8bJJFtXkr8Lsag/viewform?usp=pp_url&entry.974407184=DETAILS"
    /// What stands in the form's link for the details, until Vesper fills them in.
    static let placeholder = "DETAILS"

    /// The details, one a line, such as ("Vesper", "1.1 (202612112200)"). Only versions and
    /// settings, never text.
    public static func text(_ details: [(String, String)]) -> String {
        details.map { "\($0.0): \($0.1)" }.joined(separator: "\n")
    }

    /// Opens the form in the person's browser, with the details box filled in.
    public static func link(_ details: [(String, String)], form: String = form) -> URL? {
        guard form.hasSuffix("=" + placeholder) else { return nil }
        return URL(string: form.dropLast(placeholder.count) + escaped(text(details)))
    }

    /// The form with nothing filled in, for the iPhone: a plain link to a web page, so the App
    /// Store's "Data Not Collected" stays true (decided 17 Dec 2026).
    public static func page(form: String = form) -> URL? {
        guard form.hasSuffix("=" + placeholder), let query = form.firstIndex(of: "?") else { return nil }
        return URL(string: String(form[..<query]))
    }

    /// Letters, numbers and a few marks stay; the rest is written as % codes. A "+" or "&" left
    /// as it is would end up as a space, or end the details.
    static func escaped(_ text: String) -> String {
        text.addingPercentEncoding(withAllowedCharacters: CharacterSet(charactersIn:
            "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")) ?? ""
    }

    /// What goes in the details box: the versions, the device's model, whether Apple Intelligence
    /// can be used (many problems come down to it) and a few settings. Never anything typed or said.
    public static func details(app: String, system: String, version: String, model: String, ai: AIState,
                               speech: String, aiTidy: Bool, british: Bool, languages: SpokenLanguages = .english) -> [(String, String)] {
        [("Vesper", app), (system, "\(version), \(model)"), ("Apple Intelligence", name(ai)),
         ("Speech", speech), ("AI tidy-up", aiTidy ? "On" : "Off"), ("English", british ? "UK" : "US")]
            // The languages ticked, unless English alone (SPEC.md 4.14), by their names in English.
            + (languages.only?.isEnglish == true ? [] : [("Languages", languages.list.map(\.inEnglish).joined(separator: ", "))])
    }

    /// Whether Apple Intelligence can be used, in a few words.
    public static func name(_ state: AIState) -> String {
        switch state {
        case .on: "On"
        case .cantRun: "Not on this device"
        case .turnedOff: "Turned off"
        case .needsUpdate: "Needs a system update"
        case .gettingReady: "Downloading"
        case .unavailable: "Unavailable"
        }
    }

    /// The device's model, such as "iPhone17,3" or "Mac15,12", from the system's own name for it.
    public static func model(_ machine: [CChar]) -> String {
        String(decoding: machine.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
    }

    /// "1.1 (202612112200)", from the app's own version and build number.
    public static func version(_ short: String?, build: String?) -> String {
        [short ?? "?", build.map { "(\($0))" }].compactMap { $0 }.joined(separator: " ")
    }
}
