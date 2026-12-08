import SwiftUI
import VesperCore

/// In place of the keys while you talk (SPEC.md 9.2): the logo's dusk sky, its starlings
/// following your voice, and the last few words heard.
struct ListeningView: View {
    let talker: KeyboardTalker
    let isWriting: Bool

    var body: some View {
        ZStack {
            Dusk()
            Sky(talker: talker, isWriting: isWriting)
                .padding(.top, 34)
                .padding(.bottom, 44)
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    button("xmark", label: "Throw away", colour: .white, background: .white.opacity(0.18)) { talker.cancel() }
                    Title(talker: talker, isWriting: isWriting)
                        .frame(maxWidth: .infinity)
                    button("checkmark", label: "Finish", colour: Dusk.night, background: .white) { talker.talk() }
                }
                Spacer()
                HStack(alignment: .bottom, spacing: 0) {
                    if talker.showsGlobe { globe }
                    Words(talker: talker, isWriting: isWriting)
                        .frame(maxWidth: .infinity)
                    // So the words stay in the middle.
                    if talker.showsGlobe { globe.hidden() }
                }
            }
            .padding(10)
        }
        .clipShape(.rect(cornerRadius: 26))
        .padding(.horizontal, 5)
        .padding(.vertical, 3)
    }

    /// On iPhones that don't show their own below the keyboard.
    private var globe: some View {
        Button { talker.act(.globe, at: nil) } label: {
            Image(systemName: "globe")
                .font(.title3)
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Next keyboard")
    }

    private func button(_ symbol: String, label: String, colour: Color, background: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.headline.weight(.bold))
                .foregroundStyle(colour)
                .frame(width: 62, height: 46)
                .background(background, in: .capsule)
        }
        .buttonStyle(.plain)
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
        .font(.headline)
        .foregroundStyle(.white)
    }

    private var words: String {
        if let note = talker.note { return note }
        if isWriting { return talker.isCommand ? "Thinking" : "Writing" }
        return talker.isCommand ? "Say what to do" : "Listening"
    }
}

/// Apart from the rest, as the level changes ten times a second.
private struct Sky: View {
    let talker: KeyboardTalker
    let isWriting: Bool

    var body: some View { FlockView(level: isWriting ? 0.12 : talker.level, count: 130) }
}

private struct Words: View {
    let talker: KeyboardTalker
    let isWriting: Bool

    var body: some View {
        Group {
            if let heard = talker.heard, !heard.isEmpty {
                Text(heard)
                    .font(.callout.weight(.medium))
                    .foregroundStyle(.white.opacity(isWriting ? 0.6 : 1))
            } else if !isWriting {
                Text("Tap the tick when you've finished")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.85))
            }
        }
        .multilineTextAlignment(.center)
        .lineLimit(2)
        .minimumScaleFactor(0.8)
        .padding(.horizontal, 8)
        .padding(.bottom, 4)
        .animation(.easeOut(duration: 0.15), value: talker.heard)
    }
}
