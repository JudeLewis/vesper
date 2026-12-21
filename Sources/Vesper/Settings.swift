import AppKit
import VesperCore
import VesperSpeech

/// Choices from the menu, kept between launches.
@MainActor
enum Settings {
    private static let defaults = UserDefaults.standard

    /// Saves choices whose starting value depends on whether this copy was used before, the
    /// first time the app opens with them. English (SPEC.md 4.1): a copy from before the choice
    /// existed keeps UK English, and a new one goes by the region. Ignore quieter voices
    /// (SPEC.md 4.10): a copy from before 30 Nov 2026 keeps it on, and a new one starts off.
    /// "Used before" is worked out once, before either is saved.
    static func settleFirstLaunch() {
        guard let id = Bundle.main.bundleIdentifier else { return }
        let usedBefore = defaults.persistentDomain(forName: id)?.isEmpty == false
        if defaults.object(forKey: "british") == nil {
            defaults.set(English.startingChoice(region: Locale.current.region?.identifier, usedBefore: usedBefore), forKey: "british")
        }
        if defaults.object(forKey: "ignoreQuieterVoices") == nil {
            defaults.set(QuietVoices.startsOn(usedBefore: usedBefore), forKey: "ignoreQuieterVoices")
        }
    }

    static func registerDefaults() {
        defaults.register(defaults: [
            "model": SpeechModel.ultra.rawValue,
            // UK or US English (SPEC.md 4.1): from the Mac's region until chosen.
            "british": English.britishByDefault(region: Locale.current.region?.identifier),
            "sounds": true,
            "holdToTalk": true,
            "duckMusic": true,
            "commandMode": true,
            "fixCorrections": true,
            "spokenEdits": true,
            // AI tidy-up needs the whole dictation, so Type as I speak starts off (SPEC.md 4.11).
            "aiTidy": true,
            "typeAsISpeak": false,
            "layOutEmails": true,
            "ignoreQuieterVoices": false,
            "whisperMode": false,
            "keepRecordings": false,
            "listensForWords": true,
        ])
    }

    /// The speech model used: the one chosen, or Ultra in any language but English (SPEC.md 4.14).
    /// Setting it saves the choice, which comes back with English.
    static var model: SpeechModel {
        get { chosenModel.used(for: languages) }
        set { defaults.set(newValue.rawValue, forKey: "model") }
    }

    static var chosenModel: SpeechModel { SpeechModel(rawValue: defaults.string(forKey: "model") ?? "") ?? .ultra }

    /// The languages you speak (SPEC.md 4.14): English alone unless others are ticked, saved by
    /// their codes ("en,fr"). A copy from before 21 Dec 2026 starts with the one language it had
    /// chosen. The test modes take --language and codes (--language en,fr,he) to try some
    /// without changing the menu.
    static var languages: SpokenLanguages {
        get {
            if let index = CommandLine.arguments.firstIndex(of: "--language"), index + 1 < CommandLine.arguments.count {
                return SpokenLanguages(saved: CommandLine.arguments[index + 1])
            }
            if let saved = defaults.string(forKey: "languages") { return SpokenLanguages(saved: saved) }
            return SpokenLanguages([DictationLanguage(saved: defaults.string(forKey: "language"))])
        }
        set { defaults.set(newValue.saved, forKey: "languages") }
    }

    /// The language most of the last dictation was in, for one too short to tell (SPEC.md 4.14).
    static var lastLanguage: DictationLanguage? {
        get { defaults.string(forKey: "lastLanguage").flatMap(DictationLanguage.init(code:)) }
        set { defaults.set(newValue?.id, forKey: "lastLanguage") }
    }

    /// UK English when true, US English when false (SPEC.md 4.1). The test modes take
    /// --us or --uk to try the other without changing the menu.
    static var british: Bool {
        get {
            if CommandLine.arguments.contains("--us") { return false }
            if CommandLine.arguments.contains("--uk") { return true }
            return defaults.bool(forKey: "british")
        }
        set { defaults.set(newValue, forKey: "british") }
    }

    static var sounds: Bool {
        get { defaults.bool(forKey: "sounds") }
        set { defaults.set(newValue, forKey: "sounds") }
    }

