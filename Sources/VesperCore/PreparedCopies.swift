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
    /// same place, on the same version of iOS. Without the quick copy (`QuickCopy`), what's left of it
    /// is no use either.
    public static func madeFor(build: String, system: String, home: String, quickCopy: Bool = true) -> String {
        ([build, system, home] + (quickCopy ? [] : ["no quick copy"])).joined(separator: "|")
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

    /// The space taken by the copies made since `date`: whether the model had to be prepared again.
    public static func made(since date: Date, in caches: URL) -> Int64 {
        folders(in: caches).reduce(0) { $0 + spaceUsed(by: $1, since: date) }
    }

    /// What in the app's own folder takes the space, biggest first, for Copy timings (SPEC.md 9.6):
    /// each speech model and each cache by itself, leaving out anything under 10 MB.
    public static func biggest(in home: URL) -> [(name: String, size: Int64)] {
        let support = "Library/Application Support"
        // Looked inside; anything else counts as one.
        let opened = ["", "Library", support, support + "/FluidAudio", support + "/FluidAudio/Models", "Library/Caches"]
        func parts(_ path: String) -> [(name: String, size: Int64)] {
            let folder = path.isEmpty ? home : home.appending(path: path)
            let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
            return names.flatMap { name -> [(name: String, size: Int64)] in
                let child = path.isEmpty ? name : path + "/" + name
                return opened.contains(child) ? parts(child) : [(child, spaceUsed(by: home.appending(path: child)))]
            }
        }
        return parts("").filter { $0.size >= 10_000_000 }.sorted { $0.size > $1.size }
    }

    /// The space a folder takes on the device, or only its files made since a date.
    public static func spaceUsed(by folder: URL, since date: Date? = nil) -> Int64 {
        let keys: Set<URLResourceKey> = [.totalFileAllocatedSizeKey, .isRegularFileKey, .creationDateKey]
        guard let files = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: Array(keys)) else { return 0 }
        var total: Int64 = 0
        for case let file as URL in files {
            guard let values = try? file.resourceValues(forKeys: keys), values.isRegularFile == true else { continue }
            if let date, (values.creationDate ?? .distantPast) < date { continue }
            total += Int64(values.totalFileAllocatedSize ?? 0)
        }
        return total
    }
}
