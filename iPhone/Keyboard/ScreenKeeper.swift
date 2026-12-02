import AVFoundation
import UIKit

/// Keeps the screen on while Vesper listens or writes (SPEC.md 9.4), as you don't touch it
/// while you talk. iOS gives keyboards no proper way to do this, so it tries two: the app
/// object's idle timer, reached through the responder chain as openVesper does, and a tiny
/// silent video (awake.mp4, 16 by 16 black), as playing video keeps the screen on.
@MainActor
final class ScreenKeeper {
    private weak var keyboard: UIInputViewController?
    private var player: AVQueuePlayer?
    private var looper: AVPlayerLooper?
    private var layer: AVPlayerLayer?
    private(set) var isOn = false

    init(keyboard: UIInputViewController) {
        self.keyboard = keyboard
    }

    /// Returns what it managed, for the trace, when it changes; nil when nothing changed.
    func keepOn(_ wanted: Bool) -> String? {
        guard wanted != isOn else { return nil }
        isOn = wanted
        let application = self.application
        application?.isIdleTimerDisabled = wanted
        guard wanted else {
            stopVideo()
            return "screen allowed to sleep again"
        }
        let video = playVideo()
        return "trying to keep the screen on: idle timer \(application == nil ? "not reachable" : "asked to stay off"), video \(video ? "playing" : "not playing")"
    }

    private var application: UIApplication? {
        var responder: UIResponder? = keyboard
        while let current = responder {
            if let application = current as? UIApplication { return application }
            responder = current.next
        }
        return nil
    }

    private func playVideo() -> Bool {
        guard let view = keyboard?.view, let url = Bundle.main.url(forResource: "awake", withExtension: "mp4") else { return false }
        // Silent and mixable, so music, podcasts and Vesper's own microphone carry on.
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: .mixWithOthers)
        let player = AVQueuePlayer()
        player.isMuted = true
        player.preventsDisplaySleepDuringVideoPlayback = true
        player.allowsExternalPlayback = false
        looper = AVPlayerLooper(player: player, templateItem: AVPlayerItem(url: url))
        // On screen, but too small and faint to see: video that isn't shown might not count.
        let layer = AVPlayerLayer(player: player)
        layer.frame = CGRect(x: 0, y: 0, width: 2, height: 2)
        layer.opacity = 0.02
        view.layer.addSublayer(layer)
        player.play()
        self.player = player
        self.layer = layer
        return true
    }

    private func stopVideo() {
        player?.pause()
        looper?.disableLooping()
        layer?.removeFromSuperlayer()
        player = nil
        looper = nil
        layer = nil
    }
}
