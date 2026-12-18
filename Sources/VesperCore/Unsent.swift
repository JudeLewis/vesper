import Foundation

/// Try again on the iPhone (SPEC.md 9.1): a dictation that didn't turn into text is kept on the
/// iPhone for a day, so it can be tried again rather than said again. Each dictation is saved as
/// it starts being written and deleted once its text is out, so one left behind either failed or
/// was stopped by iOS part way (a call, or the phone short of memory).
public enum Unsent {
    /// How long one is kept.
    public static let keepFor: TimeInterval = 24 * 3600
    static let file = "unsent.wav"

    public static let title = "Your last dictation didn't come through"
    public static let line = "Vesper kept the recording. Try again, and the words are copied for you to paste."
    public static let tryAgain = "Try again"
    public static let stillNothing = "Still couldn't make that out."

    /// Whether to offer one saved at `savedAt`: within the last day, and not from the future
    /// (a clock put back).
    public static func offer(savedAt: Date?, now: Date = .now) -> Bool {
        guard let savedAt else { return false }
        return savedAt <= now.addingTimeInterval(60) && now.timeIntervalSince(savedAt) < keepFor
    }

    /// Saves the recording in `folder`, kept out of backups, in place of any one before.
    public static func save(_ samples: [Float], sampleRate: Double, in folder: URL) {
        let files = FileManager.default
        try? files.createDirectory(at: folder, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        var unbacked = folder
        try? unbacked.setResourceValues(values)
        try? KeptRecordings.wav(samples, sampleRate: Int(sampleRate)).write(to: folder.appending(path: file), options: .atomic)
    }

    /// When the one in `folder` was saved, or nil if there's none.
    public static func savedAt(in folder: URL) -> Date? {
        (try? folder.appending(path: file).resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
    }

    /// The one in `folder`, if it's still worth offering; an old one is deleted.
    public static func load(from folder: URL, now: Date = .now) -> (samples: [Float], sampleRate: Double)? {
        guard offer(savedAt: savedAt(in: folder), now: now) else {
            remove(from: folder)
            return nil
        }
        guard let data = try? Data(contentsOf: folder.appending(path: file)), let read = samples(fromWav: data) else { return nil }
        return (read.samples, Double(read.sampleRate))
    }

    public static func remove(from folder: URL) {
        try? FileManager.default.removeItem(at: folder.appending(path: file))
    }

    /// The samples in a 16-bit mono WAV file as `KeptRecordings.wav` writes it, or nil if it isn't one.
    static func samples(fromWav data: Data) -> (samples: [Float], sampleRate: Int)? {
        let bytes = [UInt8](data)
        guard bytes.count >= 44, bytes[0..<4].elementsEqual("RIFF".utf8), bytes[8..<16].elementsEqual("WAVEfmt ".utf8),
              bytes[36..<40].elementsEqual("data".utf8) else { return nil }
        func number(at index: Int, size: Int) -> Int {
            (0..<size).reduce(0) { $0 | Int(bytes[index + $1]) << (8 * $1) }
        }
        let channels = number(at: 22, size: 2), sampleRate = number(at: 24, size: 4), bits = number(at: 34, size: 2)
        guard channels == 1, bits == 16, sampleRate > 0 else { return nil }
        let count = min(number(at: 40, size: 4), bytes.count - 44) / 2
        let samples = (0..<count).map { index -> Float in
            let value = Int16(bitPattern: UInt16(bytes[44 + index * 2]) | UInt16(bytes[45 + index * 2]) << 8)
            return Float(value) / Float(Int16.max)
        }
        return (samples, sampleRate)
    }
}
