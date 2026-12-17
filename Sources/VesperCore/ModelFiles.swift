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
