import AppKit
import ApplicationServices
import VesperCore
import Synchronization

/// Puts text where the cursor is: copies it, presses Command-V for you, then
/// puts back whatever was on the clipboard before.
@MainActor
enum Paster {
    /// Tells clipboard managers (Raycast, Maccy) not to keep what Vesper pastes.
    private static let transient = NSPasteboard.PasteboardType("org.nspasteboard.TransientType")
    /// The text last pasted, as a promise: it knows when an app took it.
    private static var offer: PasteOffer?
    /// The clipboard from before the last paste, while that paste is waiting to put it back.
    private static var pending: (saved: [NSPasteboardItem], change: Int)?

    /// Returns false when Vesper isn't allowed to press keys (no Accessibility):
    /// the text is then left on the clipboard for the user to paste.
    static func paste(_ text: String) -> Bool {
        let saved = snapshot()
        guard let ourChange = pasteLeavingClipboard(text) else { return false }
        restore(saved, after: ourChange)
        return true
    }

    /// Pastes without putting the clipboard back: for Type as I speak, which
    /// may paste more than once and puts it back once at the end. Returns the
    /// clipboard's change count, or nil without Accessibility.
    static func pasteLeavingClipboard(_ text: String) -> Int? {
        let board = NSPasteboard.general
        // This Mac only: Universal Clipboard doesn't send what's dictated to the iPhone and iPad.
        board.prepareForNewContents(with: .currentHostOnly)
        guard AXIsProcessTrusted() else {
            // Left for the user to paste, perhaps after Vesper has quit, so the text itself.
            leave(text)
            return nil
        }
        // A promise: macOS asks Vesper for the text when an app pastes, so Vesper
        // knows when it has been taken (SPEC.md 4.4).
        let offer = PasteOffer(text)
        let item = NSPasteboardItem()
        item.setDataProvider(offer, forTypes: [.string])
        item.setString("", forType: transient)
        board.writeObjects([item])
        self.offer = offer
        pressCommandV()
        return board.changeCount
    }

    /// Puts back what was on the clipboard once the app has taken the pasted text
    /// (ClipboardTiming), unless something new was copied in the meantime.
    static func restore(_ saved: [NSPasteboardItem], after ourChange: Int) {
        let offer = self.offer
        pending = (saved, ourChange)
        Task { @MainActor in
            defer { if pending?.change == ourChange { pending = nil } }
            while NSPasteboard.general.changeCount == ourChange {
                let waited = offer.map { ProcessInfo.processInfo.systemUptime - $0.made } ?? .infinity
                if waited >= ClipboardTiming.restoreAfter(taken: offer?.takenAfter) {
                    restore(saved)
                    return
                }
                try? await Task.sleep(for: .milliseconds(50))
            }
        }
    }

    /// Copies text the user asked for (a recent dictation from the menu), like any copy.
    static func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    /// Leaves a dictation on the clipboard when it couldn't be pasted, for the user to paste:
    /// on this Mac only, so Universal Clipboard doesn't send it to the iPhone and iPad, and
    /// marked so clipboard history apps don't keep it, as with a paste.
    static func leave(_ text: String) {
        let board = NSPasteboard.general
        board.prepareForNewContents(with: .currentHostOnly)
        board.setString(text, forType: .string)
        board.setString("", forType: transient)
    }

    /// What's on the clipboard now, to put back later with `restore`.
    /// What's on the clipboard, to put back later. While an earlier paste is still waiting to
    /// put the clipboard back, what's there is Vesper's own text, so it's what that paste saved.
    static func snapshot() -> [NSPasteboardItem] {
        if let pending, NSPasteboard.general.changeCount == pending.change { return copies(of: pending.saved) }
        return copies(of: NSPasteboard.general.pasteboardItems ?? [])
    }

    /// When Vesper quits: puts the old clipboard back now, rather than leave a promise
    /// that no one can keep once Vesper has gone.
    static func putBackNow() {
        guard let pending, NSPasteboard.general.changeCount == pending.change else { return }
        self.pending = nil
        restore(pending.saved)
    }

    /// A copied password isn't put back: the clipboard is left empty (ClipboardRestore).
    static func restore(_ items: [NSPasteboardItem]) {
        let board = NSPasteboard.general
        board.clearContents()
        guard ClipboardRestore.putsBack(items.map { $0.types.map(\.rawValue) }) else { return }
        if !items.isEmpty { board.writeObjects(items) }
    }