    /// macOS's Accessibility question has been shown once, so the set-up window opens
    /// System Settings instead (SPEC.md 7.2): macOS doesn't ask twice.
    static var askedForAccessibility: Bool {
        get { defaults.bool(forKey: "askedForAccessibility") }
        set { defaults.set(newValue, forKey: "askedForAccessibility") }
    }

    static var holdToTalk: Bool {
        get { defaults.bool(forKey: "holdToTalk") }
        set { defaults.set(newValue, forKey: "holdToTalk") }
    }

    static var commandMode: Bool {
        get { defaults.bool(forKey: "commandMode") }
        set { defaults.set(newValue, forKey: "commandMode") }
    }

    /// Fix "no wait, I mean" with the on-device AI (SPEC.md 4.8).
    static var fixCorrections: Bool {
        get { defaults.bool(forKey: "fixCorrections") }
        set { defaults.set(newValue, forKey: "fixCorrections") }
    }

    /// "Delete all that, let's start again" in a dictation: Vesper asks, then does it (SPEC.md 4.13).
    static var spokenEdits: Bool {
        get { defaults.bool(forKey: "spokenEdits") }
        set { defaults.set(newValue, forKey: "spokenEdits") }
    }

    /// AI tidy-up and Type as I speak, which can't both be on (WritingMode).
    private static var writingMode: WritingMode {
        get { WritingMode(aiTidy: defaults.bool(forKey: "aiTidy"), typeAsISpeak: defaults.bool(forKey: "typeAsISpeak")) }
        set {
            defaults.set(newValue.aiTidy, forKey: "aiTidy")
            defaults.set(newValue.typeAsISpeak, forKey: "typeAsISpeak")
        }
    }

    /// Type the words while you talk, not all at the end (SPEC.md 2.9).
    static var typeAsISpeak: Bool {
        get { writingMode.typeAsISpeak }
        set { writingMode.setTypeAsISpeak(newValue) }
    }

    /// Punctuation, capitals and small slips fixed by Apple Intelligence (SPEC.md 4.11).
    static var aiTidy: Bool {
        get { writingMode.aiTidy }
        set { writingMode.setAITidy(newValue) }
    }

    /// Greeting and sign-off on their own lines in emails (SPEC.md 4.9).
    static var layOutEmails: Bool {
        get { defaults.bool(forKey: "layOutEmails") }
        set { defaults.set(newValue, forKey: "layOutEmails") }
    }

    /// Leave out sentences much quieter than your own voice (SPEC.md 4.10).
    static var ignoreQuieterVoices: Bool {
        get { defaults.bool(forKey: "ignoreQuieterVoices") }
        set { defaults.set(newValue, forKey: "ignoreQuieterVoices") }
    }

    /// The word list's words listened for by their sound (SPEC.md 4.2).
    static var listensForWords: Bool {
        get { defaults.bool(forKey: "listensForWords") }
        set { defaults.set(newValue, forKey: "listensForWords") }
    }

    /// Words learnt from corrections and then taken out again (SPEC.md 4.2): not learnt twice.
    static var neverLearnt: [String] {
        get { defaults.stringArray(forKey: "neverLearnt") ?? [] }
        set { defaults.set(newValue, forKey: "neverLearnt") }
    }

    /// Keep the last 20 recordings for 7 days, for testing (SPEC.md 3.5).
    static var keepRecordings: Bool {
        get { defaults.bool(forKey: "keepRecordings") }
        set { defaults.set(newValue, forKey: "keepRecordings") }
    }

    static var recordingsFolder: URL { folder.appending(path: "Recordings") }

    /// ~/Library/Application Support/Vesper/Models: the Hebrew model (SPEC.md 4.14). Parakeet's
    /// models stay in FluidAudio's own folder.
    static var modelsFolder: URL { folder.appending(path: "Models") }

    /// Whisper mode (SPEC.md 3.4): Automatic, Always or Off. Until 14 Dec 2026 it was a switch
    /// ("whisperMode"); on carries over as Always.
    static var whisper: WhisperMode {
        get { WhisperMode.saved(defaults.string(forKey: "whisper"), oldSwitch: defaults.bool(forKey: "whisperMode")) }
        set { defaults.set(newValue.rawValue, forKey: "whisper") }
    }

