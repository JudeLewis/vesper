import Foundation

/// A speech model's folder while it downloads (SPEC.md 9.1): how much is there, and the pieces a
/// download that stopped leaves behind. FluidAudio writes each file to "name.partial" (with
/// "name.partial.etag" beside it) and renames it once it's all in.
public enum ModelFiles {
    /// The bytes downloaded so far, partial files included. Etag files are only notes.
    public static func downloaded(in folder: URL) -> Int64 {
        let keys: [URLResourceKey] = [.fileSizeKey, .isRegularFileKey]
        guard let files = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: keys) else { return 0 }
        var total: Int64 = 0
        for case let file as URL in files where file.pathExtension != "etag" {
            guard let values = try? file.resourceValues(forKeys: Set(keys)), values.isRegularFile == true else { continue }
            total += Int64(values.fileSize ?? 0)
        }
        return total
    }

    /// The partial files and their notes, to delete once the model is all there another way.
    public static func leftovers(in folder: URL) -> [URL] {
        guard let files = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil) else { return [] }
        return files.compactMap { $0 as? URL }.filter {
            $0.lastPathComponent.hasSuffix(".partial") || $0.lastPathComponent.hasSuffix(".partial.etag")
        }
    }
}

/// How a speech model is loaded (SPEC.md 3.2 and 9.1).
public enum ModelLoad: Equatable, Sendable {
    /// From the files already on this device. A load that fails leaves them as they are.
    case fromFiles
    /// The files that aren't here yet are downloaded, and nothing else, then it's loaded from them.
    case fetch
    /// FluidAudio's `downloadAndLoad`, which deletes any file that fails to load and fetches it again.
    case repair

    /// From the files once they're all there, except on the last try. A load that failed once on
    /// a busy iPhone made FluidAudio delete good files and download 600 MB again, so the card said
    /// "Downloading the voice model" every so often (19 Dec 2026). Only if every try fails may the
    /// files be damaged, so only then are they checked and fetched again. A model not all there is
    /// fetched: FluidAudio's own download got each part ready for the chip as it went, which held
    /// the card at 99% for minutes, and deleted any part that failed (21 Dec 2026).
    public static func way(downloaded: Bool, lastTry: Bool) -> ModelLoad {
        downloaded ? (lastTry ? .repair : .fromFiles) : .fetch
    }

    /// The Mac's tries before it says loading failed: the second checks the files (`way`).
    public static let macTries = 2
    /// How long the Mac waits before trying again.
    public static let macRetryWait: Duration = .seconds(5)

    /// Whether the Mac's try `attempt` (from 0) is the last, the one that checks the files.
    public static func isLastMacTry(_ attempt: Int) -> Bool { attempt + 1 >= macTries }

    /// Whether the Mac tries again after try `attempt` failed: not after the last, nor after a load
    /// let go of on purpose (another language chosen).
    public static func macTriesAgain(after attempt: Int, cancelled: Bool) -> Bool {
        !cancelled && !isLastMacTry(attempt)
    }
}
