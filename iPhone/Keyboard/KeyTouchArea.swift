import SwiftUI
import UIKit
import VesperCore

/// The keys (SPEC.md 9.2): drawn and touched in one UIKit view. Drawing them in SwiftUI meant
/// working out the whole keyboard again for each touch, which dropped frames (7 Dec 2026).
struct KeyTouchArea: UIViewRepresentable {
    let talker: KeyboardTalker
    let layout: KeyboardLayout
    let shift: LetterKeys.Shift

    func makeUIView(context: Context) -> KeysView { KeysView(talker: talker) }

    func updateUIView(_ view: KeysView, context: Context) {
        view.show(layout, shift: shift)
        talker.placed(layout)
    }

    static func dismantleUIView(_ view: KeysView, coordinator: ()) { view.letGo() }
}

/// Takes every touch, so a finger can slide between keys, swipe a word, and two can type at once.
final class KeysView: UIView {
    private let talker: KeyboardTalker
    private var layout: KeyboardLayout?
    private var shift: LetterKeys.Shift?
    /// Made once each, then kept for when the page comes back.
    private var faces: [KeyKind: KeyFace] = [:]
    private var pressed: Set<KeyKind> = []
    private var raised: KeyKind?
    private let popUp = KeyPopUp()
    private let trail = CAShapeLayer()
    private var hasTrail = false

