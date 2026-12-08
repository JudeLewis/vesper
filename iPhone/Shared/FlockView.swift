import SwiftUI
import VesperCore

/// The logo's dusk sky.
struct Dusk: View {
    static let night = Color(red: 0x1B / 255, green: 0x25 / 255, blue: 0x50 / 255)
    static let violet = Color(red: 0x4A / 255, green: 0x3C / 255, blue: 0x7A / 255)
    static let glow = Color(red: 0xE9 / 255, green: 0x84 / 255, blue: 0x6B / 255)

    /// How far down the glow is at its brightest: past 1, so white words near the bottom stay readable.
    var glowsAt = 1.25

    var body: some View {
        LinearGradient(
            stops: [.init(color: Self.night, location: 0), .init(color: Self.violet, location: glowsAt * 0.6), .init(color: Self.glow, location: glowsAt)],
            startPoint: .top, endPoint: .bottom)
    }
}

/// The logo's starlings, moving with a voice (SPEC.md 9.2).
struct FlockView: View {
    /// How loud the voice is now, 0 to 1.
    var level: Float
    var count = 150
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var voice = Voice()

    /// Changed as it's drawn, so not something that redraws it.
    private final class Voice {
        var heard = FlockVoice()
        var flock: Flock?
        let began = Date.now
    }

    var body: some View {
        // With Reduce Motion the birds hold still, and only their spread follows the voice.
        TimelineView(.animation(minimumInterval: 1 / 30)) { timeline in
            Canvas { canvas, size in
                let time = timeline.date.timeIntervalSince(voice.began)
                voice.heard.hear(level, at: time)
                let flock = voice.flock ?? Flock(count: count)
                voice.flock = flock
                let biggest = max(2, min(size.width, size.height * 2) / 90)
                for bird in flock.birds {
                    let place = Flock.place(bird, time: reduceMotion ? 3 : time, loudness: { voice.heard.loudness(reduceMotion ? 0 : $0) })
                    let width = biggest * bird.size
                    let dot = CGRect(x: place.across * size.width - width / 2, y: place.down * size.height - width / 2, width: width, height: width)
                    canvas.fill(Path(ellipseIn: dot), with: .color(.white.opacity(bird.brightness)))
                }
            }
        }
        .accessibilityHidden(true)
    }
}