    /// Marks Vesper's own key presses, so its keyboard watch lets them straight through.
    nonisolated static let ownKeyTag: Int64 = 0x4D75726D  // "Murm"

    static func pressKey(_ key: CGKeyCode, flags: CGEventFlags) {
        let source = CGEventSource(stateID: .combinedSessionState)
        let down = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: true)
        let up = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: false)
        for event in [down, up] {
            event?.flags = flags
            event?.setIntegerValueField(.eventSourceUserData, value: ownKeyTag)
            event?.post(tap: .cghidEventTap)
        }
    }

    /// Type as I speak: types text with key presses rather than the clipboard,
    /// a few characters per key press, as macOS allows.
    static func type(_ text: String) {
        // Whole characters per key press, so an emoji or accent is never split in two.
        var chunks: [[UInt16]] = []
        var chunk: [UInt16] = []
        for character in text {
            let units = Array(String(character).utf16)
            if !chunk.isEmpty, chunk.count + units.count > 16 {
                chunks.append(chunk)
                chunk = []
            }
            chunk += units
        }
        if !chunk.isEmpty { chunks.append(chunk) }

        let source = CGEventSource(stateID: .combinedSessionState)
        for chunk in chunks {
            for down in [true, false] {
                let event = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: down)
                event?.flags = []
                chunk.withUnsafeBufferPointer { event?.keyboardSetUnicodeString(stringLength: $0.count, unicodeString: $0.baseAddress) }
                event?.setIntegerValueField(.eventSourceUserData, value: ownKeyTag)
                event?.post(tap: .cghidEventTap)
            }
        }
    }

    static func deleteBackward(_ count: Int) {
        for _ in 0..<count { pressKey(51, flags: []) }  // Delete
    }

    /// Fn and Delete deletes forwards, so deleting waits while Fn is held.
    static var fnHeld: Bool { CGEventSource.flagsState(.combinedSessionState).contains(.maskSecondaryFn) }

    /// Waits (up to a second) until Control, Command, Option and Fn are let go,
    /// so a key Vesper presses isn't mixed with ones still held down.
    static func waitForKeysUp() async {
        let held: CGEventFlags = [.maskControl, .maskCommand, .maskAlternate, .maskSecondaryFn]
        for _ in 0..<20 where !CGEventSource.flagsState(.combinedSessionState).intersection(held).isEmpty {
            try? await Task.sleep(for: .milliseconds(50))
        }
    }

    /// New items, as one item can only go on the clipboard once.
    private static func copies(of items: [NSPasteboardItem]) -> [NSPasteboardItem] {
        items.map { item in
            let copy = NSPasteboardItem()
            for type in item.types {
                if let data = item.data(forType: type) { copy.setData(data, forType: type) }
            }
            return copy
        }
    }

    /// For "press enter" at the end of a dictation: Return, a moment after the paste lands.
    static func pressReturn(after delay: Duration = .milliseconds(150)) {
        guard AXIsProcessTrusted() else { return }
        Task { @MainActor in
            try? await Task.sleep(for: delay)
            pressKey(36, flags: [])  // Return
        }
    }

    private static func pressCommandV() {
        pressKey(9, flags: .maskCommand)
    }
}

/// The pasted text, handed over only when an app asks for it, so Vesper knows when it
/// was taken. macOS asks on the main thread, while the app is pasting.
final class PasteOffer: NSObject, NSPasteboardItemDataProvider, Sendable {
    let text: String
    /// When it went on the clipboard, in seconds since the Mac started.
    let made = ProcessInfo.processInfo.systemUptime
    private let taken = Mutex<Double?>(nil)

    init(_ text: String) { self.text = text }

    /// How many seconds after the paste an app took the text, or nil if nothing has yet.
    var takenAfter: Double? { taken.withLock { $0 } }

    func pasteboard(_ pasteboard: NSPasteboard?, item: NSPasteboardItem, provideDataForType type: NSPasteboard.PasteboardType) {
        let now = ProcessInfo.processInfo.systemUptime
        taken.withLock { if $0 == nil { $0 = now - made } }
        item.setString(text, forType: type)
    }
}
