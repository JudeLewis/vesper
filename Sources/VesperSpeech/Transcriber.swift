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

    private var loaded: (model: SpeechModel, task: Task<AsrManager, Error>)?

    /// Starts loading `model` if it isn't already. Safe to call again; a failed
    /// load is forgotten so the next call tries afresh. It reports no progress: FluidAudio
    /// counts each model file from 0 to 1 in turn, downloading and then loading, so its
    /// number jumps back and stands still while the model gets ready for the chip.
    public func prepare(_ model: SpeechModel) async throws {
        _ = try await manager(for: model)
    }

    /// Samples are mono at `sampleRate`; they are resampled to the 16 kHz the model needs.
    public func transcribe(_ samples: [Float], sampleRate: Double, model: SpeechModel) async throws -> String {
        try await result(samples, sampleRate: sampleRate, model: model).0.text
    }

    /// For Type as I speak: each word heard, with when it was said (seconds from the start of `samples`).
    public func words(_ samples: [Float], sampleRate: Double, model: SpeechModel) async throws -> [HeardWord] {
        try await heard(samples, sampleRate: sampleRate, model: model).words
    }

    /// The text, and each word with when and how loud it was said.
    public func heard(_ samples: [Float], sampleRate: Double, model: SpeechModel) async throws -> (text: String, words: [HeardWord]) {
        let (result, audio) = try await self.result(samples, sampleRate: sampleRate, model: model)
        let words = buildWordTimings(from: result.tokenTimings ?? []).map { word in
            HeardWord(word.word, start: word.startTime, end: word.endTime,
                      loudness: Self.loudness(of: audio, from: word.startTime, to: word.endTime))
        }
        return (result.text, words)
    }

    private func result(_ samples: [Float], sampleRate: Double, model: SpeechModel) async throws -> (ASRResult, [Float]) {
        let manager = try await manager(for: model)
        var audio = try AudioConverter().resample(samples, from: sampleRate)

        // The model needs at least a second; pad short clips with silence.
        if audio.count < 16_000 { audio += [Float](repeating: 0, count: 16_000 - audio.count) }

        var state = TdtDecoderState.make(decoderLayers: await manager.decoderLayerCount)
        return (try await manager.transcribe(audio, decoderState: &state), audio)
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

    private func manager(for model: SpeechModel) async throws -> AsrManager {
        if loaded?.model != model {
            // Loading from a folder is one long step, so it's kept off this actor.
            let task = Task.detached { [folder] in
                let models = if let folder {
                    try AsrModels.loadLocal(from: model.folder(in: folder), version: model.version)
                } else {
                    try await AsrModels.downloadAndLoad(version: model.version)
                }
                let manager = AsrManager(config: .default)
                try await manager.loadModels(models)
                return manager
            }
            loaded = (model, task)
        }
        guard let task = loaded?.task else { throw CancellationError() }
        do {
            return try await task.value
        } catch {
            if loaded?.model == model { loaded = nil }
            throw error
        }
    }
}
