import AVFoundation
import VesperCore
import VesperSpeech
import os

/// The microphone for a keyboard session. It runs for the whole session, so
/// iOS lets Vesper keep listening in the background, but sound is only kept
/// between `beginCapture` and `endCapture`. Everything else is thrown away
/// as it arrives. Nothing is written to disk.
final class SessionMic {
    enum MicError: LocalizedError {
        case noMicrophone
        var errorDescription: String? { "No microphone found." }
    }

    private struct Captured {
        var capturing = false
        var samples: [Float] = []
        var meter = SoundMeter()
    }

    private let engine = AVAudioEngine()
    private let captured = OSAllocatedUnfairLock(initialState: Captured())
    private(set) var sampleRate: Double = 0

    var isRunning: Bool { engine.isRunning }

    /// How loud it's been while capturing, for Home's stars.
    var sound: SoundTail { captured.withLock { $0.meter.tail } }

    /// The same, for the keyboard's bars.
    private let soundFile: SoundFile?

    init(soundFile: SoundFile?) { self.soundFile = soundFile }

    /// Also used to restart after iOS changes the microphone (AirPods in or out).
    func start() throws {
        let input = engine.inputNode
        input.removeTap(onBus: 0)
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { throw MicError.noMicrophone }
        sampleRate = format.sampleRate
        // As little at a time as iOS allows, so the bars keep up with the voice.
        input.installTap(onBus: 0, bufferSize: 1024, format: format, block: Self.tapBlock(into: captured, rate: format.sampleRate, soundFile: soundFile))
        engine.prepare()
        do {
            try engine.start()
        } catch {
            input.removeTap(onBus: 0)
            throw error
        }
    }

    func stop() {
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        captured.withLock { $0 = Captured() }
    }

    func beginCapture() {
        let reserve = Int(sampleRate) * 60
        captured.withLock {
            $0.samples = []
            $0.samples.reserveCapacity(reserve)
            $0.meter = SoundMeter(recording: Int64(Date.now.timeIntervalSince1970 * 1000))
            $0.capturing = true
        }
    }

    /// What's been kept since the first `from` samples, still keeping (Type as I speak, SPEC.md
    /// 9.4). Only the new part is copied, so the microphone isn't held up by a long recording.
    func heard(from: Int) -> [Float] {
        captured.withLock { from < $0.samples.count ? Array($0.samples[from...]) : [] }
    }

    /// Stops keeping sound and hands back what was kept.
    func endCapture() -> [Float] {
        captured.withLock {
            let samples = $0.samples
            $0 = Captured()
            return samples
        }
    }

    /// Built outside any actor: the audio thread calls it, not the main thread.
    private static func tapBlock(into captured: OSAllocatedUnfairLock<Captured>, rate: Double, soundFile: SoundFile?) -> AVAudioNodeTapBlock {
        { buffer, _ in
            guard captured.withLock({ $0.capturing }), let (heard, _) = MonoMix.mix(buffer) else { return }
            let sound = captured.withLock { captured -> SoundTail? in
                guard captured.capturing else { return nil }
                captured.samples.append(contentsOf: heard)
                captured.meter.hear(heard, rate: rate)
                return captured.meter.tail
            }
            if let sound { soundFile?.save(sound) }
        }
    }
}
