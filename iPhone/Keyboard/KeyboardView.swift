import SwiftUI
import VesperCore

/// The keyboard's look (SPEC.md 9.2): the iPhone's own, as near as it can be, with a round mic in
/// the bar. While you talk, bars that move with your voice.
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
                        TopBar(talker: talker, micSize: KeyboardLayout.micSize(width: whole.size.width))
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

/// Below the bar: the keys, emoji, or what holding the mic shows. Apart from the bar, so a change
/// in one doesn't draw the other again.
private struct Page: View {
    let talker: KeyboardTalker
    let width: CGFloat

    var body: some View {
        Group {
            if talker.showsMore {
                MorePanel(talker: talker, isWide: KeyboardLayout.isWide(width))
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
    let micSize: CGFloat

    var body: some View {
        HStack(spacing: 6) {
            if case .writing(_?) = talker.state {
                HStack(spacing: 10) {
                    ProgressView()
                    line(talker.note ?? "Got it. Open Vesper to finish warming up and it\u{2019}ll type")
                }
                .padding(.leading, 6)
            } else {
                middle.frame(maxWidth: .infinity)
                if talker.state != .needsFullAccess { Mic(talker: talker, size: micSize) }
            }
        }
        .transaction { $0.animation = nil }
    }

    @ViewBuilder private var middle: some View {
        if let question = talker.question {
            QuestionBar(talker: talker, question: question.question)
        } else if let note = talker.note {
            line(note)
        } else if talker.showsMore {
            back
        } else if let offer = talker.offer {
            OfferBar(talker: talker, offer: offer)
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

    private var back: some View {
        Button { talker.toggleMore() } label: {
            Label("Back to the keys", systemImage: "keyboard")
                .font(.system(size: 16, weight: .medium))
                .padding(.horizontal, 10)
                .frame(maxHeight: .infinity)
                .contentShape(.rect)
        }
        .buttonStyle(Press())
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Text is selected: change it with your voice (SPEC.md 9.7).
    private var command: some View {
        Button { talker.command() } label: {
            Label("Change it with your voice", systemImage: "sparkles")
                .font(.system(size: 16))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Command Mode: change the selected text with your voice")
    }

    /// What someone needs to know before they type.
    private var status: String? {
        switch talker.state {
        case .needsFullAccess: "Turn on Full Access to talk. Open Vesper to see how"
        case .needsApp where talker.earWaitsForApp: "Not ready to listen here yet. Leave the Vesper app open for a few minutes, then come back."
        case .needsApp where talker.earIsGettingReady: "Getting ready to listen here. Keep this keyboard open for a few minutes, just this once."
        case .ready(_?): "Warming up. Keep Vesper open for a minute"
        case .needsApp where !hasWords: "Tap the mic to start"
        case .ready(nil) where !hasWords: "Tap the mic to talk. Hold it for more."
        case .needsApp, .ready, .listening, .writing: nil
        }
    }

    private var hasWords: Bool { !talker.suggestions.isEmpty || talker.canUndo || talker.canCommandSelection }
}

/// Tapped to talk, and held for the few things used too rarely for a button of their own.
private struct Mic: View {
    let talker: KeyboardTalker
    let size: CGFloat
    @State private var isPressed = false

    var body: some View {
        Image(systemName: "mic.fill")
            .font(.system(size: size * 0.46, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Dusk.button, in: .circle)
            .contentShape(.circle)
            .opacity(isPressed ? 0.7 : 1)
            .onTapGesture { talker.talk() }
            .onLongPressGesture(minimumDuration: 0.4) { talker.toggleMore() } onPressingChanged: { isPressed = $0 }
            .accessibilityElement()
            .accessibilityLabel(talker.state == .needsApp ? "Start" : "Talk")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { talker.talk() }
            .accessibilityAction(named: "More") { talker.toggleMore() }
    }
}

/// A little fainter while it's pressed.
struct Press: ButtonStyle {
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

/// A word that was put right (SPEC.md 4.2): learnt, with a way to take that back, or a question.
private struct OfferBar: View {
    let talker: KeyboardTalker
    let offer: KeyboardTalker.Offer

    var body: some View {
        HStack(spacing: 6) {
            Text(offer.isLearnt ? "Learnt \u{201C}\(word)\u{201D}" : "Add \u{201C}\(word)\u{201D} to your dictionary?")
                .font(.system(size: 15))
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 6)
            if offer.isLearnt {
                button("Undo", says: "Undo: don\u{2019}t learn \(word)", background: Color(KeyColours.key), colour: .primary) { talker.unlearn() }
            } else {
                button("Add", says: "Add \(word) to your dictionary", background: Dusk.coral, colour: Dusk.night) { talker.addOffer() }
            }
            Button { talker.dismissOffer() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 34, height: 40)
                    .contentShape(.rect)
            }
            .buttonStyle(Press())
            .accessibilityLabel(offer.isLearnt ? "Close" : "No")
        }
    }

    private var word: String { offer.entry.written }

    private func button(_ name: String, says: String, background: some ShapeStyle, colour: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(name)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(colour)
                .padding(.horizontal, 16)
                .frame(height: 36)
                .background(background, in: .capsule)
        }
        .buttonStyle(Press())
        .accessibilityLabel(says)
    }
}

/// A spoken edit (SPEC.md 4.13): nothing is typed until Yes (the change) or No (every word as
/// said). Any other key is a No.
private struct QuestionBar: View {
    let talker: KeyboardTalker
    let question: String

    var body: some View {
        HStack(spacing: 6) {
            Text(question)
                .font(.system(size: 15))
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 6)
                .accessibilityAddTraits(.isHeader)
            button("No", says: "No, type every word as said", background: Color(KeyColours.key), colour: .primary) { talker.answerEdit(false) }
            button("Yes", says: "Yes, make the change", background: Dusk.coral, colour: Dusk.night) { talker.answerEdit(true) }
        }
    }

    private func button(_ name: String, says: String, background: some ShapeStyle, colour: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(name)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(colour)
                .padding(.horizontal, 14)
                .frame(height: 36)
                .background(background, in: .capsule)
        }
        .buttonStyle(Press())
        .accessibilityLabel(says)
    }
}

// MARK: More

/// In place of the keys while you hold the mic's extras open: each says what it does.
private struct MorePanel: View {
    let talker: KeyboardTalker
    let isWide: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            let rows = isWide ? AnyLayout(HStackLayout(spacing: 7)) : AnyLayout(VStackLayout(spacing: 7))
            rows {
                if talker.showsCommand { row("Tell Vesper what to write", symbol: "sparkles") { talker.command() } }
                row("Type my last dictation", symbol: "arrow.clockwise") { talker.typeAgain() }
                if KeyboardLink.canTurnOff(in: talker.appState) { row("Turn off the mic", symbol: "mic.slash") { talker.turnMicOff() } }
            }
            Spacer(minLength: 0)
            Text("Tone")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .padding(.leading, 8)
            ToneRow(talker: talker)
        }
        .padding(.horizontal, 10)
        .padding(.top, 2)
        .padding(.bottom, 4)
    }

    private func row(_ name: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol).frame(width: 24)
                Text(name).lineLimit(1).minimumScaleFactor(0.7)
            }
            .font(.system(size: 16))
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: 42)
            .background(Color(KeyColours.key), in: .rect(cornerRadius: 12))
        }
        .buttonStyle(Press())
    }
}

/// The four tones by name (SPEC.md 4.7), each written the way it writes.
struct ToneRow: View {
    let talker: KeyboardTalker

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Tone.allCases, id: \.self) { tone in
                let chosen = tone == talker.tone
                Button { talker.pick(tone) } label: {
                    Text(tone.styledName)
                        .font(.system(size: 15, weight: chosen ? .semibold : .regular))
                        .foregroundStyle(chosen ? .primary : .secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(chosen ? Color(KeyColours.key) : .clear, in: .capsule)
                        .contentShape(.capsule)
                }
                .buttonStyle(Press())
                .accessibilityLabel("\(tone.name): \(tone.line)")
                .accessibilityAddTraits(chosen ? .isSelected : [])
            }
        }
    }
}