    init(talker: KeyboardTalker) {
        self.talker = talker
        super.init(frame: .zero)
        isMultipleTouchEnabled = true
        backgroundColor = .clear
        // VoiceOver reads and presses the keys themselves.
        isAccessibilityElement = false
        trail.fillColor = nil
        trail.lineWidth = 7
        trail.lineCap = .round
        trail.lineJoin = .round
        trail.zPosition = 1
        trail.actions = ["path": NSNull(), "opacity": NSNull(), "strokeColor": NSNull()]
        layer.addSublayer(trail)
        popUp.layer.zPosition = 2
        popUp.alpha = 0
        addSubview(popUp)
        talker.keysView = self
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    // MARK: Drawing

    /// Where the keys go, and whether the letters are capitals.
    func show(_ layout: KeyboardLayout, shift: LetterKeys.Shift) {
        guard layout != self.layout || shift != self.shift else { return }
        UIView.performWithoutAnimation {
            if layout != self.layout {
                self.layout = layout
                for face in faces.values { face.isHidden = true }
                for key in layout.keys {
                    let face = faces[key.kind] ?? KeyFace(key.kind, act: { [weak talker] in talker?.act($0, at: nil) })
                    if face.superview == nil {
                        faces[key.kind] = face
                        insertSubview(face, belowSubview: popUp)
                    }
                    face.isHidden = false
                    face.frame = CGRect(x: key.face.minX, y: key.face.minY, width: max(key.face.width, 0), height: key.face.height)
                }
                accessibilityElements = layout.keys.compactMap { faces[$0.kind] }
            }
            self.shift = shift
            for face in faces.values { face.shift = shift }
            layoutIfNeeded()
        }
    }

    /// The keys being pressed, the one to show above the finger, and where a swipe has been.
    func show(pressed: Set<KeyKind>, raised: KeyKind?, trail points: [SwipePoint]) {
        if pressed != self.pressed {
            for kind in self.pressed.subtracting(pressed) { faces[kind]?.isPressed = false }
            for kind in pressed.subtracting(self.pressed) { faces[kind]?.isPressed = true }
            self.pressed = pressed
        }
        if raised != self.raised {
            self.raised = raised
            if let raised, let key = layout?.key(raised), let face = faces[raised] {
                popUp.show(face.letter, above: key.face, in: bounds.width)
            } else {
                popUp.hide(quickly: !points.isEmpty)
            }
        }
        if !points.isEmpty || hasTrail { draw(points) }
    }

    /// The last part of a swipe, in the accent colour; it fades when the finger lifts.
    private func draw(_ points: [SwipePoint]) {
        guard let end = points.last else {
            hasTrail = false
            let fade = CABasicAnimation(keyPath: "opacity")
            fade.fromValue = 1
            fade.toValue = 0
            fade.duration = 0.2
            trail.opacity = 0
            trail.add(fade, forKey: "fade")
            return
        }
        hasTrail = true
        trail.removeAnimation(forKey: "fade")
        trail.opacity = 1
        trail.strokeColor = tintColor.withAlphaComponent(0.55).cgColor
        let path = CGMutablePath()
        for (place, point) in points.reversed().prefix(while: { end.time - $0.time < 0.5 }).enumerated() {
            if place == 0 { path.move(to: point.place) } else { path.addLine(to: point.place) }
        }
        trail.path = path
    }

    // MARK: Touches

    /// Never the keys inside it.
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? { self.point(inside: point, with: event) ? self : nil }

    /// A touch keeps the same object from landing to lifting.
    private func id(_ touch: UITouch) -> Int { ObjectIdentifier(touch).hashValue }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let layout else { return }
        // Two fingers landing in the same instant come as a set: the earlier first.
        for touch in touches.sorted(by: { $0.timestamp < $1.timestamp }) {
            talker.touchBegan(id(touch), at: touch.location(in: self), time: touch.timestamp, on: layout)
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let layout else { return }
        for touch in touches { talker.touchMoved(id(touch), through: moves(touch, event), on: layout) }
    }

    /// All the places it has been since last time, not only the latest: swipes are quick.
    private func moves(_ touch: UITouch, _ event: UIEvent?) -> [SwipePoint] {
        (event?.coalescedTouches(for: touch) ?? [touch]).map { SwipePoint($0.location(in: self), at: $0.timestamp) }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches.sorted(by: { $0.timestamp < $1.timestamp }) {
            // A quick swipe's last letter can come only now.
            if hasTrail, let layout { talker.touchMoved(id(touch), through: moves(touch, event), on: layout) }
            talker.touchEnded(id(touch))
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches { talker.touchCancelled(id(touch)) }
    }

    /// The keys are going away: no finger is on them any more.
    func letGo() { talker.letGoOfKeys() }
}

/// One key.
private final class KeyFace: UIView {
    let kind: KeyKind
    private let act: (KeyKind) -> Void
    private let label = UILabel()
    private let symbol = UIImageView()

    var shift = LetterKeys.Shift.off { didSet { if shift != oldValue { update() } } }

    /// Shows at once; fades a little as the finger lifts, so a quick tap can still be seen.
    var isPressed = false {
        didSet {
            guard isPressed != oldValue else { return }
            if isPressed {
                layer.removeAllAnimations()
                backgroundColor = colour
            } else {
                UIView.animate(withDuration: 0.12, delay: 0, options: [.allowUserInteraction, .beginFromCurrentState]) { self.backgroundColor = self.colour }
            }
        }
    }

    init(_ kind: KeyKind, act: @escaping (KeyKind) -> Void) {
        self.kind = kind
        self.act = act
        super.init(frame: .zero)
        layer.cornerRadius = 6
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.3
        layer.shadowRadius = 0
        layer.shadowOffset = CGSize(width: 0, height: 1)
        label.textAlignment = .center
        label.textColor = .label
        symbol.tintColor = .label
        symbol.contentMode = .center
        addSubview(label)
        addSubview(symbol)
        isAccessibilityElement = true
        accessibilityTraits = .keyboardKey
        update()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    override func layoutSubviews() {
        super.layoutSubviews()
        label.frame = bounds
        symbol.frame = bounds
        layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: 6).cgPath
    }

    override func accessibilityActivate() -> Bool {
        act(kind)
        return true
    }

    /// Letters, marks and space look like paper; the rest are darker.
    private var isSpecial: Bool {
        switch kind {
        case .letter, .character, .space: false
        case .shift: shift == .off
        default: true
        }
    }

    private var colour: UIColor {
        if isPressed { return .systemGray3 }
        return isSpecial ? .systemGray4.withAlphaComponent(0.9) : .systemBackground.withAlphaComponent(0.95)
    }

    /// The letter or mark, as it's shown above the finger.
    var letter: String { label.text ?? "" }

    private func update() {
        backgroundColor = colour
        let size: CGFloat = isSpecial ? 16 : 21
        switch kind {
        case .letter(let letter): show(shift == .off ? letter : letter.uppercased(), size)
        case .character(let mark): show(mark, size)
        case .shift:
            let name = shift == .off ? "shift" : shift == .once ? "shift.fill" : "capslock.fill"
            show(symbol: name, size, as: shift == .locked ? "Caps lock on" : shift == .once ? "Shift on" : "Shift")
        case .delete: show(symbol: "delete.left", size, as: "Delete")
        case .space: show("space", 16)
        case .newLine: show("return", size)
        case .globe: show(symbol: "globe", size, as: "Next keyboard")
        case .undo: show(symbol: "arrow.uturn.backward", size, as: "Undo the last dictation")
        case .again:
            let text = NSMutableAttributedString()
            if let image = UIImage(systemName: "arrow.clockwise", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15))?.withTintColor(.label) {
                text.append(NSAttributedString(attachment: NSTextAttachment(image: image)))
            }
            text.append(NSAttributedString(string: " again", attributes: [.font: UIFont.systemFont(ofSize: 15), .foregroundColor: UIColor.label]))
            label.attributedText = text
            accessibilityLabel = "Type the last dictation again"
        case .page(let letters):
            show(letters ? "ABC" : "123", size)
            accessibilityLabel = letters ? "Letters" : "Numbers and punctuation"
        }
    }

    private func show(_ text: String, _ size: CGFloat) {
        label.font = .systemFont(ofSize: size)
        label.text = text
        accessibilityLabel = text
    }

    private func show(symbol name: String, _ size: CGFloat, as spoken: String) {
        symbol.image = UIImage(systemName: name, withConfiguration: UIImage.SymbolConfiguration(pointSize: size))
        accessibilityLabel = spoken
    }
}

/// The letter being pressed, above the finger that covers it.
private final class KeyPopUp: UIView {
    private let label = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = .tertiarySystemBackground
        layer.cornerRadius = 10
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.3
        layer.shadowRadius = 4
        layer.shadowOffset = CGSize(width: 0, height: 1)
        label.font = .systemFont(ofSize: 32)
        label.textColor = .label
        label.textAlignment = .center
        addSubview(label)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    func show(_ letter: String, above key: CGRect, in width: CGFloat) {
        let wide = key.width + 22
        let x = min(max(key.midX, wide / 2 + 2), width - wide / 2 - 2)
        UIView.performWithoutAnimation {
            layer.removeAllAnimations()
            alpha = 1
            label.text = letter
            frame = CGRect(x: x - wide / 2, y: key.minY - 54, width: wide, height: 50)
            label.frame = bounds
            layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: 10).cgPath
        }
    }

    /// It stays a moment after a quick tap, so it doesn't flicker.
    func hide(quickly: Bool) {
        UIView.animate(withDuration: 0.06, delay: quickly ? 0 : 0.05, options: [.allowUserInteraction]) { self.alpha = 0 }
    }
}
