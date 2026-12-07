import SwiftUI
import UIKit
import VesperCore

/// Takes every touch on the keys (SPEC.md 9.2), so a finger can slide between them and two can
/// type at once. The keys themselves, drawn underneath, only show what's pressed.
struct KeyTouchArea: UIViewRepresentable {
    let talker: KeyboardTalker
    let layout: KeyboardLayout

    func makeUIView(context: Context) -> KeyTouchView { KeyTouchView(talker: talker, layout: layout) }

    func updateUIView(_ view: KeyTouchView, context: Context) {
        view.layout = layout
        talker.placed(layout)
    }

    static func dismantleUIView(_ view: KeyTouchView, coordinator: ()) { view.letGo() }
}

final class KeyTouchView: UIView {
    private let talker: KeyboardTalker
    var layout: KeyboardLayout

    init(talker: KeyboardTalker, layout: KeyboardLayout) {
        self.talker = talker
        self.layout = layout
        super.init(frame: .zero)
        isMultipleTouchEnabled = true
        backgroundColor = .clear
        // VoiceOver reads and presses the keys underneath.
        isAccessibilityElement = false
        accessibilityElementsHidden = true
        talker.placed(layout)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    /// A touch keeps the same object from landing to lifting.
    private func id(_ touch: UITouch) -> Int { ObjectIdentifier(touch).hashValue }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        // Two fingers landing in the same instant come as a set: the earlier first.
        for touch in touches.sorted(by: { $0.timestamp < $1.timestamp }) {
            talker.touchBegan(id(touch), at: touch.location(in: self), on: layout)
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches { talker.touchMoved(id(touch), to: touch.location(in: self), on: layout) }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches.sorted(by: { $0.timestamp < $1.timestamp }) { talker.touchEnded(id(touch)) }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches { talker.touchCancelled(id(touch)) }
    }

    /// The keys are going away: no finger is on them any more.
    func letGo() { talker.letGoOfKeys() }
}
