import Foundation

/// The files the iPhone app and keyboard share, in their App Group folder.
/// The app writes status.json; the keyboard writes request.json. Each also
/// keeps a short trace of what it did, never the words.
public struct LinkStore: Sendable {
    public let folder: URL

    public init(folder: URL) {
        self.folder = folder
    }

    public func status() -> PhoneStatus? { read("status.json") }
    public func save(_ status: PhoneStatus) { write(status, to: "status.json") }

    public func request() -> KeyboardRequest? { read("request.json") }
    public func save(_ request: KeyboardRequest) { write(request, to: "request.json") }

    /// The app's choices the keyboard needs for typing (SPEC.md 9.2).
    public func keyboardSettings() -> KeyboardSettings? { read("keyboard.json") }
    public func save(_ settings: KeyboardSettings) { write(settings, to: "keyboard.json") }

    /// The tone (SPEC.md 4.7), chosen in the app or on the keyboard.
    public func tone() -> Tone { read("tone.json") ?? .polished }
    public func save(_ tone: Tone) { write(tone, to: "tone.json") }

    /// Words added to the dictionary on the keyboard (SPEC.md 4.2), until the app adds them.
    public func addedWords() -> [WordEntry] { read("added.json") ?? [] }
    public func add(_ word: WordEntry) {
        let old = addedWords()
        if !old.contains(word) { write(old + [word], to: "added.json") }
        // Taken out a moment ago, and now wanted after all.
        if removedWords().contains(word) { write(removedWords().filter { $0 != word }, to: "removed.json") }
    }
    public func takeAddedWords() -> [WordEntry] {
        defer { try? FileManager.default.removeItem(at: folder.appending(path: "added.json")) }
        return addedWords()
    }

    /// Words taken out again on the keyboard, until the app takes them out.
    public func remove(_ word: WordEntry) {
        write(addedWords().filter { $0 != word }, to: "added.json")
        write(removedWords() + [word], to: "removed.json")
    }
    private func removedWords() -> [WordEntry] { read("removed.json") ?? [] }
    public func takeRemovedWords() -> [WordEntry] {
        defer { try? FileManager.default.removeItem(at: folder.appending(path: "removed.json")) }
        return removedWords()
    }

    /// Words that someone has said no to, so they don't come up again.
    public func neverLearnt() -> [String] { read("never.json") ?? [] }
    public func neverLearn(_ word: String) { write(Array((neverLearnt().filter { $0 != word } + [word]).suffix(500)), to: "never.json") }

    /// When the keyboard last came up with Full Access, as without it it can't write this
    /// (SPEC.md 9.5).
    public func keyboardOpened() -> Date? { read("opened.json") }
    public func saveKeyboardOpened(at date: Date) { write(date, to: "opened.json") }

    /// Listening in the keyboard (SPEC.md 9.8, a test): the app's choices, the keyboard's note of
    /// what it was doing, and what it wrote, until the app puts that in Recent.
    public func earSettings() -> KeyboardEarSettings? { read("ear.json") }
    public func save(_ settings: KeyboardEarSettings) { write(settings, to: "ear.json") }
    public func earNote() -> KeyboardEarNote? { read("ear-note.json") }
    public func save(_ note: KeyboardEarNote) { write(note, to: "ear-note.json") }

    public func addWritten(_ text: String) {
        let old: [String] = read("written.json") ?? []
        write(Array((old + [text]).suffix(20)), to: "written.json")
    }

    public func takeWritten() -> [String] {
        defer { try? FileManager.default.removeItem(at: folder.appending(path: "written.json")) }
        return read("written.json") ?? []
    }

    /// Once the app has read it, the text before the cursor comes out of the shared folder
    /// (SPEC.md 4.12), unless the keyboard has already sent a newer request.
    public func forgetBefore(of id: Int) {
        guard var request = request(), request.id == id, request.before != nil else { return }
        request.before = nil
        save(request)
    }

    /// The last dictation, for the keyboard's "again" key. Written once per
    /// dictation, not with every status, since it can be long.
    public func last() -> String? { try? String(contentsOf: folder.appending(path: "last.txt"), encoding: .utf8) }
    public func lastWritten() -> Date? {
        (try? FileManager.default.attributesOfItem(atPath: folder.appending(path: "last.txt").path))?[.modificationDate] as? Date
    }
    public func saveLast(_ text: String) {
        try? text.write(to: folder.appending(path: "last.txt"), atomically: true, encoding: .utf8)
    }

    /// How much has been dictated (SPEC.md 6.4), counted by whichever of the app and keyboard heard it.
    public func stats() -> Stats { read("stats.json") ?? Stats() }
    public func count(_ said: String, seconds: Double, at now: Date) {
        let old: Stats? = read("stats.json")
        // There, but it couldn't be read: better to miss one than to start again from nothing.
        guard old != nil || !FileManager.default.fileExists(atPath: folder.appending(path: "stats.json").path) else { return }
        var stats = old ?? Stats()
        stats.add(said, seconds: seconds, at: now)
        write(stats, to: "stats.json")
    }

    /// Adds a line to trace-<who>.txt, keeping the last `Trace.limit` lines.
    public func trace(_ event: String, from who: String, at date: Date = .now) {
        let url = folder.appending(path: "trace-\(who).txt")
        let old = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        try? Trace.adding(event, at: date, to: old).write(to: url, atomically: true, encoding: .utf8)
    }

    /// The app's and the keyboard's traces, for Copy timings (SPEC.md 9.6).
    public func timings(about: String) -> String {
        Trace.timings(about: about, parts: ["app", "keyboard"].map { who in
            (who, (try? String(contentsOf: folder.appending(path: "trace-\(who).txt"), encoding: .utf8)) ?? "")
        })
    }

    private func read<T: Decodable>(_ name: String) -> T? {
        guard let data = try? Data(contentsOf: folder.appending(path: name)) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    private func write<T: Encodable>(_ value: T, to name: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        try? data.write(to: folder.appending(path: name), options: .atomic)
    }
}

/// A short diagnostic trace: one timed line per event, oldest first.
public enum Trace {
    public static let limit = 200

    public static func adding(_ event: String, at date: Date, to text: String) -> String {
        var lines = text.split(separator: "\n", omittingEmptySubsequences: true).map(String.init)
        lines.append("\(date.formatted(.iso8601.year().month().day().time(includingFractionalSeconds: true))) \(event)")
        return lines.suffix(limit).joined(separator: "\n") + "\n"
    }

    /// Each trace under its own name, after a line about the app and the phone.
    public static func timings(about: String, parts: [(name: String, text: String)]) -> String {
        ([about] + parts.map { "[\($0.name)]\n" + ($0.text.isEmpty ? "nothing yet" : $0.text.trimmingCharacters(in: .newlines)) })
            .joined(separator: "\n\n")
    }
}
