import Foundation
import Testing
@testable import VesperCore

@Suite("9.1 The Vesper app: old prepared copies")
struct PreparedCopiesTests {
    private let now = PreparedCopies.madeFor(build: "202612310923", system: "Version 27.2 (Build 24C1)", home: "/a")

    @Test func anUpdateMakesThemOld() {
        for other in [
            PreparedCopies.madeFor(build: "202612210427", system: "Version 27.2 (Build 24C1)", home: "/a"),
            PreparedCopies.madeFor(build: "202612310923", system: "Version 27.3 (Build 24D1)", home: "/a"),
            PreparedCopies.madeFor(build: "202612310923", system: "Version 27.2 (Build 24C1)", home: "/b"),
        ] {
            #expect(PreparedCopies.areOld(madeFor: other, now: now, size: 1))
        }
    }

    @Test func thoseFromBeforeVesperKeptANoteAreOld() {
        #expect(PreparedCopies.areOld(madeFor: nil, now: now, size: 1))
    }

    @Test func theSameVersionKeepsThem() {
        #expect(!PreparedCopies.areOld(madeFor: now, now: now, size: 1_200_000_000))
        #expect(!PreparedCopies.areOld(madeFor: now, now: now, size: PreparedCopies.most))
    }

    @Test func tooManyAreClearedEvenInTheSameVersion() {
        #expect(PreparedCopies.areOld(madeFor: now, now: now, size: PreparedCopies.most + 1))
    }

    @Test func clearingTakesThePreparedCopiesAndNothingElse() throws {
        let files = FileManager.default
        let caches = files.temporaryDirectory.appending(path: "prepared-\(UUID().uuidString)")
        defer { try? files.removeItem(at: caches) }
        func write(_ path: String) throws -> URL {
            let file = caches.appending(path: path)
            try files.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(repeating: 1, count: 20_000).write(to: file)
            return file
        }
        let inTheApps = try write("com.example.app/com.apple.e5rt.e5bundlecache/24C1/AB/CD.bundle/main")
        let atTheTop = try write("com.apple.e5rt.e5bundlecache/24C1/AB/CD.bundle/main")
        let other = try write("com.example.app/fsCachedData/1")

        #expect(PreparedCopies.size(in: caches) >= 40_000)
        #expect(PreparedCopies.clear(in: caches))
        #expect(PreparedCopies.size(in: caches) == 0)
        #expect(!files.fileExists(atPath: inTheApps.path))
        #expect(!files.fileExists(atPath: atTheTop.path))
        #expect(files.fileExists(atPath: other.path))
        #expect(PreparedCopies.clear(in: caches), "nothing there is fine")
    }
}
