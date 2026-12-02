import VesperCore
import SwiftUI

/// The keyboard's look, after Wispr Flow's (SPEC.md 9.2): a bar along the top
/// with the mic (or ✕, moving bars and ✓ while listening), and below it a
/// letters page like Apple's, or numbers and punctuation with "again".
struct KeyboardView: View {
    let talker: KeyboardTalker
    /// Resets by itself if the touch is cancelled (a banner, a swipe), so
    /// delete can never keep going on its own.
    @GestureState private var deleteHeld = false

    private let letterRows: [[String]] = [
        ["q", "w", "e", "r", "t", "y", "u", "i", "o", "p"],
        ["a", "s", "d", "f", "g", "h", "j", "k", "l"],
        ["z", "x", "c", "v", "b", "n", "m"],
    ]

    private let symbolRows: [[String]] = [
        ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"],
        ["-", "/", ":", ";", "(", ")", "£", "&", "@", "\""],
    ]

    var body: some View {
        VStack(spacing: 0) {
            topBar
                .frame(height: 56)
                .padding(.horizontal, 8)
            if talker.letters { lettersPage } else { symbolsPage }
        }
    }

    // MARK: The pages
    //
    // Keys have no gaps between them: each one's touch area reaches halfway into the gap
    // around it, so a tap between two keys goes to the nearer one, as on Apple's keyboard.

    /// Rows of 42 point keys with 10 points between them.
    private static let rowHeight: CGFloat = 52

