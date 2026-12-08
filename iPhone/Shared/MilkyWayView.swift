import SwiftUI
import VesperCore

/// The logo's dusk sky.
struct Dusk: View {
    static let night = Color(red: 0x1B / 255, green: 0x25 / 255, blue: 0x50 / 255)
    static let violet = Color(red: 0x4A / 255, green: 0x3C / 255, blue: 0x7A / 255)
    static let plum = Color(red: 0x6A / 255, green: 0x4A / 255, blue: 0x86 / 255)
    static let glow = Color(red: 0xE9 / 255, green: 0x84 / 255, blue: 0x6B / 255)
    static let peach = Color(red: 0xF6 / 255, green: 0xB1 / 255, blue: 0x97 / 255)

    /// How far down the glow is at its brightest: past 1, so white words near the bottom stay readable.
    var glowsAt = 1.25

    var body: some View {
        LinearGradient(
            stops: [.init(color: Self.night, location: 0), .init(color: Self.violet, location: glowsAt * 0.6), .init(color: Self.glow, location: glowsAt)],
            startPoint: .top, endPoint: .bottom)
    }

    /// A sunset under the stars: behind the Milky Way.
    static let sky = LinearGradient(
        stops: [
            .init(color: Color(red: 0x14 / 255, green: 0x1B / 255, blue: 0x42 / 255), location: 0),
            .init(color: Color(red: 0x2F / 255, green: 0x2E / 255, blue: 0x69 / 255), location: 0.42),
            .init(color: Color(red: 0x57 / 255, green: 0x40 / 255, blue: 0x7C / 255), location: 0.68),
            .init(color: Color(red: 0x8A / 255, green: 0x56 / 255, blue: 0x79 / 255), location: 0.84),
            .init(color: glow, location: 1),
        ],
        startPoint: .top, endPoint: .bottom)

    /// Brighter lower down, for the top of the app's pages.
    static let sunset = LinearGradient(
        stops: [
            .init(color: Color(red: 0x14 / 255, green: 0x1B / 255, blue: 0x42 / 255), location: 0),
            .init(color: Color(red: 0x2C / 255, green: 0x2C / 255, blue: 0x66 / 255), location: 0.34),
            .init(color: Color(red: 0x5C / 255, green: 0x42 / 255, blue: 0x7F / 255), location: 0.64),
            .init(color: Color(red: 0xA9 / 255, green: 0x60 / 255, blue: 0x7B / 255), location: 0.86),
            .init(color: glow, location: 1),
        ],
        startPoint: .top, endPoint: .bottom)

    /// The mic button.
    static let button = LinearGradient(
        stops: [
            .init(color: Color(red: 0x2B / 255, green: 0x34 / 255, blue: 0x70 / 255), location: 0),
            .init(color: Color(red: 0x6A / 255, green: 0x4A / 255, blue: 0x86 / 255), location: 0.52),
            .init(color: glow, location: 1),
        ],
        startPoint: .top, endPoint: .bottom)

    /// Buttons that say yes: night-blue words go on it.
    static let coral = LinearGradient(colors: [peach, glow], startPoint: .top, endPoint: .bottom)
}

/// The Milky Way, rolling with a voice (SPEC.md 9.2).
struct MilkyWayView: View {
    enum Moves: Equatable {
        /// With a voice: how loud the microphone is now, 0 to 1.
        case voice(Float)
        /// By itself, gently.
        case breathing
    }

    var moves: Moves
    var count = 520
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sky = Sky()

    /// Changed as it's drawn, so not something that redraws it.
    private final class Sky {
        var voice = HeardVoice()
        var band: MilkyWay?
        let faint = MilkyWay(stars: 70)
        let began = Date.now
    }

    /// How many shades of each colour: stars that share one are drawn together, as it's quicker.
    private static let shades = 6

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30)) { timeline in
            Canvas { canvas, size in
                let now = timeline.date.timeIntervalSince(sky.began)
                // With Reduce Motion the stars hold still, and only their spread follows the voice.
                let time = reduceMotion ? 3 : now
                let loudness = loudness(at: now)
                glow(&canvas, size, time, loudness)
                stars(canvas, size, time, loudness)
            }
        }
        .accessibilityHidden(true)
    }

    /// How loud it was for each part of the band, from the middle out to the ends.
    private func loudness(at now: Double) -> [Double] {
        if case .voice(let level) = moves { sky.voice.hear(level, at: now) }
        return (0...20).map { step in
            let ago = reduceMotion ? 0 : Double(step) / 40
            return moves == .breathing ? (reduceMotion ? 0.35 : 0.35 + 0.2 * sin((now - ago) * 1.1)) : sky.voice.loudness(ago)
        }
    }

    private func heard(_ loudness: [Double], _ across: Double) -> Double { loudness[min(20, max(0, Int((MilkyWay.delay(across) * 40).rounded())))] }

    private func glow(_ canvas: inout GraphicsContext, _ size: CGSize, _ time: Double, _ loudness: [Double]) {
        canvas.blendMode = .screen
        for place in 0...12 {
            let across = Double(place) / 12, loud = heard(loudness, across)
            let middle = CGPoint(x: across * size.width, y: MilkyWay.wave(across, time: time, loudness: loud) * size.height)
            let radius = (0.15 + 0.1 * loud) * size.height + size.width / 30
            let colour = place % 3 == 0 ? Color(red: 244 / 255, green: 166 / 255, blue: 140 / 255) : Color(red: 150 / 255, green: 120 / 255, blue: 214 / 255)
            canvas.fill(
                Path(ellipseIn: CGRect(x: middle.x - radius, y: middle.y - radius, width: radius * 2, height: radius * 2)),
                with: .radialGradient(Gradient(colors: [colour.opacity(0.12 + 0.18 * loud), colour.opacity(0)]), center: middle, startRadius: 0, endRadius: radius))
        }
        canvas.blendMode = .normal
    }

    private func stars(_ canvas: GraphicsContext, _ size: CGSize, _ time: Double, _ loudness: [Double]) {
        var paths = Array(repeating: Path(), count: MilkyWay.Tint.allCases.count * Self.shades)
        func add(_ star: MilkyWay.Star, tint: Int, down: Double, radius: Double, opacity: Double) {
            let shade = min(Self.shades - 1, max(0, Int(opacity * Double(Self.shades))))
            paths[tint * Self.shades + shade].addEllipse(in: CGRect(x: star.across * size.width - radius, y: down * size.height - radius, width: radius * 2, height: radius * 2))
        }
        // A few faint ones all over the sky.
        for star in sky.faint.stars {
            add(star, tint: 0, down: (star.size - 0.5) * 2 * 0.75, radius: 0.5 + 0.5 * abs(star.spread), opacity: MilkyWay.opacity(star, time: time) * 0.4)
        }
        let band = sky.band ?? MilkyWay(stars: count)
        sky.band = band
        for star in band.stars {
            let loud = heard(loudness, star.across)
            add(star, tint: MilkyWay.Tint.allCases.firstIndex(of: star.tint) ?? 0, down: MilkyWay.down(star, time: time, loudness: loud),
                radius: MilkyWay.radius(star, loudness: loud), opacity: MilkyWay.opacity(star, time: time))
        }
        for (place, path) in paths.enumerated() where !path.isEmpty {
            canvas.fill(path, with: .color(Self.colours[place / Self.shades].opacity((Double(place % Self.shades) + 0.5) / Double(Self.shades))))
        }
    }

    /// In the same order as the tints.
    private static let colours = [Color.white, Color(red: 1, green: 216 / 255, blue: 196 / 255), Color(red: 210 / 255, green: 204 / 255, blue: 1)]
}
