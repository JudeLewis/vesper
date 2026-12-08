import Foundation
import Testing
@testable import VesperCore

@Suite("9.8 Listening in the keyboard")
struct KeyboardEarTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func theKeyboardsOwnListeningShowsFirst() {
        #expect(KeyboardEar.state(app: .needsApp, ear: .listening) == .listening)
        #expect(KeyboardEar.state(app: .ready(preparing: 0), ear: .writing) == .writing(preparing: nil))
        #expect(KeyboardEar.state(app: .needsFullAccess, ear: .ready) == .needsFullAccess)
    }

    @Test func readyMeansNoNeedForTheApp() {
        #expect(KeyboardEar.state(app: .needsApp, ear: .ready) == .ready(preparing: nil))
        #expect(KeyboardEar.takesTap(app: .needsApp, ear: .ready))
    }

    @Test func otherwiseTheMicWorksAsUsual() {
        for ear in [KeyboardEar.Phase.off, .gettingReady] {
            #expect(KeyboardEar.state(app: .needsApp, ear: ear) == .needsApp)
            #expect(!KeyboardEar.takesTap(app: .needsApp, ear: ear))
        }
        // The app has the microphone already.
        #expect(!KeyboardEar.takesTap(app: .ready(preparing: nil), ear: .ready))
        #expect(KeyboardEar.state(app: .listening, ear: .ready) == .listening)
    }

    @Test func aTapWhileListeningFinishes() {
        #expect(KeyboardEar.takesTap(app: .needsApp, ear: .listening))
        #expect(!KeyboardEar.takesTap(app: .needsApp, ear: .writing))
    }

    @Test func closedMidwayTwiceItLeavesLongerBetweenTries() {
        var note = KeyboardEarNote(build: "1")
        for _ in 1...2 {
            #expect(!note.isOff(at: now))
            note.started()
            note.opened(build: "1", at: now)
        }
        #expect(note.isOff(at: now))
        #expect(note.isOff(at: now + 59 * 60))
        let later = now + 61 * 60
        #expect(!note.isOff(at: later))
        note.started()
        note.opened(build: "1", at: later)
        #expect(note.isOff(at: later + 3 * 3600))
        #expect(!note.isOff(at: later + 5 * 3600))
        for _ in 1...20 {
            note.started()
            note.opened(build: "1", at: later)
        }
        #expect(!note.isOff(at: later + 25 * 3600), "a day at most")
        note.opened(build: "2", at: later)
        #expect(!note.isOff(at: later), "and a new build starts afresh")
    }

    @Test func aNoteFromBeforeStillReads() throws {
        let old = Data(#"{"build": "1", "busy": false, "closedMidway": 2}"#.utf8)
        #expect(try !JSONDecoder().decode(KeyboardEarNote.self, from: old).isOff(at: now))
    }

    @Test func notWithoutEnoughMemory() {
        #expect(KeyboardEar.hasRoom(50 * 1_048_576, modelLoaded: false))
        #expect(!KeyboardEar.hasRoom(15 * 1_048_576, modelLoaded: false))
        #expect(KeyboardEar.hasRoom(15 * 1_048_576, modelLoaded: true))
        #expect(!KeyboardEar.hasRoom(5 * 1_048_576, modelLoaded: true))
        #expect(KeyboardEar.hasRoom(0, modelLoaded: false), "it won't say")
    }

    @Test func puttingTheKeyboardAwayIsNotACrash() {
        var note = KeyboardEarNote(build: "1")
        for _ in 1...5 {
            note.started()
            note.stopped()
            note.opened(build: "1", at: now)
        }
        #expect(!note.isOff(at: now))
    }

    @Test func aDictationThatWorksForgivesAnEarlierCrash() {
        var note = KeyboardEarNote(build: "1")
        note.started()
        note.opened(build: "1", at: now)
        note.started()
        note.loaded("ultra")
        note.worked()
        note.started()
        note.opened(build: "1", at: now)
        #expect(!note.isOff(at: now))
        #expect(note.prepared == "ultra")
    }

    @Test func whatTheKeyboardWroteWaitsForTheApp() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "vesper-ear-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = LinkStore(folder: folder)
        #expect(store.takeWritten().isEmpty)
        for number in 1...25 { store.addWritten("\(number)") }
        #expect(store.takeWritten() == (6...25).map(String.init))
        #expect(store.takeWritten().isEmpty)
    }

    @Test func soundComesThroughAsText() {
        var data = Data()
        for value in [Int16(0), 16_384, -32_768] { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
        #expect(KeyboardEarSound.samples(data.base64EncodedString()) == [0, 0.5, -1])
        #expect(KeyboardEarSound.samples("not sound") == nil)
    }
}
