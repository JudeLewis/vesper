import SwiftUI
import VesperCore

/// The keyboard's look (SPEC.md 9.2): the iPhone's own, as near as it can be, with a round mic in
/// the bar and the tone opposite it. While you talk, the night sky.
struct KeyboardView: View {
    let talker: KeyboardTalker
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let screen = Listening.screen(in: talker.state)
        GeometryReader { whole in
            ZStack {
                // One or the other: keys that are only hidden can still be found by VoiceOver.
                if let screen {
                    ListeningView(talker: talker, isWriting: screen == .writing)
                        // Out of the mic button, which the tick replaces.
                        .transition(reduceMotion ? .opacity : .scale(scale: 0.85, anchor: .topTrailing).combined(with: .opacity))
                } else {
                    VStack(spacing: 0) {
                        TopBar(talker: talker, isWide: KeyboardLayout.isWide(whole.size.width))
                            .frame(height: KeyboardLayout.barHeight(width: whole.size.width))
                            .padding(.horizontal, 8)
                        Page(talker: talker, width: whole.size.width)
                            .frame(height: KeyboardLayout.height(width: whole.size.width))
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .transition(.opacity)
                }
            }
            .animation(.easeOut(duration: 0.2), value: screen != nil)
        }
    }
}

/// Below the bar: the keys, emoji or the tones. Apart from the bar, so a change in one doesn't
/// draw the other again.
private struct Page: View {
    let talker: KeyboardTalker
    let width: CGFloat

    var body: some View {
        Group {
            if talker.showsTones {
                TonePanel(talker: talker, isWide: KeyboardLayout.isWide(width))
            } else if talker.page == .emoji {
                EmojiPage(talker: talker)
            } else {
                KeyTouchArea(talker: talker,
                             layout: KeyboardLayout(talker.page, width: width, globe: talker.showsGlobe, british: talker.british),
                             shift: talker.keys.shift, returnKey: talker.returnKey)
            }
        }
        .transaction { $0.animation = nil }
    }
}

// MARK: The bar

private struct TopBar: View {
    let talker: KeyboardTalker
    let isWide: Bool

    var body: some View {
        HStack(spacing: 6) {
            if case .writing(_?) = talker.state {
                HStack(spacing: 10) {
                    ProgressView()
                    line(talker.note ?? "Writing once the speech model is ready. Open Vesper and keep it on screen.")
                }
                .padding(.leading, 6)
            } else {
                if showsTone { ToneButton(talker: talker) }
                middle.frame(maxWidth: .infinity)
                if talker.state != .needsFullAccess { mic }
            }
        }
        .transaction { $0.animation = nil }
    }

    private var showsTone: Bool { talker.state != .needsFullAccess && (talker.showsTones || talker.offer == nil) }

    @ViewBuilder private var middle: some View {
        if let note = talker.note {
            line(note)
        } else if talker.showsTones {
            Text("Tone").font(.system(size: 16, weight: .semibold))
        } else if let offer = talker.offer {
            OfferBar(talker: talker, word: offer.written)
        } else if let status, !talker.hasTyped {
            line(status)
        } else if talker.canCommandSelection {
            command
        } else {
            Suggestions(talker: talker)
        }
    }

