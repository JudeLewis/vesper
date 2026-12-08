import AudioToolbox
import VesperCore

/// The sounds as listening starts and stops (SPEC.md 9.2). System sounds, so the iPhone's silent
/// switch quietens them. scripts/make-sounds.py makes the files.
@MainActor
enum Sounds {
    private static var loaded: [Listening.Sound: SystemSoundID] = [:]

    static func play(_ sound: Listening.Sound) {
        if loaded[sound] == nil, let file = Bundle.main.url(forResource: sound.rawValue, withExtension: "wav") {
            var id: SystemSoundID = 0
            if AudioServicesCreateSystemSoundID(file as CFURL, &id) == kAudioServicesNoError { loaded[sound] = id }
        }
        if let id = loaded[sound] { AudioServicesPlaySystemSound(id) }
    }
}