    /// The chosen microphone's id; nil for Automatic (SPEC.md 3.3).
    static var microphoneUID: String? {
        get { defaults.string(forKey: "microphoneUID") }
        set { defaults.set(newValue, forKey: "microphoneUID") }
    }

    static var duckMusic: Bool {
        get { defaults.bool(forKey: "duckMusic") }
        set { defaults.set(newValue, forKey: "duckMusic") }
    }

    /// Set while the volume is turned down, so a quit or crash mid-dictation
    /// can be put right on the next launch: [original, lowered, device].
    static var duckedVolume: [Double]? {
        get { defaults.array(forKey: "duckedVolume") as? [Double] }
        set { defaults.set(newValue, forKey: "duckedVolume") }
    }

    /// The tone for each app, by bundle id (SPEC.md 4.7). Messages and WhatsApp start relaxed.
    static var appStyles: AppStyles {
        get {
            AppStyles(saved: defaults.dictionary(forKey: "appStyles") as? [String: String],
                      casualApps: defaults.stringArray(forKey: "casualApps"))
        }
        set { defaults.set(newValue.saved, forKey: "appStyles") }
    }

    /// Set once, so the first launch can turn on Open at Login without overriding a later "off".
    static var setUpLoginItem: Bool {
        get { defaults.bool(forKey: "setUpLoginItem") }
        set { defaults.set(newValue, forKey: "setUpLoginItem") }
    }

    /// Set once Open at Login has been signed up again under the name Vesper.
    static var loginItemRenamed: Bool {
        get { defaults.bool(forKey: "loginItemRenamed") }
        set { defaults.set(newValue, forKey: "loginItemRenamed") }
    }

    static var recent: RecentList {
        get { RecentList(items: defaults.stringArray(forKey: "recent") ?? []) }
        set { defaults.set(newValue.items, forKey: "recent") }
    }

    /// How much has been dictated (SPEC.md 6.4), or nil if what's saved can't be read.
    static var stats: Stats? {
        guard let saved = defaults.data(forKey: "stats") else { return Stats() }
        return try? JSONDecoder().decode(Stats.self, from: saved)
    }

    /// Better to miss one than to start again from nothing.
    static func count(_ said: String, seconds: Double) {
        guard var stats else { return }
        stats.add(said, seconds: seconds, at: .now)
        defaults.set(try? JSONEncoder().encode(stats), forKey: "stats")
    }

    /// ~/Library/Application Support/Vesper. Vesper was called Murmur until 30 Nov 2026: the
    /// old folder (word list, snippets' file, recordings) moves across the first time. If it
    /// can't be moved, the old folder is used, so the word list is never lost.
    static var folder: URL {
        let files = FileManager.default
        let url = URL.applicationSupportDirectory.appending(path: "Vesper", directoryHint: .isDirectory)
        let old = URL.applicationSupportDirectory.appending(path: "Murmur", directoryHint: .isDirectory)
        if !files.fileExists(atPath: url.path), files.fileExists(atPath: old.path) {
            guard (try? files.moveItem(at: old, to: url)) != nil else { return old }
        }
        try? files.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    /// The word list file, made from the template the first time it is needed.
    static var wordListURL: URL {
        let url = folder.appending(path: "words.txt")
        if !FileManager.default.fileExists(atPath: url.path) {
            try? WordList.template.write(to: url, atomically: true, encoding: .utf8)
        }
        return url
    }

    /// Read fresh for every dictation, so edits work straight away.
    static func words() -> [WordEntry] {
        WordList.parse((try? String(contentsOf: wordListURL, encoding: .utf8)) ?? "")
    }

    static func saveWords(_ entries: [WordEntry]) {
        try? WordList.text(for: entries).write(to: wordListURL, atomically: true, encoding: .utf8)
    }

    /// ~/Library/Application Support/Vesper/snippets.json
    static var snippets: [Snippet] {
        get { Snippets.decode(try? Data(contentsOf: folder.appending(path: "snippets.json"))) }
        set { try? Snippets.encode(newValue).write(to: folder.appending(path: "snippets.json"), options: .atomic) }
    }
}
