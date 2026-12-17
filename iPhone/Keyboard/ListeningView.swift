import SwiftUI
import UIKit
import VesperCore

/// In place of the keys while you talk (SPEC.md 9.2): the Whisper button, bars that move with your
/// voice, the last few words heard, the tone, and what Vesper's doing, small at the bottom.
/// Straight on the keyboard's own background, so it looks part of it.
struct ListeningView: View {
    let talker: KeyboardTalker
    let isWriting: Bool

    /// The round buttons and the Whisper button, then the rows below the bars.
    private static let top: CGFloat = 56, words: CGFloat = 44, tones: CGFloat = 42, foot: CGFloat = 30

    private var screen: Listening.Screen { isWriting ? .writing : .listening }

    var body: some View {
        GeometryReader { whole in
            ZStack(alignment: .top) {
                // Below the Whisper button, which would hide their tops.
                VoiceBarsView(sound: { talker.sound() }, isWriting: isWriting, hushed: talker.whisperOn && !isWriting, report: { talker.noteBars($0) })
                    .frame(maxWidth: 440)
                    .frame(height: max(40, whole.size.height - Self.top - Self.words - Self.tones - Self.foot))
                    .padding(.top, Self.top)
                VStack(spacing: 0) {
                    HStack(spacing: 12) {
                        button("xmark", label: "Throw away", colour: .primary, background: Color(KeyColours.key)) { talker.cancel() }
                        Top(talker: talker, screen: screen)
                            .frame(maxWidth: .infinity)
                        button("checkmark", label: "Finish", colour: Dusk.night, background: Dusk.coral) { talker.talk() }
                    }
                    .frame(height: Self.top)
                    Spacer(minLength: 0)
                    Words(talker: talker, isWriting: isWriting)
                        .frame(height: Self.words)
                    Group {
                        // Not for Command Mode's answers, which are as they're asked for.
                        if !isWriting, !talker.isCommand { ToneRow(talker: talker) } else { Spacer() }
                    }
                    .frame(height: Self.tones)
                    ZStack {
                        HStack {
                            if talker.showsGlobe { globe }
                            Spacer()
                        }
                        Status(text: Listening.status(screen, command: talker.isCommand))
                    }
                    .frame(height: Self.foot)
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
                .frame(width: 44, height: Self.foot)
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

/// Between ✕ and ✓: the Whisper button while you dictate; Command Mode's prompt, or a message,
/// in its place (SPEC.md 9.2).
private struct Top: View {
    let talker: KeyboardTalker
    let screen: Listening.Screen

    var body: some View {
        switch Listening.top(screen, command: talker.isCommand, note: talker.note) {
        case .whisper:
            WhisperPill(talker: talker)
        case .command:
            HStack(spacing: 6) {
                Image(systemName: "sparkles")
                Text(Listening.commandPrompt)
            }
            .font(.system(size: 17, weight: .semibold))
        case .note(let note):
            Text(note)
                .font(.system(size: 17, weight: .semibold))
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .multilineTextAlignment(.center)
        case .nothing:
            Color.clear
        }
    }
}

/// Whisper (SPEC.md 3.4), like a switch in Control Centre: white when off, filled with dusk when on,
/// until the mic goes off. "Heard you whisper" under it for 2 seconds when Vesper turned it on.
private struct WhisperPill: View {
    let talker: KeyboardTalker
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let on = talker.whisperOn, dark = scheme == .dark
        VStack(spacing: 3) {
            Button { talker.tapWhisper() } label: {
                HStack(spacing: 7) {
                    Image(systemName: "wind")
                        .foregroundStyle(on ? Self.onText(dark) : dark ? Self.lilac : Dusk.plum)
                    Text(on ? "Whispering" : "Whisper")
                        .foregroundStyle(on ? Self.onText(dark) : dark ? Self.offNight : Dusk.night)
                }
                .font(.system(size: 16, weight: .semibold))
                .lineLimit(1)
                .padding(.horizontal, 17)
                .frame(height: 38)
                .background {
                    if on {
                        Capsule()
                            .fill(dark ? Self.nightFill : Self.dayFill)
                            .shadow(color: dark ? .clear : Dusk.violet.opacity(0.35), radius: 7, y: 4)
                    } else {
                        Capsule()
                            .fill(Color(KeyColours.key))
                            .shadow(color: .black.opacity(dark ? 0 : 0.06), radius: 0, y: 1)
                    }
                }
                .contentShape(.capsule)
            }
            .buttonStyle(Press())
            .accessibilityLabel("Whisper")
            .accessibilityValue(on ? "On" : "Off")
            .accessibilityHint("Makes a whisper louder until the mic goes off")
            .accessibilityAddTraits(.isToggle)
            if talker.heardWhisper {
                Text("Heard you whisper")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(dark ? Dusk.peach : Dusk.plum)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.2), value: on)
        .animation(.easeOut(duration: 0.2), value: talker.heardWhisper)
    }

    private static let lilac = Color(red: 0xA9 / 255, green: 0x9B / 255, blue: 0xE8 / 255)
    private static let offNight = Color(red: 0xF2 / 255, green: 0xF2 / 255, blue: 0xF5 / 255)
    private static let dayFill = LinearGradient(
        stops: [.init(color: Dusk.violet, location: 0), .init(color: Dusk.plum, location: 0.6),
                .init(color: Color(red: 0x8A / 255, green: 0x5A / 255, blue: 0x8E / 255), location: 1)],
        startPoint: .topLeading, endPoint: .bottomTrailing)
    private static let nightFill = LinearGradient(
        colors: [Color(red: 0x7A / 255, green: 0x6C / 255, blue: 0xC8 / 255), lilac], startPoint: .topLeading, endPoint: .bottomTrailing)
    private static func onText(_ dark: Bool) -> Color { dark ? Dusk.night : .white }
}

/// What Vesper's doing, small at the bottom after a glowing dot (SPEC.md 9.2).
private struct Status: View {
    let text: String

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(Dusk.glow)
                .frame(width: 7, height: 7)
            Text(text)
        }
        .font(.system(size: 13, weight: .medium))
        .foregroundStyle(.secondary)
        .accessibilityElement(children: .combine)
    }
}

/// A row of bars in the colours of a sunset (SPEC.md 9.2): each sound lifts the middle and runs out to
/// both ends, and silence is a row of dots.
private struct VoiceBarsView: UIViewRepresentable {
    let sound: () -> SoundTail?
    let isWriting: Bool
    /// Whisper's on (SPEC.md 3.4): soft lilac in place of the sunset.
    let hushed: Bool
    let report: (String) -> Void

    func makeUIView(context: Context) -> VoiceBarsUIView { VoiceBarsUIView() }

    func updateUIView(_ view: VoiceBarsUIView, context: Context) {
        view.sound = sound
        view.isWriting = isWriting
        view.hushed = hushed
        view.still = context.environment.accessibilityReduceMotion
        view.report = report
    }
}

/// The bars, drawn by UIKit and moved by the screen's own clock. SwiftUI's timeline sometimes stayed
/// still in the keyboard, and the bars didn't show at all (9 Dec 2026), so the clock starts again
/// each time the keyboard is back on screen, and the dots are there from the first moment.
final class VoiceBarsUIView: UIView {
    var sound: () -> SoundTail? = { nil }
    var isWriting = false
    var hushed = false { didSet { if hushed != oldValue { paint(fading: !still) } } }
    var still = false
    /// One line for the keyboard's trace each time the bars go: how often they were drawn.
    var report: (String) -> Void = { _ in }

    private let colours = CAGradientLayer()
    private let shapes = CAShapeLayer()
    private var clock: CADisplayLink?
    private var player = VoicePlayer()
    private var tail = SoundTail()
    private let began = CACurrentMediaTime()
    private var drawn: VoiceBars.Drawn?

    private static let night = [UIColor(hex: 0xA99BE8), UIColor(hex: 0xF3C1C0), UIColor(hex: 0xE9846B)]
    private static let day = [UIColor(hex: 0x4A3C7A), UIColor(hex: 0xB5607A), UIColor(hex: 0xE9846B)]
    private static let hushedNight = [UIColor(hex: 0x8E80D0), UIColor(hex: 0xC99AB8)]
    private static let hushedDay = [UIColor(hex: 0xA99BE8), UIColor(hex: 0xD7A9C6)]
    private static let tallest: CGFloat = 71

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        isAccessibilityElement = false
        accessibilityElementsHidden = true
        colours.mask = shapes
        layer.addSublayer(colours)
        paint()
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: VoiceBarsUIView, _: UITraitCollection) in view.paint() }
        // The keyboard back after Vesper opened, or after the phone was locked.
        for name in [NSNotification.Name.NSExtensionHostWillEnterForeground, .NSExtensionHostDidBecomeActive] {
            NotificationCenter.default.addObserver(self, selector: #selector(back), name: name, object: nil)
        }
    }

