import FluidAudio
import Foundation
import VesperCore

/// Which speech model turns speech into text (SPEC.md 3.1).
public enum SpeechModel: String, CaseIterable, Sendable {
    /// Bark 3.0 Clean: drops "um", "er", false starts and repeated words.
    case tidy
    /// Bark 3.0: everything exactly as said.
    case exact
    /// Parakeet Ultra: fewer mistakes in FluidAudio's published tests (3.81% of words wrong
    /// against Bark Clean's 4.66%), but it keeps "um" and words said twice, so Vesper takes those
    /// out by fixed rules.
    case ultra

    var version: AsrModelVersion {
        switch self {
        case .tidy: .bark3Clean
        case .exact: .bark3
        case .ultra: .ultra
        }
    }

    /// The model used: Ultra for any language but English, whichever is chosen, as the
    /// others hear only English (SPEC.md 4.14).
    public func used(for language: DictationLanguage) -> SpeechModel { language.needsUltra ? .ultra : self }

    /// Whether Vesper takes out "um" and words said twice itself (Fillers and Repeats in VesperCore).
    public var keepsFillers: Bool { self == .ultra }

    /// The text with "um" and words said twice taken out if this model keeps them. Used once on the whole
    /// text, however it was put together (all at once, quieter voices left out, or typed as you
    /// speak), so commas and capitals around a filler are always handled the same way.
    /// Only in English (SPEC.md 4.14).
    public func withoutFillers(_ text: String, in language: DictationLanguage) -> String {
        keepsFillers ? Tidy.withoutFillers(text, in: language) : text
    }

    /// The same for the languages you speak: only the English sentences (SPEC.md 4.14).
    public func withoutFillers(_ text: String, among languages: SpokenLanguages) -> String {
        keepsFillers ? Tidy.withoutFillers(text, among: languages) : text
    }

    /// The model used for the languages you speak: Ultra for anything but English alone, as the
    /// Bark models hear only English (Hebrew alone uses its own model, not Parakeet).
    public func used(for languages: SpokenLanguages) -> SpeechModel { languages.needsUltra ? .ultra : self }

    /// Where FluidAudio publishes this model.
    var repo: Repo {
        switch self {
        case .tidy: .bark3Clean
        case .exact: .bark3
        case .ultra: .parakeetUltra
        }
    }

    /// Downloads the files that aren't here yet, into `parent` (FluidAudio's own Models folder unless
    /// told otherwise), and nothing else: unlike FluidAudio's `downloadAndLoad`, it doesn't get each
    /// part ready for the chip as it goes, which held the card at 99% for minutes, nor delete a file
    /// that won't load (SPEC.md 9.1, 21 Dec 2026). FluidAudio does start the folder afresh if a new
    /// version of it pins the model to another revision.
    public func fetch(into parent: URL? = nil) async throws {
        let parent = parent ?? AsrModels.defaultCacheDirectory(for: version).deletingLastPathComponent()
        try await ModelHub.download(repo, to: parent)
    }

    /// Takes this model off this device again, to give back the space.
    public func removeDownload() {
        try? FileManager.default.removeItem(at: AsrModels.defaultCacheDirectory(for: version))
    }

    /// FluidAudio looks for a model in a folder with its own name.
    func folder(in folder: URL) -> URL {
        folder.appending(path: AsrModels.defaultCacheDirectory(for: version).lastPathComponent, directoryHint: .isDirectory)
    }

    /// Whether `copyDownload` has put this model in `folder`.
    public func isCopied(to folder: URL) -> Bool { AsrModels.modelsExist(at: self.folder(in: folder), version: version) }

    /// Puts a copy of the downloaded model in `folder`, if it isn't there, in place of any other.
    /// It takes up no more space: both are the same file until one changes.
    public func copyDownload(to folder: URL) throws {
        guard !isCopied(to: folder) else { return }
        let files = FileManager.default
        let copy = self.folder(in: folder)
        let half = folder.appending(path: "half", directoryHint: .isDirectory)
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
        try? files.removeItem(at: half)
        try files.copyItem(at: AsrModels.defaultCacheDirectory(for: version), to: half)
        // The old one stays until the new one is all there.
        for old in try files.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) where old.lastPathComponent != "half" {
            try files.removeItem(at: old)
        }
        try files.moveItem(at: half, to: copy)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        var excluded = folder
        try? excluded.setResourceValues(values)
    }

    /// Whether this model is already on this device, so choosing it needs no download.
    public var isDownloaded: Bool {
        AsrModels.modelsExist(at: AsrModels.defaultCacheDirectory(for: version), version: version)
    }

    /// About how much there is to download, in bytes (measured 17 Dec 2026).
    public var downloadSize: Int64 {
        switch self {
        case .ultra: 632_314_500
        case .tidy: 447_420_083
        case .exact: 436_436_886
        }
    }

    /// How much of the download is on this device so far, counted from its files, or nil once
    /// it's all there. The speech library's own number counts each file from 0 to 1 in turn.
    public var downloaded: Int64? {
        isDownloaded ? nil : ModelFiles.downloaded(in: AsrModels.defaultCacheDirectory(for: version))
    }

    /// The pieces of a download that stopped, once the model is all there another way: on
    /// 17 Dec 2026 an iPhone kept 541 MB of one after the model was copied across.
    public func removeLeftovers() {
        guard isDownloaded else { return }
        for file in ModelFiles.leftovers(in: AsrModels.defaultCacheDirectory(for: version)) {
            try? FileManager.default.removeItem(at: file)
        }
    }
}