    private var lettersPage: some View {
        GeometryReader { page in
            let key = page.size.width / 10
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    ForEach(letterRows[0], id: \.self) { letterKey($0).frame(width: key) }
                }
                HStack(spacing: 0) {
                    // Half a key in, with a and l reaching out to the edges.
                    ForEach(letterRows[1], id: \.self) { letter in
                        let edge = letter == "a" || letter == "l"
                        letterKey(letter, visible: edge ? key - 6 : nil, alignment: letter == "a" ? .trailing : .leading)
                            .frame(width: edge ? key * 1.5 : key)
                    }
                }
                HStack(spacing: 0) {
                    shiftKey(visible: key * 1.25).frame(width: key * 1.5)
                    ForEach(letterRows[2], id: \.self) { letterKey($0).frame(width: key) }
                    deleteKey(visible: key * 1.25, alignment: .trailing).frame(width: key * 1.5)
                }
                HStack(spacing: 0) {
                    pageKey("123", letters: false, label: "Numbers and punctuation").frame(width: 56)
                    globeKey
                    undoKey.frame(width: 50)
                    TouchKey(action: talker.space) { Text("space") }
                    TouchKey(action: { talker.type(".") }) { Text(".") }.frame(width: 46)
                    TouchKey(special: true, action: talker.newLine) { Text("return") }.frame(width: 90)
                }
            }
        }
        .frame(height: Self.rowHeight * 4)
    }

    private var symbolsPage: some View {
        VStack(spacing: 0) {
            ForEach(symbolRows, id: \.self) { row in
                HStack(spacing: 0) {
                    ForEach(row, id: \.self) { key in
                        TouchKey(action: { talker.type(key) }) { Text(key) }
                    }
                }
            }
            HStack(spacing: 0) {
                undoKey.frame(width: 58)
                ForEach([".", ",", "?", "!", "'"], id: \.self) { key in
                    TouchKey(action: { talker.type(key) }) { Text(key) }
                }
                deleteKey().frame(width: 58)
            }
            HStack(spacing: 0) {
                pageKey("ABC", letters: true, label: "Letters").frame(width: 56)
                globeKey
                TouchKey(special: true, action: talker.typeAgain) { Label("again", systemImage: "arrow.clockwise").font(.system(size: 15)) }
                    .frame(width: 86)
                    .accessibilityLabel("Type the last dictation again")
                TouchKey(action: talker.space) { Text("space") }
                TouchKey(special: true, action: talker.newLine) { Text("return") }.frame(width: 90)
            }
        }
        .frame(height: Self.rowHeight * 4)
    }

    private func letterKey(_ letter: String, visible: CGFloat? = nil, alignment: Alignment = .center) -> some View {
        TouchKey(visible: visible, alignment: alignment, action: { talker.typeLetter(letter) }) {
            Text(talker.keys.shift == .off ? letter : letter.uppercased())
        }
    }

    private func shiftKey(visible: CGFloat) -> some View {
        let shift = talker.keys.shift
        return TouchKey(special: shift == .off, visible: visible, alignment: .leading, action: talker.tapShift) {
            Image(systemName: shift == .off ? "shift" : shift == .once ? "shift.fill" : "capslock.fill")
        }
        .accessibilityLabel(shift == .locked ? "Caps lock on" : shift == .once ? "Shift on" : "Shift")
    }

    private var undoKey: some View {
        TouchKey(special: true, action: talker.undo) {
            Label("undo", systemImage: "arrow.uturn.backward").labelStyle(.iconOnly)
        }
        .accessibilityLabel("Undo the last dictation")
    }

    private func pageKey(_ title: String, letters: Bool, label: String) -> some View {
        TouchKey(special: true, action: { talker.showLetters(letters) }) { Text(title) }
            .accessibilityLabel(label)
    }

    @ViewBuilder private var globeKey: some View {
        if talker.showsGlobe {
            TouchKey(special: true, action: talker.nextKeyboard) { Image(systemName: "globe") }
                .frame(width: 50)
        }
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
                if KeyboardLink.canTurnOff(in: talker.state) {
                    Button { talker.turnMicOff() } label: {
                        Image(systemName: "mic.slash")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .frame(width: 36, height: 36)
                            .background(Color(.systemGray4).opacity(0.6), in: .circle)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Turn the microphone off")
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

    private func deleteKey(visible: CGFloat? = nil, alignment: Alignment = .center) -> some View {
        Image(systemName: "delete.left")
            .modifier(KeyLook(special: true, pressed: deleteHeld))
            .frame(width: visible)
            .frame(maxWidth: .infinity, alignment: alignment)
            .padding(.horizontal, 3)
            .padding(.vertical, 5)
            .contentShape(.rect)
            .gesture(DragGesture(minimumDistance: 0).updating($deleteHeld) { _, held, _ in held = true })
            .onChange(of: deleteHeld) { _, held in
                if held { talker.startDeleting() } else { talker.stopDeleting() }
            }
            .accessibilityLabel("Delete")
            .accessibilityAddTraits(.isButton)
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

/// A key that acts the moment it's touched, not when the finger lifts, so typing feels as
/// quick as Apple's keyboard. Its touch area takes in half the gap around it.
private struct TouchKey<Content: View>: View {
    var special = false
    /// How wide the key looks, when narrower than its touch area (a and l, shift, delete).
    var visible: CGFloat?
    var alignment: Alignment = .center
    let action: () -> Void
    @ViewBuilder var content: Content
    /// Resets by itself if the touch is cancelled, like delete's.
    @GestureState private var pressed = false

    var body: some View {
        content
            .modifier(KeyLook(special: special, pressed: pressed))
            .frame(width: visible)
            .frame(maxWidth: .infinity, alignment: alignment)
            .padding(.horizontal, 3)
            .padding(.vertical, 5)
            .contentShape(.rect)
            // Typed straight from the touch, once per touch, so quick double letters ("ll")
            // can't be merged into one by a redraw.
            .gesture(DragGesture(minimumDistance: 0).updating($pressed) { _, pressed, _ in
                if !pressed {
                    pressed = true
                    action()
                }
            })
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { action() }
    }
}

private struct KeyLook: ViewModifier {
    let special: Bool
    let pressed: Bool

    func body(content: Content) -> some View {
        content
            .font(.system(size: special ? 16 : 21))
            .foregroundStyle(.primary)
            .frame(maxWidth: .infinity, minHeight: 42)
            .background(background, in: .rect(cornerRadius: 6))
            .shadow(color: .black.opacity(0.3), radius: 0, y: 1)
            .contentShape(.rect)
    }

    private var background: Color {
        if pressed { return Color(.systemGray3) }
        return special ? Color(.systemGray4).opacity(0.9) : Color(.systemBackground).opacity(0.95)
    }
}