    required init?(coder: NSCoder) { fatalError("not from a storyboard") }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        colours.frame = bounds
        shapes.frame = bounds
        let middle = bounds.height / 2, reach = min(Self.tallest, middle)
        let top = bounds.height > 0 ? (middle - reach) / bounds.height : 0
        colours.startPoint = CGPoint(x: 0.5, y: top)
        colours.endPoint = CGPoint(x: 0.5, y: 1 - top)
        CATransaction.commit()
        draw(at: CACurrentMediaTime())
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil { stop() } else { start() }
    }

    @objc private func back() {
        guard window != nil else { return }
        if clock == nil { start() }
        clock?.isPaused = false
        draw(at: CACurrentMediaTime())
    }

    private func start() {
        guard clock == nil else { return }
        let clock = CADisplayLink(target: Ticker(self), selector: #selector(Ticker.tick(_:)))
        clock.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
        clock.add(to: .main, forMode: .common)
        self.clock = clock
        if drawn == nil { drawn = VoiceBars.Drawn(at: CACurrentMediaTime()) }
        draw(at: CACurrentMediaTime())
    }

    private func stop() {
        clock?.invalidate()
        clock = nil
        if let drawn { report(drawn.line(at: CACurrentMediaTime())) }
        drawn = nil
    }

    fileprivate func tick() {
        draw(at: CACurrentMediaTime())
        drawn?.drew()
    }

    /// Whisper turning on or off fades from one to the other.
    private func paint(fading: Bool = false) {
        let dark = traitCollection.userInterfaceStyle == .dark
        CATransaction.begin()
        CATransaction.setDisableActions(!fading)
        CATransaction.setAnimationDuration(0.3)
        colours.colors = (hushed ? (dark ? Self.hushedNight : Self.hushedDay) : dark ? Self.night : Self.day).map(\.cgColor)
        CATransaction.commit()
    }

    private func draw(at now: CFTimeInterval) {
        let time = now - began
        let heights: [Double]
        if isWriting {
            heights = VoiceBars.ripple(at: time, still: still)
        } else {
            if let new = sound() { tail = new }
            player.play(tail, at: time)
            heights = VoiceBars.heights(still: still) { player.loudness($0) }
        }
        let path = CGMutablePath()
        for bar in VoiceBars.frames(heights, in: bounds.size, tallest: Self.tallest) {
            path.addRoundedRect(in: bar, cornerWidth: bar.width / 2, cornerHeight: bar.width / 2)
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        shapes.path = path
        CATransaction.commit()
    }
}

/// Holds the bars weakly, as the screen's clock keeps hold of whatever it calls, and stops the
/// clock if they've gone without saying so.
private final class Ticker: NSObject {
    private weak var bars: VoiceBarsUIView?
    init(_ bars: VoiceBarsUIView) { self.bars = bars }

    @MainActor @objc func tick(_ clock: CADisplayLink) {
        guard let bars else { return clock.invalidate() }
        bars.tick()
    }
}

private extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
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
                Text("Tap \u{2713} when you\u{2019}re done")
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
