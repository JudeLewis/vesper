import AppKit
import SwiftUI

/// Fix last dictation (SPEC.md 4.2): a small window with the last dictation's words, to put right.
/// What's learnt from it, and what goes back in the app, is decided in AppDelegate and FixLast.
@MainActor
final class FixWindow: NSObject, NSWindowDelegate {
    private var window: NSWindow?
    private var done: ((String?, Bool) -> Void)?
    /// You went to another window or app while it was open, so the cursor there may have moved.
    private var left = false

    var isOpen: Bool { window?.isVisible == true }

    /// `done` gets the words as put right, or nil if the window was cancelled or closed, and whether
    /// it stayed in front the whole time.
    func open(_ words: String, done: @escaping (String?, Bool) -> Void) {
        self.done = done
        left = false
        let view = FixView(text: words) { [weak self] fixed in self?.finish(fixed) }
        let window = NSWindow(contentViewController: NSHostingController(rootView: view))
        window.title = "Fix last dictation"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        self.window = window
        show()
    }

    func show() {
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }

    private func finish(_ fixed: String?) {
        guard let done else { return }
        self.done = nil
        window?.delegate = nil
        window?.close()
        window = nil
        done(fixed, !left)
    }

    func windowWillClose(_ notification: Notification) { finish(nil) }

    func windowDidResignKey(_ notification: Notification) { left = true }
}

private struct FixView: View {
    @State var text: String
    let done: (String?) -> Void
    @State private var selection: TextSelection?
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Put right any words Vesper got wrong").font(.headline)
            TextField("", text: $text, selection: $selection, axis: .vertical)
                .lineLimit(3...12)
                .textFieldStyle(.roundedBorder)
                .focused($focused)
                .accessibilityLabel("Your last dictation")
                .onSubmit { done(text) }
            Text("Vesper changes them where you dictated, and learns them for next time.")
                .font(.callout)
                .foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("Cancel") { done(nil) }.keyboardShortcut(.cancelAction)
                Button("Fix") { done(text) }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 480)
        .task {
            focused = true
            // Focus selects all of it, so one key would wipe it: the cursor goes to the end instead.
            try? await Task.sleep(for: .milliseconds(80))
            selection = TextSelection(insertionPoint: text.endIndex)
        }
    }
}
