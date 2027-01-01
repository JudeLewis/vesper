import FluidAudio
import Foundation
import VesperCore
import WhisperKit

/// Hebrew speech to text (SPEC.md 4.14), as Parakeet has no Hebrew: ivrit.ai's Hebrew Whisper
/// through WhisperKit, on this device. The model (about 900 MB, `HebrewModel`) downloads once
/// Hebrew is chosen, in pieces that carry on from where a stopped download left off, and each file
/// is put in place only once its fingerprint matches the version that was tested.
public actor HebrewTranscriber {
    /// The model's own folder.
    public nonisolated let folder: URL
    private var loaded: Task<Loaded, Error>?
    /// The model once it has loaded: set when `loaded` finishes, gone when it's let go of.
    private var ready: Loaded?
    /// One let go of, left to wind down before the next starts, so two never write the same file.
    private var stopping: Task<Loaded, Error>?

    /// `models`: the folder for models (Application Support on the Mac, the app's own on the iPhone).
    public init(models: URL) {
        folder = models.appending(path: HebrewModel.folderName, directoryHint: .isDirectory)
    }

    public nonisolated var isDownloaded: Bool { HebrewModel.missing(in: folder).isEmpty }

    /// How much has downloaded, for "43%" while it does.
    public nonisolated var downloaded: Int64 { HebrewModel.downloaded(in: folder) }

    /// Downloads the model if it isn't here, then loads it. Safe to call again; a failed
    /// load is forgotten, so the next call tries afresh and the download carries on.
    public func prepare() async throws {
        _ = try await model()
    }

    /// Whether it has loaded. Never waits for a download or a load under way.
    public func isReady() -> Bool { ready != nil }

    /// Lets go of the loaded model (about 1 GB), as when another language is chosen.
    public func unload() {
        guard let loaded else { return }
        loaded.cancel()
        stopping = loaded
        self.loaded = nil
        ready = nil
    }

    /// After an iPhone memory warning: lets go of it, loaded or loading. True if it did. A download is
    /// left to finish, as it holds no more than one 16 MB piece.
    public func letGoIfLoaded() -> Bool {
        guard loaded != nil, isDownloaded else { return false }
        unload()
        return true
    }

    /// Takes the model off this device, to give back the space.
    public func removeDownload() {
        unload()
        try? FileManager.default.removeItem(at: folder)
    }

    /// Samples are mono at `sampleRate`; they are resampled to the 16 kHz the model needs.
    public func transcribe(_ samples: [Float], sampleRate: Double) async throws -> String {
        let model = try await model()
        let audio = sampleRate == 16_000 ? samples : try AudioConverter().resample(samples, from: sampleRate)
        return try await model.transcribe(audio)
    }

    /// The same, but only with the model already loaded: nil, never a download or a load, if it isn't
    /// (or was let go of meanwhile, as after an iPhone memory warning).
    public func transcribeIfReady(_ samples: [Float], sampleRate: Double) async throws -> String? {
        guard let ready else { return nil }
        let audio = sampleRate == 16_000 ? samples : try AudioConverter().resample(samples, from: sampleRate)
        return try await ready.transcribe(audio)
    }

    private func model() async throws -> Loaded {
        let task: Task<Loaded, Error>
        if let loaded {
            task = loaded
        } else {
            let (folder, before) = (folder, stopping)
            task = Task.detached {
                // One let go of may still be writing or checking a file.
                _ = await before?.result
                try await Self.download(to: folder)
                try Task.checkCancellation()
                let model = try await Loaded(folder: folder)
                // Let go of while loading: not to be used, or held as well as a newer one.
                try Task.checkCancellation()
                return model
            }
            loaded = task
        }
        do {
            let model = try await task.value
            // Only if it's still this one: it may have been let go of meanwhile.
            if loaded == task { ready = model }
            return model
        } catch {
            // Only if it's still this one: a newer one may have started meanwhile.
            if loaded == task { loaded = nil }
            throw error
        }
    }

    // MARK: Downloading

    public enum Problem: Error, Equatable {
        /// The server said no, or sent something else.
        case download(status: Int)
        /// A file arrived whole but wasn't the one tested: it's thrown away.
        case fingerprint(String)
    }

    /// Each file that isn't here yet, in pieces of up to 16 MB: so the percentage moves, and a
    /// download that stops carries on from the last piece.
    static func download(to folder: URL) async throws {
        let missing = HebrewModel.missing(in: folder)
        guard !missing.isEmpty else { return }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        // Downloaded again if needed, so kept out of backups.
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        var excluded = folder
        try? excluded.setResourceValues(values)
        for file in missing {
            try await fetch(file, to: folder)
        }
    }

    private static func fetch(_ file: HebrewModel.File, to folder: URL) async throws {
        let files = FileManager.default
        let target = folder.appending(path: file.path)
        let partial = HebrewModel.partial(file, in: folder)
        try files.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
        if !files.fileExists(atPath: partial.path) { files.createFile(atPath: partial.path, contents: nil) }
        let handle = try FileHandle(forWritingTo: partial)
        defer { try? handle.close() }
        var have = HebrewModel.carryOn(from: Int64(try handle.seekToEnd()), of: file)
        if have == 0 { try handle.truncate(atOffset: 0) }
        while have < file.size {
            try Task.checkCancellation()
            var request = URLRequest(url: HebrewModel.address(of: file), timeoutInterval: 60)
            request.setValue(HebrewModel.range(from: have, of: file), forHTTPHeaderField: "Range")
            let (data, response) = try await URLSession.shared.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard HebrewModel.accepts(status: status, bytes: data.count, from: have, of: file) else {
                throw Problem.download(status: status)
            }
            try handle.write(contentsOf: data)
            have += Int64(data.count)
        }
        try handle.close()
        guard try HebrewModel.fingerprint(of: partial) == file.fingerprint else {
            try? files.removeItem(at: partial)
            throw Problem.fingerprint(file.path)
        }
        try? files.removeItem(at: target)
        try files.moveItem(at: partial, to: target)
    }
}

