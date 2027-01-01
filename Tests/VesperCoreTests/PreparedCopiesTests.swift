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

    @Test func leavingOutTheQuickCopyClearsWhatItLeftOnce() {
        let without = PreparedCopies.madeFor(build: "202612310923", system: "Version 27.2 (Build 24C1)", home: "/a", quickCopy: false)
        #expect(PreparedCopies.areOld(madeFor: now, now: without, size: 1))
        #expect(!PreparedCopies.areOld(madeFor: without, now: without, size: 1))
    }

    @Test func theOnesMadeJustNowAreCountedApart() throws {
        let files = FileManager.default
        let caches = files.temporaryDirectory.appending(path: "prepared-\(UUID().uuidString)")
        defer { try? files.removeItem(at: caches) }
        let folder = caches.appending(path: "com.apple.e5rt.e5bundlecache")
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
        let old = folder.appending(path: "old"), new = folder.appending(path: "new")
        try Data(repeating: 1, count: 20_000).write(to: old)
        try files.setAttributes([.creationDate: Date(timeIntervalSinceNow: -3600)], ofItemAtPath: old.path)
        try Data(repeating: 1, count: 50_000).write(to: new)
        let made = PreparedCopies.made(since: Date(timeIntervalSinceNow: -60), in: caches)
        #expect(made >= 50_000 && made < PreparedCopies.size(in: caches))
    }

    @Test func whatTakesTheSpaceBiggestFirst() throws {
        let files = FileManager.default
        let home = files.temporaryDirectory.appending(path: "home-\(UUID().uuidString)")
        defer { try? files.removeItem(at: home) }
        func write(_ path: String, megabytes: Int) throws {
            let file = home.appending(path: path)
            try files.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(repeating: 1, count: megabytes * 1_000_000).write(to: file)
        }
        try write("Library/Application Support/FluidAudio/Models/ultra/encoder/weights", megabytes: 30)
        try write("Library/Application Support/hebrew/weights.part", megabytes: 20)
        try write("Library/Caches/com.example.app/made", megabytes: 12)
        try write("tmp/piece", megabytes: 15)
        try write("Documents/small", megabytes: 1)
        #expect(PreparedCopies.biggest(in: home).map(\.name) == [
            "Library/Application Support/FluidAudio/Models/ultra", "Library/Application Support/hebrew", "tmp", "Library/Caches/com.example.app",
        ])
    }
}

@Suite("9.1 The Vesper app: the quick copy of the voice model")
struct QuickCopyTests {
    private func opened(_ data: Data?, version: String = "1") -> QuickCopy.Note { .read(data, version: version) }

    @Test func leftOutAfterTwoFailuresInARow() {
        var note = opened(nil)
        for _ in 0..<2 {
            #expect(note.isWorthTrying)
            note.started()
            note.ended(.failed("loading"))
            note = opened(note.saved)
        }
        #expect(!note.isWorthTrying)
        #expect(opened(note.saved, version: "2").isWorthTrying, "a new version tries again")
    }

    @Test func oneThatWorksForgetsTheFailures() {
        var note = QuickCopy.Note(version: "1", failures: 1)
        note.started()
        note.ended(.ready)
        #expect(note.failures == 0)
    }

    @Test func oneNotNeededDoesntCount() {
        var note = QuickCopy.Note(version: "1", failures: 1)
        note.started()
        note.ended(.notNeeded)
        #expect(note.failures == 1)
    }

    @Test func oneThatIOSClosedVesperInTheMiddleOfCounts() {
        var note = opened(nil)
        note.started()
        note = opened(note.saved)
        note.started()
        #expect(!opened(note.saved).isWorthTrying)
    }

    @Test func whyIsOneLineWithTheErrorUnderIt() {
        let under = NSError(domain: "com.apple.CoreML", code: 1, userInfo: [NSLocalizedDescriptionKey: "No\nmemory"])
        let error = NSError(domain: "Vesper", code: 7, userInfo: [NSLocalizedDescriptionKey: "Couldn't load", NSUnderlyingErrorKey: under])
        #expect(QuickCopy.why("loading", error) == "loading: Vesper 7: Couldn't load (com.apple.CoreML 1: No memory)")
        let long = NSError(domain: "Vesper", code: 7, userInfo: [NSLocalizedDescriptionKey: String(repeating: "a", count: 2_000)])
        #expect(QuickCopy.why("loading", long).count == 400)
    }
}
