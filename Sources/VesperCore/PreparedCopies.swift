import Foundation

/// iPhone: the copies of the speech model that Core ML prepares and keeps in the app's own caches
/// folder (SPEC.md 9.1). The main processor's is 1.1 GB. A new version of Vesper, or of iOS, makes
/// its own and leaves the old ones behind: an iPhone had 12.58 GB of data after a run of updates
/// (31 Dec 2026, docs/architecture.md).
public enum PreparedCopies {
    /// The folder Core ML keeps them in, somewhere inside Library/Caches.
    static let folderName = "com.apple.e5rt.e5bundlecache"
    /// More than every model Vesper has would need. Over this, old copies are piling up some other way.
    public static let most: Int64 = 5_000_000_000

    /// What the copies were made for: they're only any use to the same version of Vesper, in the
    /// same place, on the same version of iOS.
    public static func madeFor(build: String, system: String, home: String) -> String {
        [build, system, home].joined(separator: "|")
    }

    /// Whether to clear them before a model loads. With no note of what they were made for, they're
    /// from before Vesper cleared any.
    public static func areOld(madeFor: String?, now: String, size: Int64) -> Bool {
        madeFor != now || size > most
    }

    /// Core ML's folders in the caches folder: at the top, or in the app's own folder there.
    public static func folders(in caches: URL) -> [URL] {
        let files = FileManager.default
        let own = (try? files.contentsOfDirectory(at: caches, includingPropertiesForKeys: nil)) ?? []
        return ([caches] + own).map { $0.appending(path: folderName, directoryHint: .isDirectory) }
            .filter { files.fileExists(atPath: $0.path) }
    }

    public static func size(in caches: URL) -> Int64 {
        folders(in: caches).reduce(0) { $0 + spaceUsed(by: $1) }
    }

    /// Deletes every prepared copy, and nothing else. False if any wouldn't go.
    public static func clear(in caches: URL) -> Bool {
        folders(in: caches).reduce(true) { worked, folder in
            (try? FileManager.default.removeItem(at: folder)) != nil && worked
        }
    }

    /// The space a folder takes on the device.
    public static func spaceUsed(by folder: URL) -> Int64 {
        let keys: Set<URLResourceKey> = [.totalFileAllocatedSizeKey, .isRegularFileKey]
        guard let files = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: Array(keys)) else { return 0 }
        var total: Int64 = 0
        for case let file as URL in files {
            guard let values = try? file.resourceValues(forKeys: keys), values.isRegularFile == true else { continue }
            total += Int64(values.totalFileAllocatedSize ?? 0)
        }
        return total
    }
}