    private func line(_ text: String) -> some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .lineLimit(2)
            .minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
    }

    /// Text is selected: say what to do with it (SPEC.md 9.7).
    private var command: some View {
        Button { talker.command() } label: {
            Label("Say what to do with it", systemImage: "sparkles")
                .font(.system(size: 16))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Command Mode: say what to do with the selected text")
    }

    /// What someone needs to know before they type.
    private var status: String? {
        switch talker.state {
        case .needsFullAccess: "Vesper needs Full Access: open the Vesper app and follow Setting up."
        case .needsApp where talker.earIsGettingReady: "Getting ready to listen here. Keep this keyboard open for a few minutes, just this once."
        case .ready(_?): "The speech model is getting ready. Open Vesper and keep it on screen until it says Ready."
        case .needsApp where !hasWords: "Tap the mic to turn Vesper on"
        case .ready(nil) where !hasWords: "Tap the mic to talk"
        case .needsApp, .ready, .listening, .writing: nil
        }
    }

    private var hasWords: Bool { !talker.suggestions.isEmpty || talker.canUndo || talker.canCommandSelection }

    private var mic: some View {
        Button { talker.talk() } label: {
            Image(systemName: "mic.fill")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: size, height: size)
                .background(Dusk.button, in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(Press())
        .accessibilityLabel(talker.state == .needsApp ? "Turn Vesper on" : "Talk")
    }

    private var size: CGFloat { isWide ? 34 : 38 }
}

/// A little smaller while it's pressed.
private struct Press: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// Apart from the mic beside it, as they change with every letter.
private struct Suggestions: View {
    let talker: KeyboardTalker

    var body: some View {
        SuggestionBar(talker: talker, suggestions: talker.suggestions, canUndo: talker.canUndo).frame(height: SuggestionBar.height)
    }
}

/// "Add Siobhan to your dictionary?", after it was put right (SPEC.md 4.2).
private struct OfferBar: View {
    let talker: KeyboardTalker
    let word: String

    var body: some View {
        HStack(spacing: 6) {
            Text("Add \u{201C}\(word)\u{201D} to your dictionary?")
                .font(.system(size: 15))
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 6)
            Button { talker.addOffer() } label: {
                Text("Add")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Dusk.night)
                    .padding(.horizontal, 16)
                    .frame(height: 36)
                    .background(Dusk.coral, in: .capsule)
            }
            .buttonStyle(Press())
            .accessibilityLabel("Add \(word) to your dictionary")
            Button { talker.clearOffer() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 34, height: 40)
                    .contentShape(.rect)
            }
            .buttonStyle(Press())
            .accessibilityLabel("No")
        }
    }
}

// MARK: The tone (SPEC.md 4.7)

/// Its place in the sky: a star, a sunset, the moon or the sun.
private struct ToneButton: View {
    let talker: KeyboardTalker
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Button { talker.toggleTones() } label: {
            Image(systemName: talker.tone.symbol)
                .font(.system(size: 17))
                .foregroundStyle(scheme == .dark ? Dusk.peach : Dusk.plum)
                .frame(width: 34, height: 34)
                .background(Color(KeyColours.key), in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(Press())
        .accessibilityLabel("Tone: \(talker.tone.name)")
        .accessibilityHint(talker.showsTones ? "Back to the keys" : "Shows the tones")
    }
}

/// In place of the keys: the four tones, and the few things used too rarely for the bar.
private struct TonePanel: View {
    let talker: KeyboardTalker
    let isWide: Bool
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(spacing: 8) {
            ForEach(isWide ? [Tone.allCases] : [Array(Tone.allCases.prefix(2)), Array(Tone.allCases.suffix(2))], id: \.self) { row in
                HStack(spacing: 8) {
                    ForEach(row, id: \.self) { card($0) }
                }
            }
            HStack(spacing: 8) {
                if talker.showsCommand { small("Command", symbol: "sparkles", says: "Command Mode: say what to write") { talker.command() } }
                small("Last again", symbol: "arrow.clockwise", says: "Type the last dictation again") { talker.typeAgain() }
                if KeyboardLink.canTurnOff(in: talker.appState) { small("Mic off", symbol: "mic.slash", says: "Turn the microphone off") { talker.turnMicOff() } }
            }
            .frame(height: 36)
        }
        .padding(.horizontal, 8)
        .padding(.top, 2)
        .padding(.bottom, 5)
    }

    private func card(_ tone: Tone) -> some View {
        let chosen = tone == talker.tone
        return Button { talker.pick(tone) } label: {
            HStack(spacing: 10) {
                Image(systemName: tone.symbol)
                    .font(.system(size: 22))
                    .foregroundStyle(chosen || scheme == .dark ? Dusk.peach : Dusk.plum)
                    .frame(width: 30)
                VStack(alignment: .leading, spacing: 2) {
                    Text(tone.styledName).font(.system(size: 17, weight: .semibold))
                    Text(tone.shortSample).font(.system(size: 14)).opacity(0.8)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .foregroundStyle(chosen ? .white : .primary)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                if chosen { Dusk.sky } else { Color(KeyColours.key) }
            }
            .clipShape(.rect(cornerRadius: 16))
        }
        .buttonStyle(Press())
        .accessibilityLabel("\(tone.name): \(tone.line)")
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }

    private func small(_ name: String, symbol: String, says: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(name, systemImage: symbol)
                .font(.system(size: 14, weight: .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(KeyColours.key), in: .capsule)
        }
        .buttonStyle(Press())
        .accessibilityLabel(says)
    }
}
