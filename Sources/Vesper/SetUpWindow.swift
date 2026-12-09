import AppKit
import SwiftUI
import VesperCore

/// The set-up window (SPEC.md 7.5): opens by itself while something needs you, and from the
/// menu. Checks every second, as macOS doesn't say when a permission or setting changes.
@MainActor
final class SetUpWindow: NSObject, NSWindowDelegate {
    private let model: SetUpModel
    private let read: () -> SetUp
    private var window: NSWindow?
    private var timer: Timer?

    /// - read: how things stand now (the permissions, the Fn setting and the speech model).
    init(read: @escaping () -> SetUp, act: @escaping (SetUpStep, SetUpAction) -> Void) {
        self.read = read
        model = SetUpModel(state: read(), act: act)
        super.init()
    }

    var isOpen: Bool { window?.isVisible ?? false }

    func show() {
        refresh()
        if window == nil {
            let content = NSHostingController(rootView: SetUpView(model: model, close: { [weak self] in self?.window?.close() }))
            let window = NSWindow(contentViewController: content)
            window.title = "Set up Vesper"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.center()
            self.window = window
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
    }

    /// Straight away, after a step's button or a change Vesper knows about (the download's progress).
    func refresh() {
        model.state = read()
    }

    func windowWillClose(_ notification: Notification) {
        timer?.invalidate()
        timer = nil
        model.tryText = ""
    }

    /// A picture of the window in each state, for checking the layout without a screen:
    /// `Vesper --set-up-pictures folder`.
    static func pictures(in folder: URL) throws {
        let states: [(String, SetUp)] = [
            ("1-new-mac", SetUp(microphone: .notAsked, watchingKeys: false, fnKeyDoesNothing: false, model: .loading)),
            ("2-half-way", SetUp(microphone: .allowed, watchingKeys: false, fnKeyDoesNothing: false, model: .loading, askedForAccessibility: true)),
            ("3-input-monitoring", SetUp(microphone: .refused, watchingKeys: false, accessibilityAllowed: true, fnKeyDoesNothing: true, model: .ready)),
            ("4-download-failed", SetUp(microphone: .allowed, watchingKeys: true, fnKeyDoesNothing: true, model: .failed)),
            ("5-ready", SetUp(microphone: .allowed, watchingKeys: true, fnKeyDoesNothing: true, model: .ready)),
        ]
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for (name, state) in states {
            var state = state
            state.accessibilityName = SetUp.accessibilityName(macOS: ProcessInfo.processInfo.operatingSystemVersion.majorVersion)
            for (look, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
                let model = SetUpModel(state: state, act: { _, _ in })
                let view = NSHostingView(rootView: SetUpView(model: model, close: {})
                    .background(Color(nsColor: .windowBackgroundColor)))
                view.appearance = NSAppearance(named: appearance)
                view.frame.size = view.fittingSize
                let window = NSWindow(contentRect: view.frame, styleMask: [.titled], backing: .buffered, defer: false)
                window.contentView = view
                view.layoutSubtreeIfNeeded()
                guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { continue }
                view.cacheDisplay(in: view.bounds, to: bitmap)
                try bitmap.representation(using: .png, properties: [:])?.write(to: folder.appending(path: "\(name)-\(look).png"))
            }
        }
    }
}

@MainActor @Observable
final class SetUpModel {
    var state: SetUp
    var tryText = ""
    let act: (SetUpStep, SetUpAction) -> Void

    init(state: SetUp, act: @escaping (SetUpStep, SetUpAction) -> Void) {
        self.state = state
        self.act = act
    }
}

private struct SetUpView: View {
    let model: SetUpModel
    let close: () -> Void

    var body: some View {
        @Bindable var model = model
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Talk. Vesper types.").font(.title.weight(.semibold))
                Text(model.state.headline).foregroundStyle(.secondary)
            }
            VStack(alignment: .leading, spacing: 14) {
                ForEach(Array(SetUpStep.allCases.enumerated()), id: \.offset) { index, step in
                    StepRow(number: index + 1, step: step, state: model.state, act: model.act)
                }
            }
            if model.state.ready {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Try it").font(.headline)
                    Text("Click in the box, double-tap Fn, talk, then double-tap Fn again.")
                        .foregroundStyle(.secondary)
                    TextEditor(text: $model.tryText)
                        .font(.body)
                        .frame(height: 80)
                        .scrollContentBackground(.hidden)
                        .padding(6)
                        .background(Color(nsColor: .textBackgroundColor), in: .rect(cornerRadius: 6))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color(nsColor: .separatorColor)))
                }
            }
            HStack {
                Text("Vesper lives in the menu bar: look for the wave.").font(.footnote).foregroundStyle(.secondary)
                Spacer()
                Button(model.state.ready ? "Start talking" : "Not now", action: close)
                    .keyboardShortcut(model.state.ready ? .defaultAction : .cancelAction)
            }
        }
        .padding(24)
        .frame(width: 560)
    }
}

private struct StepRow: View {
    let number: Int
    let step: SetUpStep
    let state: SetUp
    let act: (SetUpStep, SetUpAction) -> Void

    var body: some View {
        let progress = state.state(of: step)
        HStack(alignment: .top, spacing: 12) {
            badge(progress).frame(width: 26)
            VStack(alignment: .leading, spacing: 3) {
                Text(state.title(of: step)).font(.headline)
                Text(state.detail(of: step)).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                if progress == .working {
                    ProgressView().progressViewStyle(.linear).frame(maxWidth: 220)
                }
            }
            Spacer(minLength: 8)
            if let title = state.buttonTitle(for: step) {
                Button(title) { act(step, state.action(for: step)) }
                    .buttonStyle(.borderedProminent)
                    .tint(state.next == step ? .accentColor : .secondary)
            }
        }
    }

    @ViewBuilder private func badge(_ progress: StepState) -> some View {
        switch progress {
        case .done:
            Image(systemName: "checkmark.circle.fill").font(.title2).foregroundStyle(.green)
        case .failed:
            Image(systemName: "exclamationmark.circle.fill").font(.title2).foregroundStyle(.orange)
        case .needsYou, .working:
            Text("\(number)")
                .font(.callout.weight(.semibold))
                .frame(width: 24, height: 24)
                .background(Color.secondary.opacity(0.2), in: .circle)
        }
    }
}
