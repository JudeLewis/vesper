import SwiftUI
import VesperCore

/// In place of the keys while you talk (SPEC.md 9.2): bars that move with your voice, the last few
/// words heard, and the tone. Straight on the keyboard's own background, so it looks part of it.
struct ListeningView: View {
    let talker: KeyboardTalker
    let isWriting: Bool

    /// The round buttons, and the rows below the bars.
    private static let top: CGFloat = 56, words: CGFloat = 44, bottom: CGFloat = 42

    var body: some View {
        GeometryReader { whole in
            ZStack(alignment: .top) {
                // Up between the two buttons, where they're tallest.
                VoiceBarsView(sound: { talker.sound() }, isWriting: isWriting)
                    .frame(maxWidth: 440)
                    .frame(height: max(40, whole.size.height - 34 - Self.words - Self.bottom))
                    .padding(.top, 34)
                VStack(spacing: 0) {
                    HStack(spacing: 12) {
                        button("xmark", label: "Throw away", colour: .primary, background: Color(KeyColours.key)) { talker.cancel() }
                        Title(talker: talker, isWriting: isWriting)
                            .frame(maxWidth: .infinity)
                        button("checkmark", label: "Finish", colour: Dusk.night, background: Dusk.coral) { talker.talk() }
                    }
                    .frame(height: Self.top)
                    Spacer(minLength: 0)
                    Words(talker: talker, isWriting: isWriting)
                        .frame(height: Self.words)
                    HStack(spacing: 4) {
                        if talker.showsGlobe { globe }
                        // Not for Command Mode's answers, which are as they're asked for.
                        if !isWriting, !talker.isCommand { ToneRow(talker: talker) } else { Spacer() }
                    }
                    .frame(height: Self.bottom)
                }
                .padding(.horizontal, 10)
            }
            .frame(maxWidth: .infinity)
        }
    }

    /// On iPhones that don't show their own below the keyboard.
    private var globe: some View {
        Button { talker.act(.globe, at: nil) } label: {
            Image(systemName: "globe")
                .font(.title3)
                .foregroundStyle(.primary)
                .frame(width: 44, height: 42)
                .contentShape(.rect)
        }
        .buttonStyle(Press())
        .accessibilityLabel("Next keyboard")
    }

    private func button(_ symbol: String, label: String, colour: Color, background: some ShapeStyle, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 19, weight: .bold))
                .foregroundStyle(colour)
                .frame(width: 50, height: 50)
                .background(background, in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(Press())
        .accessibilityLabel(label)
        // Nothing to press while it's writing.
        .opacity(isWriting ? 0 : 1)
        .disabled(isWriting)
        .accessibilityHidden(isWriting)
    }
}

private struct Title: View {
    let talker: KeyboardTalker
    let isWriting: Bool

    var body: some View {
        HStack(spacing: 6) {
            if talker.isCommand { Image(systemName: "sparkles") }
            Text(words).lineLimit(2).minimumScaleFactor(0.8).multilineTextAlignment(.center)
        }
        .font(.system(size: 17, weight: .semibold))
    }

    private var words: String {
        if let note = talker.note { return note }
        if isWriting { return talker.isCommand ? "Thinking" : "Writing" }
        return talker.isCommand ? "Say what to do" : "Listening"
    }
}

/// A row of bars in the colours of a sunset (SPEC.md 9.2): each sound lifts the middle and runs out to
/// both ends, and silence is a row of dots.
private struct VoiceBarsView: View {
    let sound: () -> SoundTail?
    let isWriting: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    @State private var playing = Playing()

    /// Changed as it's drawn, so not something that redraws it.
    private final class Playing {
        var player = VoicePlayer()
        var tail = SoundTail()
        let began = Date.now
    }

    private static let width: CGFloat = 6, margin: CGFloat = 22
    private static let night = [colour(0xA99BE8), colour(0xF3C1C0), colour(0xE9846B)]
    private static let day = [colour(0x4A3C7A), colour(0xB5607A), colour(0xE9846B)]

    private static func colour(_ hex: UInt32) -> Color {
        Color(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { canvas, size in
                let heights = heights(at: timeline.date.timeIntervalSince(playing.began))
                let middle = size.height / 2, tallest = min(71, middle)
                let gap = (size.width - Self.margin * 2) / CGFloat(VoiceBars.count - 1)
                var bars = Path()
                for (number, height) in heights.enumerated() {
                    let half = Self.width / 2 + CGFloat(height) * (tallest - Self.width / 2)
                    let bar = CGRect(x: Self.margin + CGFloat(number) * gap - Self.width / 2, y: middle - half, width: Self.width, height: half * 2)
                    bars.addRoundedRect(in: bar, cornerSize: CGSize(width: Self.width / 2, height: Self.width / 2))
                }
                canvas.fill(bars, with: .linearGradient(
                    Gradient(colors: scheme == .dark ? Self.night : Self.day),
                    startPoint: CGPoint(x: 0, y: middle - tallest), endPoint: CGPoint(x: 0, y: middle + tallest)))
            }
        }
        .accessibilityHidden(true)
    }

    private func heights(at time: Double) -> [Double] {
        if isWriting { return VoiceBars.ripple(at: time, still: reduceMotion) }
        if let new = sound() { playing.tail = new }
        playing.player.play(playing.tail, at: time)
        return VoiceBars.heights(still: reduceMotion) { playing.player.loudness($0) }
    }
}

private struct Words: View {
    let talker: KeyboardTalker
    let isWriting: Bool

    var body: some View {
        Group {
            if let heard = talker.heard, !heard.isEmpty {
                Text(heard)
                    .font(.system(size: 16))
                    .foregroundStyle(isWriting ? .secondary : .primary)
            } else if !isWriting {
                Text("Tap the tick when you\u{2019}ve finished")
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
            }
        }
        .multilineTextAlignment(.center)
        .lineLimit(2)
        .minimumScaleFactor(0.8)
        .padding(.horizontal, 14)
        .animation(.easeOut(duration: 0.15), value: talker.heard)
    }
}
