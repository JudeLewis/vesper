import AppKit
import SwiftUI

/// The small black pill at the bottom of the screen: moving bars while
/// listening, dots while writing, a question, or a short message.
@MainActor
final class Pill {
    enum Mode: Equatable {
        case listening
        case working(String)
        /// A yes or no question (SPEC.md 4.13), and how many seconds it waits.
        case question(String, seconds: Double)
        case message(String)
    }

    @Observable
    @MainActor
    final class Model {
        var mode: Mode = .listening
        var levels: [Float] = Array(repeating: 0, count: Pill.barCount)
        /// Whisper mode's Automatic heard a whisper (SPEC.md 3.4).
        var whispering = false
    }

    static let barCount = 12

    private let model = Model()
    private let panel: NSPanel
    private var hideTask: Task<Void, Never>?

    init() {
        panel = NonActivatingPanel(
            contentRect: NSRect(x: 0, y: 0, width: 200, height: 44),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true)
        panel.isFloatingPanel = true
        panel.level = .statusBar
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.contentView = NSHostingView(rootView: PillView(model: model))
    }

    func show(_ mode: Mode) {
        hideTask?.cancel()
        model.mode = mode
        if mode == .listening {
            model.levels = Array(repeating: 0, count: Self.barCount)
            model.whispering = false
        }
        place()
        panel.orderFrontRegardless()
    }

    /// Shows a message, then hides after a few seconds.
    func flash(_ message: String, seconds: Double = 3) {
        show(.message(message))
        hideTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            self?.hide()
        }
    }

    func hide() {
        hideTask?.cancel()
        panel.orderOut(nil)
    }

    /// "Whispering" after the bars while listening, once Vesper hears a whisper.
    func whispering(_ on: Bool) {
        guard model.whispering != on, model.mode == .listening else { return }
        model.whispering = on
        place()
    }

    func push(level: Float) {
        model.levels.removeFirst()
        model.levels.append(level)
    }

    /// Bottom middle of the screen the user is working on.
    private func place() {
        guard let hosting = panel.contentView, let screen = NSScreen.main else { return }
        let size = hosting.fittingSize
        let area = screen.visibleFrame
        panel.setFrame(
            NSRect(x: area.midX - size.width / 2, y: area.minY + 28, width: size.width, height: size.height),
            display: true)
    }
}

/// A panel that never takes focus away from the app being typed into.
private final class NonActivatingPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

private struct PillView: View {
    let model: Pill.Model

    var body: some View {
        HStack(spacing: 8) {
            switch model.mode {
            case .listening:
                Circle().fill(.red).frame(width: 8, height: 8)
                HStack(spacing: 3) {
                    ForEach(Array(model.levels.enumerated()), id: \.offset) { _, level in
                        Capsule()
                            .fill(.white)
                            .frame(width: 3, height: 4 + CGFloat(level) * 18)
                    }
                }
                .frame(height: 22)
                .animation(.linear(duration: 0.08), value: model.levels)
                if model.whispering { Text("Whispering").foregroundStyle(.white.opacity(0.75)) }
            case .working(let text):
                ProgressView().controlSize(.small).tint(.white)
                Text(text).foregroundStyle(.white)
            case .question(let text, _):
                Text(text).foregroundStyle(.white).padding(.trailing, 4)
                KeyAnswer(key: "Fn", answer: "Yes")
                KeyAnswer(key: "Esc", answer: "No")
            case .message(let text):
                Text(text).foregroundStyle(.white)
            }
        }
        .font(.system(size: 13, weight: .medium))
        .padding(.horizontal, 14)
        .frame(height: 36)
        .background(Capsule().fill(.black.opacity(0.85)))
        .overlay(Capsule().strokeBorder(.white.opacity(0.15)))
        .overlay {
            if case .question(let text, let seconds) = model.mode { TimeLeft(seconds: seconds).id(text) }
        }
        .padding(4)
        .fixedSize()
    }
}

/// A key drawn as a key, and what it answers.
private struct KeyAnswer: View {
    let key: String
    let answer: String

    var body: some View {
        HStack(spacing: 5) {
            Text(key)
                .font(.system(size: 11, weight: .semibold))
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(RoundedRectangle(cornerRadius: 5).fill(.white.opacity(0.22)))
            Text(answer)
        }
        .foregroundStyle(.white)
    }
}

/// The pill's edge, running out as the time to answer does.
private struct TimeLeft: View {
    let seconds: Double
    @State private var left = 1.0

    var body: some View {
        Capsule().inset(by: 1).trim(from: 0, to: left)
            .stroke(.white.opacity(0.6), lineWidth: 1.5)
            .onAppear { withAnimation(.linear(duration: seconds)) { left = 0 } }
    }
}
