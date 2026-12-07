import VesperCore
import SwiftUI

/// The keyboard's look, after Wispr Flow's (SPEC.md 9.2): a bar along the top
/// with the mic (or ✕, moving bars and ✓ while listening), and below it a
/// letters page like Apple's, or numbers and punctuation with "again".
struct KeyboardView: View {
    let talker: KeyboardTalker

    var body: some View {
        VStack(spacing: 0) {
            topBar
                .frame(height: Self.barHeight)
                .padding(.horizontal, 8)
            GeometryReader { page in
                keys(talker.letters ? .letters(width: page.size.width, globe: talker.showsGlobe) : .symbols(width: page.size.width, globe: talker.showsGlobe))
            }
            .frame(height: KeyboardLayout.height)
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private static let barHeight: CGFloat = 56

    // MARK: The keys
    //
    // Where each key is comes from KeyboardLayout. These only draw the keys and tell VoiceOver
    // about them; KeyTouchArea, over the top, takes the touches.

    private func keys(_ layout: KeyboardLayout) -> some View {
        let pressed = talker.pressed
        let raised = talker.raised.flatMap(layout.key)
        return ZStack(alignment: .topLeading) {
            ForEach(layout.keys) { key in
                face(key.kind)
                    .modifier(KeyLook(special: isSpecial(key.kind), pressed: pressed.contains(key.kind)))
                    .frame(width: max(key.face.width, 0), height: key.face.height)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(label(key.kind))
                    .accessibilityAddTraits(.isKeyboardKey)
                    .accessibilityAction { talker.act(key.kind, at: nil) }
                    // Last: from here on it's as big as the whole page, to VoiceOver too.
                    .position(x: key.face.midX, y: key.face.midY)
            }
            KeyTouchArea(talker: talker, layout: layout)
                .accessibilityHidden(true)
            if let raised { popUp(raised, width: layout.keyWidth * 10) }
        }
        .transaction { $0.animation = nil }
    }

    /// Letters, marks and space look like paper; the rest are darker.
    private func isSpecial(_ kind: KeyKind) -> Bool {
        switch kind {
        case .letter, .character, .space: false
        case .shift: talker.keys.shift == .off
        default: true
        }
    }

    @ViewBuilder private func face(_ kind: KeyKind) -> some View {
        switch kind {
        case .letter(let letter): Text(talker.keys.shift == .off ? letter : letter.uppercased())
        case .character(let mark): Text(mark)
        case .shift: Image(systemName: talker.keys.shift == .off ? "shift" : talker.keys.shift == .once ? "shift.fill" : "capslock.fill")
        case .delete: Image(systemName: "delete.left")
        case .space: Text("space").font(.system(size: 16))
        case .newLine: Text("return")
        case .globe: Image(systemName: "globe")
        case .undo: Image(systemName: "arrow.uturn.backward")
        case .again: Label("again", systemImage: "arrow.clockwise").font(.system(size: 15))
        case .page(let letters): Text(letters ? "ABC" : "123")
        }
    }

    private func label(_ kind: KeyKind) -> String {
        switch kind {
        case .letter(let letter): talker.keys.shift == .off ? letter : letter.uppercased()
        case .character(let mark): mark
        case .shift: talker.keys.shift == .locked ? "Caps lock on" : talker.keys.shift == .once ? "Shift on" : "Shift"
        case .delete: "Delete"
        case .space: "space"
        case .newLine: "return"
        case .globe: "Next keyboard"
        case .undo: "Undo the last dictation"
        case .again: "Type the last dictation again"
        case .page(let letters): letters ? "Letters" : "Numbers and punctuation"
        }
    }

    /// The letter being pressed, above the finger that covers it.
    private func popUp(_ key: KeyPlace, width: CGFloat) -> some View {
        let wide = key.face.width + 22
        let x = min(max(key.face.midX, wide / 2 + 2), width - wide / 2 - 2)
        return face(key.kind)
            .font(.system(size: 32))
            .foregroundStyle(.primary)
            .frame(width: wide, height: 50)
            .background(Color(.tertiarySystemBackground), in: .rect(cornerRadius: 10))
            .overlay { RoundedRectangle(cornerRadius: 10).stroke(Color(.systemGray3), lineWidth: 0.5) }
            .shadow(color: .black.opacity(0.25), radius: 4, y: 1)
            .position(x: x, y: key.face.minY - 29)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    // MARK: The top bar

    @ViewBuilder private var topBar: some View {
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
            HStack(spacing: 0) {
                ForEach(Array(talker.suggestions.enumerated()), id: \.element.id) { place, suggestion in
                    if place > 0 { Divider().frame(height: 22) }
                    Button { talker.pick(suggestion) } label: {
                        Text(suggestion.kind == .asTyped ? "\u{201C}\(suggestion.text)\u{201D}" : suggestion.text)
                            .font(.system(size: 16, weight: suggestion.kind == .correction ? .semibold : .regular))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .padding(.horizontal, 6)
                            .frame(maxWidth: .infinity, minHeight: 36)
                            .background(suggestion.kind == .correction ? Color(.systemBackground).opacity(0.95) : .clear, in: .rect(cornerRadius: 8))
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(suggestion.kind == .asTyped ? "Keep \(suggestion.text)" : suggestion.text)
                }
            }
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
            if KeyboardLink.canTurnOff(in: talker.state) {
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

private struct KeyLook: ViewModifier {
    let special: Bool
    let pressed: Bool

    func body(content: Content) -> some View {
        content
            .font(.system(size: special ? 16 : 21))
            .foregroundStyle(.primary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(background, in: .rect(cornerRadius: 6))
            .shadow(color: .black.opacity(0.3), radius: 0, y: 1)
    }

    private var background: Color {
        if pressed { return Color(.systemGray3) }
        return special ? Color(.systemGray4).opacity(0.9) : Color(.systemBackground).opacity(0.95)
    }
}
