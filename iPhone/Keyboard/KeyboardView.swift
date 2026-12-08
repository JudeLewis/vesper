import VesperCore
import SwiftUI

/// The keyboard's look, after Wispr Flow's (SPEC.md 9.2): a bar along the top
/// with the mic (or ✕, moving bars and ✓ while listening), and below it a
/// letters page like Apple's, or numbers and punctuation with "again".
struct KeyboardView: View {
    let talker: KeyboardTalker

    var body: some View {
        VStack(spacing: 0) {
            TopBar(talker: talker)
                .frame(height: Self.barHeight)
                .padding(.horizontal, 8)
            Keys(talker: talker)
                .frame(height: KeyboardLayout.height)
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private static let barHeight: CGFloat = 56
}

/// Apart from the bar, so a change in one doesn't draw the other again.
private struct Keys: View {
    let talker: KeyboardTalker

    var body: some View {
        GeometryReader { page in
            KeyTouchArea(talker: talker,
                         layout: talker.letters ? .letters(width: page.size.width, globe: talker.showsGlobe) : .symbols(width: page.size.width, globe: talker.showsGlobe),
                         shift: talker.keys.shift)
        }
        .transaction { $0.animation = nil }
    }
}

/// Apart from the mic beside it, as they change with every letter.
private struct Suggestions: View {
    let talker: KeyboardTalker

    var body: some View { SuggestionBar(talker: talker, suggestions: talker.suggestions).frame(height: 36) }
}

private struct TopBar: View {
    let talker: KeyboardTalker

    var body: some View {
        switch talker.state {
        case .listening:
            HStack(spacing: 12) {
                roundButton("xmark", colour: Color(.systemGray3), label: "Throw away") { talker.cancel() }
                if talker.isCommand {
                    Label("Say what to do", systemImage: "sparkles")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.tint)
                        .fixedSize()
                }
                Bars(levels: talker.levels.levels)
                roundButton("checkmark", colour: .accentColor, label: "Finish") { talker.talk() }
            }
        case .writing:
            HStack(spacing: 10) {
                ProgressView()
                Text(talker.note ?? (talker.isCommand ? "Thinking" : writingLine)).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                Spacer()
            }
            .padding(.leading, 6)
        default:
            if talker.isTyping, talker.note == nil { typingBar } else { readyBar }
        }
    }

    /// While typing on the keys: up to three words, and the mic.
    private var typingBar: some View {
        HStack(spacing: 8) {
            Suggestions(talker: talker)
            .frame(maxWidth: .infinity)
            if talker.state != .needsFullAccess { micButton }
        }
        .transaction { $0.animation = nil }
    }

    private var readyBar: some View {
        HStack(spacing: 10) {
            if talker.state != .needsFullAccess {
                Button { talker.casual.toggle() } label: {
                    Text(talker.casual ? "aa" : "Aa")
                        .font(.subheadline.weight(.semibold))
                        .frame(width: 40, height: 32)
                        .background(talker.casual ? Color.accentColor.opacity(0.2) : Color(.systemGray4).opacity(0.6), in: .capsule)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(talker.casual ? "Casual style on" : "Casual style off")
            }
            Text(talker.note ?? statusLine)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
            if talker.canUndo, talker.letters {
                barButton("arrow.uturn.backward", label: "Undo the last dictation") { talker.undo() }
            }
            if KeyboardLink.canTurnOff(in: talker.appState) {
                barButton("mic.slash", label: "Turn the microphone off") { talker.turnMicOff() }
            }
            if talker.showsCommand {
                Button { talker.command() } label: {
                    Image(systemName: "sparkles")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.tint)
                        .frame(width: 40, height: 40)
                        .background(Color.accentColor.opacity(0.15), in: .circle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Command Mode: say what to do with the selected text")
            }
            if talker.state != .needsFullAccess { micButton }
        }
    }

    /// A small grey button in the bar.
    private func barButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
                .frame(width: 36, height: 36)
                .background(Color(.systemGray4).opacity(0.6), in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private var statusLine: String {
        switch talker.state {
        case .needsFullAccess: "Vesper needs Full Access: open the Vesper app and follow Setting up."
        case .needsApp where talker.earIsGettingReady: "Getting ready to listen here. Keep this keyboard open for a few minutes, just this once."
        case .needsApp: "Tap the mic to turn Vesper on"
        case .ready(nil): "Tap the mic to talk"
        case .ready(_?): "The speech model is getting ready. Open Vesper and keep it on screen until it says Ready."
        case .listening, .writing: ""
        }
    }

    private var writingLine: String {
        if case .writing(_?) = talker.state { return "Writing once the speech model is ready. Open Vesper and keep it on screen." }
        return "Writing"
    }

    private var micButton: some View {
        Button { talker.talk() } label: {
            HStack(spacing: 6) {
                Image(systemName: "mic.fill")
                if talker.state == .needsApp { Text("Start").font(.subheadline.weight(.semibold)) }
            }
            .font(.title3.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .frame(height: 40)
            .background(Color.accentColor, in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(talker.state == .needsApp ? "Turn Vesper on" : "Talk")
    }

    private func roundButton(_ symbol: String, colour: Color, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.headline.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(colour, in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// The moving bars while listening, like the pill on the Mac.
private struct Bars: View {
    let levels: [Float]

    var body: some View {
        HStack(spacing: 3) {
            ForEach(Array(levels.enumerated()), id: \.offset) { _, level in
                Capsule()
                    .fill(Color.red)
                    .frame(width: 4, height: 4 + CGFloat(level) * 30)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(.easeOut(duration: 0.1), value: levels)
        .accessibilityLabel("Listening")
    }
}