/// WhisperKit with the Hebrew model loaded. WhisperKit isn't marked as safe to share, so it's only
/// used through `HebrewTranscriber`, one dictation at a time.
private final class Loaded: @unchecked Sendable {
    private let pipe: WhisperKit

    init(folder: URL) async throws {
        pipe = try await WhisperKit(WhisperKitConfig(
            modelFolder: folder.path, verbose: false, logLevel: .error, prewarm: false, load: true, download: false))
    }

    /// Hebrew, as said: no translation, the steadiest choice of words, no timings, and long recordings
    /// in pieces split at pauses. English said to it still comes out in English (the same whether
    /// it's told Hebrew, English or to choose, tried 18 Dec 2026), so Command Mode works too.
    func transcribe(_ audio: [Float]) async throws -> String {
        let options = DecodingOptions(
            task: .transcribe, language: "he", temperature: 0, usePrefillPrompt: true, detectLanguage: false,
            skipSpecialTokens: true, withoutTimestamps: true, chunkingStrategy: .vad)
        return try await pipe.transcribe(audioArray: audio, decodeOptions: options)
            .map { $0.text.trimmingCharacters(in: .whitespaces) }
            .joined(separator: " ")
    }
}

extension HebrewTranscriber {
    /// Hebrew among other languages (SPEC.md 4.14): the text of Ultra's `words`, with each run of
    /// sentences it wasn't sure of (`LanguageMix.unsure`), and each stretch of speech it wrote nothing
    /// for (`LanguageMix.withUnheard`), heard again by this model from that part of the recording.
    /// A part it can't hear keeps Ultra's words. `count` is how many were heard again; `missed` if there
    /// were some but the model wasn't ready.
    /// Unless `loading`, only once the model is ready: a dictation never waits for it to download or load.
    public func rewrite(_ words: [HeardWord], in samples: [Float], sampleRate: Double, loading: Bool = false) async -> (text: String, count: Int, missed: Bool) {
        let words = LanguageMix.withUnheard(words, in: samples, sampleRate: sampleRate)
        let runs = LanguageMix.unsure(words)
        let asHeard = words.filter { !$0.text.isEmpty }.map(\.text).joined(separator: " ")
        guard !runs.isEmpty else { return (asHeard, 0, false) }
        if loading { try? await prepare() }
        guard isReady() else { return (asHeard, 0, true) }
        let length = Double(samples.count) / sampleRate
        var heard: [String] = []
        for run in runs {
            let span = LanguageMix.span(of: run, in: words, length: length)
            let from = min(samples.count, Int(span.lowerBound * sampleRate)), to = min(samples.count, Int(span.upperBound * sampleRate))
            // Let go of part way: the rest keep Ultra's words.
            heard.append(((try? await transcribeIfReady(Array(samples[from..<max(from, to)]), sampleRate: sampleRate)) ?? nil) ?? "")
        }
        return (LanguageMix.text(of: words, replacing: runs, with: heard), runs.count, false)
    }
}
