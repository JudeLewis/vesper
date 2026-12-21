import Foundation

/// The language Vesper writes (SPEC.md 4.14): English, with every rule Vesper has, or one of the
/// other 24 languages Parakeet Ultra hears, or Hebrew with its own model, written as the speech model
/// hears it with only the steps that work in any language. UK or US English stays its own choice
/// (`british`, SPEC.md 4.1).
public struct DictationLanguage: Hashable, Sendable, Identifiable {
    /// Its two-letter code ("fr"), as saved.
    public let id: String
    /// Its own name ("Français"), as Settings shows it.
    public let name: String
    /// Its name in English ("French"), in grey under its own.
    public let inEnglish: String

    public var isEnglish: Bool { id == Self.english.id }

    /// Bark 3.0 and Bark 3.0 Clean hear only English, so any other language uses Parakeet Ultra,
    /// apart from Hebrew.
    public var needsUltra: Bool { !isEnglish && !isHebrew }

    /// Hebrew, which Parakeet doesn't hear: ivrit.ai's Hebrew Whisper (`HebrewModel`) hears it instead.
    public var isHebrew: Bool { id == "he" }

    /// Parakeet's models can show words as you speak (Type as I speak, SPEC.md 2.9); the Hebrew
    /// model writes them once you stop.
    public var typesAsYouSpeak: Bool { !isHebrew }

    public static let english = DictationLanguage(id: "en", name: "English", inEnglish: "English")
    public static let hebrew = DictationLanguage(id: "he", name: "עברית", inEnglish: "Hebrew")

    /// Apple's on-device model tidies it (SPEC.md 4.11): English and the eight others macOS 27
    /// and iOS 27 list among its languages (checked 21 Dec 2026). The rest come out as said.
    public var isTidiedByAI: Bool { Self.tidiedByAI.contains(id) }
    static let tidiedByAI: Set<String> = ["en", "fr", "de", "es", "it", "pt", "nl", "sv", "da"]

    /// The language with this two-letter code, if Vesper offers it.
    public init?(code: String) {
        guard let found = Self.all.first(where: { $0.id == code }) else { return nil }
        self = found
    }

    /// The other languages Parakeet Ultra hears (FluidAudio's ParakeetUltra.md: 25 with English),
    /// and Hebrew, in the order of their names in English, as most people looking for one will know it.
    public static let others: [DictationLanguage] = [
        DictationLanguage(id: "bg", name: "Български", inEnglish: "Bulgarian"),
        DictationLanguage(id: "hr", name: "Hrvatski", inEnglish: "Croatian"),
        DictationLanguage(id: "cs", name: "Čeština", inEnglish: "Czech"),
        DictationLanguage(id: "da", name: "Dansk", inEnglish: "Danish"),
        DictationLanguage(id: "nl", name: "Nederlands", inEnglish: "Dutch"),
        DictationLanguage(id: "et", name: "Eesti", inEnglish: "Estonian"),
        DictationLanguage(id: "fi", name: "Suomi", inEnglish: "Finnish"),
        DictationLanguage(id: "fr", name: "Français", inEnglish: "French"),
        DictationLanguage(id: "de", name: "Deutsch", inEnglish: "German"),
        DictationLanguage(id: "el", name: "Ελληνικά", inEnglish: "Greek"),
        hebrew,
        DictationLanguage(id: "hu", name: "Magyar", inEnglish: "Hungarian"),
        DictationLanguage(id: "it", name: "Italiano", inEnglish: "Italian"),
        DictationLanguage(id: "lv", name: "Latviešu", inEnglish: "Latvian"),
        DictationLanguage(id: "lt", name: "Lietuvių", inEnglish: "Lithuanian"),
        DictationLanguage(id: "mt", name: "Malti", inEnglish: "Maltese"),
        DictationLanguage(id: "pl", name: "Polski", inEnglish: "Polish"),
        DictationLanguage(id: "pt", name: "Português", inEnglish: "Portuguese"),
        DictationLanguage(id: "ro", name: "Română", inEnglish: "Romanian"),
        DictationLanguage(id: "ru", name: "Русский", inEnglish: "Russian"),
        DictationLanguage(id: "sk", name: "Slovenčina", inEnglish: "Slovak"),
        DictationLanguage(id: "sl", name: "Slovenščina", inEnglish: "Slovenian"),
        DictationLanguage(id: "es", name: "Español", inEnglish: "Spanish"),
        DictationLanguage(id: "sv", name: "Svenska", inEnglish: "Swedish"),
        DictationLanguage(id: "uk", name: "Українська", inEnglish: "Ukrainian"),
    ]

    /// English and then the others.
    public static let all: [DictationLanguage] = [english] + others

    /// The saved choice: English if nothing's saved, or a language no longer offered.
    public init(saved id: String?) {
        self = Self.all.first { $0.id == id } ?? Self.english
    }

    private init(id: String, name: String, inEnglish: String) {
        self.id = id
        self.name = name
        self.inEnglish = inEnglish
    }

    /// What a choice in Settings is called: "English (UK)" or "English (US)" for English, as the
    /// UK or US choice goes with it, and its own name for any other.
    public func title(british: Bool) -> String {
        isEnglish ? (british ? "English (UK)" : "English (US)") : name
    }

    /// Said beside a setting that only works in English, while another language is chosen.
    public static let englishOnly = "Only in English"

    /// Said beside Type as I speak while Hebrew is chosen.
    public static let notInHebrew = "Not in Hebrew, which writes once you stop"

    /// Said beside the Mac's Ignore quieter voices while Hebrew is chosen, as its model can't tell
    /// how loud each word was.
    public static let notInHebrewModel = "Not in Hebrew"

    /// Over the other languages in Settings' Language list (SPEC.md 4.14).
    public static let othersLine = "Tick each language you speak. Vesper hears which one it is"

    /// Said beside the AI tidy-up and the "no wait" fix when none of the languages ticked is one
    /// Apple's model knows.
    public static let notKnownToAI = "Apple Intelligence doesn't know these languages yet"

    /// Said beside listening for dictionary words when more than English is ticked.
    public static let englishAloneOnly = "Only with English alone"

    /// The two English choices in Settings' Language list. Every other choice is its language's code.
    public static let ukEnglish = "en-GB", usEnglish = "en-US"

    /// The choice in Settings' Language list for a language and, in English, UK or US.
    public static func choice(_ language: DictationLanguage, british: Bool) -> String {
        language.isEnglish ? (british ? ukEnglish : usEnglish) : language.id
    }

    /// What a choice in Settings' Language list chooses: the language, and for English, UK
    /// (true) or US (false). Another language leaves UK or US as it was (nil).
    public static func chosen(_ choice: String) -> (language: DictationLanguage, british: Bool?) {
        switch choice {
        case ukEnglish: (english, true)
        case usEnglish: (english, false)
        default: (DictationLanguage(saved: choice), nil)
        }
    }
}
