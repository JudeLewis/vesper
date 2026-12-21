import CoreML
import FluidAudio
import Foundation
import VesperCore

/// Turns recorded samples into text with a Parakeet model, on this device.
///
/// The model downloads once (about 600 MB for Ultra) into Application Support/FluidAudio
/// (in ~/Library on the Mac, in the app's own folder on the iPhone), then loads from there.
public actor Transcriber {
    /// Where the models are, if not in the usual place. They're never downloaded there.
    private let folder: URL?

    public init(folder: URL? = nil) { self.folder = folder }

    /// `checksFiles`: through FluidAudio's download, which checks the files (`ModelLoad`).
    private var loaded: (model: SpeechModel, checksFiles: Bool, task: Task<AsrManager, Error>)?
    /// Whether `loaded` has finished: it's used from then on, and the stand-in let go.
    private var ready: SpeechModel?
    /// The model on the main processor, used while the Neural Engine's copy gets ready, which
    /// takes minutes after an install (17 Dec 2026). It loads in seconds and, on a Mac mini, wrote
    /// 7.5 seconds of speech in 0.2 seconds.
    private var standIn: (model: SpeechModel, task: Task<AsrManager, Error>)?

    /// Whether the last words written came from the stand-in, for the iPhone's trace only: another
    /// reading in between can change it.
    public private(set) var usedStandIn = false

    /// Lets go of the loaded model, as when Hebrew is chosen, which has its own (SPEC.md 4.14).
    public func unload() {
        loaded?.task.cancel()
        loaded = nil
        ready = nil
        standIn?.task.cancel()
        standIn = nil
    }

    /// Whether `model` is ready on the Neural Engine (or from its folder), not only the stand-in.
    public func isReady(_ model: SpeechModel) -> Bool { ready == model }

    /// Starts loading `model` if it isn't already. Safe to call again; a failed
    /// load is forgotten so the next call tries afresh. It reports no progress: FluidAudio
    /// counts each model file from 0 to 1 in turn, downloading and then loading, so its
    /// number jumps back and stands still while the model gets ready for the chip.
    ///
    /// A downloaded model is loaded from its files; one that isn't has its missing files downloaded
    /// first. `lastTry` lets FluidAudio's download check them and fetch any that won't load: only
    /// once every other try has failed, as it deletes a file that fails to load, good or not
    /// (`ModelLoad`, 19 Dec 2026).
    public func prepare(_ model: SpeechModel, lastTry: Bool = false) async throws {
        _ = try await manager(for: model, lastTry: lastTry)
    }

    /// Loads `model` on the main processor to use until `prepare` has finished. Only once it's
    /// downloaded, and not from another folder (the keyboard's own copy). True once it can be used.
    public func prepareStandIn(_ model: SpeechModel) async -> Bool {
        guard folder == nil, ready != model, model.isDownloaded else { return false }
        if standIn?.model != model {
            let task = Task.detached {
                let configuration = MLModelConfiguration()
                configuration.computeUnits = .cpuOnly
                let models = try AsrModels.loadLocal(
                    from: AsrModels.defaultCacheDirectory(for: model.version), version: model.version,
                    configuration: configuration, encoderComputeUnits: .cpuOnly)
                let manager = AsrManager(config: .default)
                try await manager.loadModels(models)
                // It gets ready on its first reading (3 seconds on a Mac mini), so that's done now,
                // unless the Neural Engine's copy is ready by then.
                try Task.checkCancellation()
                var state = TdtDecoderState.make(decoderLayers: await manager.decoderLayerCount)
                _ = try await manager.transcribe([Float](repeating: 0, count: 16_000), decoderState: &state)
                return manager
            }
            standIn = (model, task)
        }
        guard let task = standIn?.task else { return false }
        do {
            _ = try await task.value
            return ready != model
        } catch {
            if standIn?.model == model { standIn = nil }
            return false
        }
    }

    /// Samples are mono at `sampleRate`; they are resampled to the 16 kHz the model needs.
    public func transcribe(_ samples: [Float], sampleRate: Double, model: SpeechModel) async throws -> String {
        try await result(samples, sampleRate: sampleRate, model: model).text
    }

    /// For Type as I speak: each word heard, with when it was said (seconds from the start of `samples`).
    public func words(_ samples: [Float], sampleRate: Double, model: SpeechModel) async throws -> [HeardWord] {
        try await heard(samples, sampleRate: sampleRate, model: model).words
    }

    /// The text, and each word with when and how loud it was said.
    public func heard(_ samples: [Float], sampleRate: Double, model: SpeechModel) async throws -> (text: String, words: [HeardWord]) {
        let (text, timings, audio, isBetter) = try await result(samples, sampleRate: sampleRate, model: model)
        let words = buildWordTimings(from: timings).map { word in
            HeardWord(word.word, start: word.startTime, end: word.endTime,
                      loudness: Self.loudness(of: audio, from: word.startTime, to: word.endTime),
                      confidence: Self.confidence(of: timings, from: word.startTime, to: word.endTime))
        }
        return (text, isBetter ? HeardWord.rewritten(words, as: text) : words)
    }

    /// How sure the model was of a word: the least sure of its pieces, as one unsure piece is
    /// enough to make it a guess (SPEC.md 4.14).
    static func confidence(of timings: [TokenTiming], from start: Double, to end: Double) -> Float? {
        timings.filter { $0.startTime >= start - 0.001 && $0.endTime <= end + 0.001 }.map(\.confidence).min()
    }

    /// `isBetter` if a word from the dictionary was heard (below), so the text isn't as timed.
    private func result(
        _ samples: [Float], sampleRate: Double, model: SpeechModel
    ) async throws -> (text: String, timings: [TokenTiming], audio: [Float], isBetter: Bool) {
        let manager = try await managerNow(for: model)
        var audio = try AudioConverter().resample(samples, from: sampleRate)

        // The model needs at least a second; pad short clips with silence.
        if audio.count < 16_000 { audio += [Float](repeating: 0, count: 16_000 - audio.count) }

        var state = TdtDecoderState.make(decoderLayers: await manager.decoderLayerCount)
        let result = try await manager.transcribe(audio, decoderState: &state)
        let timings = result.tokenTimings ?? []
        guard let better = await hearingWords(result.text, timings, audio) else { return (result.text, timings, audio, false) }
        return (better, timings, audio, true)
    }

    // MARK: Words to listen for (SPEC.md 4.2)

    /// A second, small model that hears whether a word was said, and the words it can listen for.
    private var ear: (words: [String], models: CtcModels)?
    private var gettingEar: Task<CtcModels, Error>?
    private var wanted: [String] = []
    /// The small model listening for the few words that what was said sounds like.
    private var session: (words: [String], listening: VocabularyBoostingSession)?

    /// Listens for these from now on, such as a name the speech model doesn't know. The small model
    /// (98 MB) downloads the first time there are any. Safe to call often. False if it couldn't be had.
    @discardableResult
    public func listen(for words: [String]) async -> Bool {
        wanted = words
        guard !words.isEmpty else {
            ear = nil
            session = nil
            return true
        }
        if let ear {
            self.ear = (words, ear.models)
            return true
        }
        if gettingEar == nil { gettingEar = Task.detached { try await CtcModels.downloadAndLoad() } }
        let models = try? await gettingEar?.value
        gettingEar = nil
        guard let models else { return false }
        // As they are by now.
        ear = wanted.isEmpty ? nil : (wanted, models)
        return true
    }

    /// What was said, if it has words listened for that the speech model heard as something else.
    private func hearingWords(_ text: String, _ timings: [TokenTiming], _ audio: [Float]) async -> String? {
        guard let ear else { return nil }
        let words = ListenFor.candidates(in: text, from: ear.words)
        guard !words.isEmpty else { return nil }
        if session?.words != words {
            let vocabulary = CustomVocabularyContext(terms: words.map { CustomVocabularyTerm(text: $0) })
            // Between missing words that were said and finding ones that weren't (docs/architecture.md).
            guard let new = try? await VocabularyBoostingSession(
                vocabulary: vocabulary, ctcModels: ear.models, thresholds: .init(cbw: 2, minSimilarity: 0.55)) else { return nil }
            session = (words, new)
        }
        guard let session, session.words == words,
              let heard = await session.listening.rescore(text: text, tokenTimings: timings, audioSamples: audio), heard.wasModified else { return nil }
        let better = ListenFor.checked(text, heard: heard.text, listeningFor: words)
        return better == text ? nil : better
    }

    /// How loud a word was: its loudest 30 ms. A word's timing runs on to the
    /// next word, pauses included, so an average would make short words before
    /// a pause seem quiet (it left out "Scratch that." on 3 Nov 2026).
    private static func loudness(of audio: [Float], from start: Double, to end: Double) -> Float {
        let first = max(0, min(audio.count, Int(start * 16_000)))
        let last = max(first, min(audio.count, Int(min(end, start + 0.6) * 16_000)))
        var loudest: Float = 0
        var frame = first
        while frame < last {
            let stop = min(last, frame + 480)
            let sum = audio[frame..<stop].reduce(Float(0)) { $0 + $1 * $1 }
            loudest = max(loudest, (sum / Float(stop - frame)).squareRoot())
            frame = stop
        }
        return loudest
    }

    /// For test mode: reads a sound file as mono 16 kHz samples.
    public static func samples(fromFile url: URL) throws -> [Float] {
        try AudioConverter().resampleAudioFile(url)
    }

    /// The Neural Engine's copy once it's ready; until then the stand-in if it has loaded.
    private func managerNow(for model: SpeechModel) async throws -> AsrManager {
        if ready != model, let standIn, standIn.model == model, let manager = try? await standIn.task.value, ready != model {
            usedStandIn = true
            return manager
        }
        usedStandIn = false
        return try await manager(for: model)
    }

    private func manager(for model: SpeechModel, lastTry: Bool = false) async throws -> AsrManager {
        // A load from the files already under way (a dictation can start one) is waited for, and the
        // files are checked only if it fails too. A failed load is forgotten, so this one starts afresh.
        if lastTry, let running = loaded, running.model == model, !running.checksFiles {
            do { return try await manager(for: model) } catch let error as CancellationError { throw error } catch {}
        }
        if loaded?.model != model {
            ready = nil
            if standIn?.model != model { standIn = nil }
            let way = ModelLoad.way(downloaded: model.isDownloaded, lastTry: lastTry)
            let checksFiles = folder == nil && way == .repair
            // Loading from a folder is one long step, so it's kept off this actor.
            let task = Task.detached { [folder] in
                let models: AsrModels
                if let folder {
                    models = try AsrModels.loadLocal(from: model.folder(in: folder), version: model.version)
                } else if checksFiles {
                    models = try await AsrModels.downloadAndLoad(version: model.version)
                } else {
                    if way == .fetch { try await model.fetch() }
                    do {
                        models = try AsrModels.loadLocal(
                            from: AsrModels.defaultCacheDirectory(for: model.version), version: model.version)
                    } catch where way == .fetch && lastTry {
                        // Fetched on the last try and still won't load: a file may be damaged.
                        models = try await AsrModels.downloadAndLoad(version: model.version)
                    }
                }
                let manager = AsrManager(config: .default)
                try await manager.loadModels(models)
                return manager
            }
            loaded = (model, checksFiles, task)
        }
        guard let task = loaded?.task else { throw CancellationError() }
        do {
            let manager = try await task.value
            if loaded?.model == model {
                ready = model
                if standIn?.model == model {
                    standIn?.task.cancel()
                    standIn = nil
                }
            }
            return manager
        } catch {
            if loaded?.model == model { loaded = nil }
            throw error
        }
    }
}
