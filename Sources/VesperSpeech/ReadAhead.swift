import Foundation
import VesperCore

/// A faster finish (SPEC.md 4.11): reads a recording while it's still being made and has the AI
/// tidy its finished sentences, so only the last is left to do when it ends. Used by the iPhone
/// app, and by `Vesper --ahead` to try it on a recording.
@MainActor
public final class ReadAhead {
    /// Writes out what the speech model heard, with these two steps done by the AI.
    public typealias Write = @Sendable (
        _ raw: String, _ fix: @escaping @Sendable (String) async -> String?, _ tidy: @escaping @Sendable (String) async -> String?
    ) async -> Dictation

    /// Nothing is ready to tidy before this much has been said.
    static let firstReading: Double = 5
    /// At least this long between readings, and four times as long as a reading takes, so the
    /// phone isn't kept busy and the last reading seldom has to wait for one of these.
    static let pause: Double = 2
    /// A recording that takes longer than this to read isn't read again until it ends.
    static let longestReading: Double = 1

    private let ahead: TidyAhead
    private let write: Write
    private var loop: Task<Void, Never>?
    private var reading: Task<String?, Never>?

    /// `fix` and `tidy` say which of the AI's two steps are on.
    public init(
        fix: Bool, tidy: Bool, british: Bool, before: String?, triggers: [String], protected: [String], write: @escaping Write
    ) {
        self.write = write
        ahead = TidyAhead(
            fix: { text, _ in
                guard fix else { return nil }
                return try await OnDeviceAI.fixSelfCorrection(in: text, keeping: triggers)
            },
            tidy: { text, first in
                guard tidy else { return nil }
                let answer = try await OnDeviceAI.tidy(text, keeping: protected, british: british, before: first ? before : nil)
                // The next question's session, ready before it's needed: a new one is 0.25 seconds slower.
                OnDeviceAI.warmUpTidy(british: british)
                return answer
            },
            trouble: { error in
                switch error as? OnDeviceAI.Problem {
                case .unavailable, .busy: .model
                case .tooSlow: .slow
                default: .words
                }
            })
    }

    /// Starts reading along. `heard` gives the sound after the first so many samples, and `read`
    /// turns a recording into text.
    public func start(
        sampleRate: Double, heard: @escaping @MainActor (Int) -> [Float], read: @escaping @MainActor ([Float]) async -> String?
    ) {
        loop?.cancel()
        let (ahead, write) = (ahead, write)
        loop = Task {
            var samples: [Float] = []
            var wait = Self.firstReading
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(wait))
                guard !Task.isCancelled else { return }
                let new = heard(samples.count)
                wait = Self.pause
                guard !new.isEmpty, sampleRate > 0 else { continue }
                samples += new
                let started = ContinuousClock.now
                let soFar = samples
                let reading = Task { await read(soFar) }
                self.reading = reading
                guard let raw = await reading.value, !Task.isCancelled else { continue }
                let took = (ContinuousClock.now - started) / .seconds(1)
                _ = await write(raw, { await ahead.fixSoFar($0) }, { await ahead.tidySoFar($0); return nil })
                guard took < Self.longestReading else { return }
                wait = max(Self.pause, took * 4)
            }
        }
    }

    /// The recording has ended, or been thrown away.
    public func stop() {
        loop?.cancel()
        loop = nil
    }

    /// Waits for a reading under way, so the last one doesn't share the speech model with it.
    public func lastReading() async {
        _ = await reading?.value
        reading = nil
    }

    /// The finished dictation, from a reading of the whole recording.
    public func finish(_ raw: String) async -> (dictation: Dictation, report: TidyAhead.Report) {
        stop()
        let ahead = ahead
        await ahead.stopped(raw)
        let dictation = await write(raw, { await ahead.fixed($0) }, { await ahead.tidied($0) })
        return (dictation, await ahead.report)
    }
}
