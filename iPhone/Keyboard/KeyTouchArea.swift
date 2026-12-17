import SwiftUI
import UIKit
import VesperCore

/// The keys (SPEC.md 9.2): drawn and touched in one UIKit view. Drawing them in SwiftUI meant
/// working out the whole keyboard again for each touch, which dropped frames (7 Dec 2026).
struct KeyTouchArea: UIViewRepresentable {
    let talker: KeyboardTalker
    let layout: KeyboardLayout
    let shift: LetterKeys.Shift
    let returnKey: UIReturnKeyType

    func makeUIView(context: Context) -> KeysView { KeysView(talker: talker) }

    func updateUIView(_ view: KeysView, context: Context) {
        view.show(layout, shift: shift, returnKey: returnKey)
        talker.placed(layout)
    }

    static func dismantleUIView(_ view: KeysView, coordinator: ()) { view.letGo() }
}

/// Takes every touch, so a finger can slide between keys, swipe a word, and two can type at once.
final class KeysView: UIView {
    private let talker: KeyboardTalker
    private var layout: KeyboardLayout?
    private var shift: LetterKeys.Shift?
    private var returnKey: UIReturnKeyType?
    /// Made once each, then kept for when the page comes back.
    private var faces: [KeyKind: KeyFace] = [:]
    private var pressed: Set<KeyKind> = []
    private var raised: KeyKind?
    /// Space is held and moving the cursor.
    private var blank = false
    private let popUp = KeyPopUp()
    private let trail = CAShapeLayer()
    private var hasTrail = false

    init(talker: KeyboardTalker) {
        self.talker = talker
        super.init(frame: .zero)
        isMultipleTouchEnabled = true
        // Not quite clear: where nothing is drawn, iOS passed touches by, so a tap between two keys typed
        // nothing (17 Dec 2026). Every touch goes to the nearest key, as on Apple's keyboard.
        backgroundColor = UIColor(white: 0.5, alpha: 0.012)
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

    /// Where the keys go, whether the letters are capitals, and what return does.
    func show(_ layout: KeyboardLayout, shift: LetterKeys.Shift, returnKey: UIReturnKeyType) {
        guard layout != self.layout || shift != self.shift || returnKey != self.returnKey else { return }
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
            self.returnKey = returnKey
            for face in faces.values {
                face.shift = shift
                face.returnKey = returnKey
            }
            layoutIfNeeded()
        }
    }

    /// The keys being pressed, the one to show above the finger, where a swipe has been, and
    /// whether the keys are blank while held space moves the cursor, as on Apple's keyboard.
    func show(pressed: Set<KeyKind>, raised: KeyKind?, trail points: [SwipePoint], blank: Bool) {
        if blank != self.blank {
            self.blank = blank
            for face in faces.values { face.isBlank = blank }
        }
        if pressed != self.pressed {
            for kind in self.pressed.subtracting(pressed) { faces[kind]?.isPressed = false }
            for kind in pressed.subtracting(self.pressed) { faces[kind]?.isPressed = true }
            self.pressed = pressed
        }
        if raised != self.raised {
            self.raised = raised
            if let raised, let key = layout?.key(raised), let face = faces[raised] {
                popUp.show(face.letter, above: key.face, in: bounds.width, room: KeyboardLayout.barHeight(width: bounds.width))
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
        if let all = event?.allTouches { talker.forgetLost(Set(all.map(id))) }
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
            if talker.isSwiping(id(touch)), let layout { talker.touchMoved(id(touch), through: moves(touch, event), on: layout) }
            talker.touchEnded(id(touch), at: touch.timestamp)
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches { talker.touchCancelled(id(touch)) }
    }

    /// The keys are going away: no finger is on them any more.
    func letGo() { talker.letGoOfKeys() }
}

/// The iPhone's own keyboard colours, measured on iOS 26: every key the same.
enum KeyColours {
    static let key = both(day: 0xFFFFFF, night: 0x3D3D3E)
    static let pressed = both(day: 0xD4D6DA, night: 0x5E5E60)
    static let popUp = both(day: 0xFFFFFF, night: 0x5B5B5D)
    static let divider = both(day: 0xD0D2D6, night: 0x48484A)

    private static func both(day: UInt32, night: UInt32) -> UIColor {
        UIColor { $0.userInterfaceStyle == .dark ? colour(night) : colour(day) }
    }

    private static func colour(_ hex: UInt32) -> UIColor {
        UIColor(red: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

/// One key.
private final class KeyFace: UIView {
    static let corner: CGFloat = 8.5

    let kind: KeyKind
    private let act: (KeyKind) -> Void
    private let label = UILabel()
    private let symbol = UIImageView()

    var shift = LetterKeys.Shift.off { didSet { if shift != oldValue { update() } } }
    var returnKey = UIReturnKeyType.default { didSet { if returnKey != oldValue, kind == .newLine { update() } } }

    /// No letter or symbol, while held space moves the cursor.
    var isBlank = false {
        didSet {
            guard isBlank != oldValue else { return }
            UIView.animate(withDuration: 0.15, delay: 0, options: [.allowUserInteraction, .beginFromCurrentState]) {
                self.label.alpha = self.isBlank ? 0 : 1
                self.symbol.alpha = self.isBlank ? 0 : 1
            }
        }
    }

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
        layer.cornerRadius = Self.corner
        layer.cornerCurve = .continuous
        label.textAlignment = .center
        label.textColor = .label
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
    }

    override func accessibilityActivate() -> Bool {
        act(kind)
        return true
    }

    /// Go, Send, Search and the like are blue, as on the iPhone's own keyboard.
    private var isBlue: Bool { kind == .newLine && Self.action(returnKey) != nil }

    private var colour: UIColor {
        if isPressed { return KeyColours.pressed }
        return isBlue ? .systemBlue : KeyColours.key
    }

    /// The letter or mark, as it's shown above the finger.
    var letter: String { label.text ?? "" }

    private func update() {
        backgroundColor = colour
        symbol.tintColor = isBlue ? .white : .label
        switch kind {
        case .letter(let letter): show(shift == .off ? letter : letter.uppercased(), 22)
        case .character(let mark): show(mark, 22)
        case .shift:
            let name = shift == .off ? "shift" : shift == .once ? "shift.fill" : "capslock.fill"
            show(symbol: name, as: shift == .locked ? "Caps lock on" : shift == .once ? "Shift on" : "Shift")
        case .delete: show(symbol: "delete.left", as: "Delete")
        // Blank, as on Apple's keyboard since iOS 26 (checked side by side on 9 Dec 2026).
        case .space: accessibilityLabel = "space"
        case .newLine:
            let action = Self.action(returnKey)
            show(symbol: action?.symbol ?? "return", as: action?.name ?? "return")
        case .globe: show(symbol: "globe", as: "Next keyboard")
        case .page(.letters):
            show("ABC", 16)
            accessibilityLabel = "Letters"
        case .page(.numbers):
            show("123", 16)
            accessibilityLabel = "Numbers and punctuation"
        case .page(.symbols):
            show("#+=", 16)
            accessibilityLabel = "More symbols"
        case .page(.emoji): show(symbol: "face.smiling", as: "Emoji")
        }
    }

    /// What return does in this text box, if it's more than a new line.
    private static func action(_ key: UIReturnKeyType) -> (symbol: String, name: String)? {
        switch key {
        case .go: ("arrow.right", "Go")
        case .google, .search, .yahoo: ("magnifyingglass", "Search")
        case .join: ("arrow.right", "Join")
        case .next: ("arrow.right", "Next")
        case .route: ("arrow.right", "Route")
        case .send: ("arrow.up", "Send")
        case .done: ("checkmark", "Done")
        case .continue: ("arrow.right", "Continue")
        default: nil
        }
    }

    private func show(_ text: String, _ size: CGFloat) {
        label.font = .systemFont(ofSize: size)
        label.text = text
        accessibilityLabel = text
    }

    private func show(symbol name: String, as spoken: String) {
        symbol.image = UIImage(systemName: name, withConfiguration: UIImage.SymbolConfiguration(pointSize: 18))
        accessibilityLabel = spoken
    }
}

/// The letter being pressed, above the finger that covers it: a balloon growing out of the key.
private final class KeyPopUp: UIView {
    private let label = UILabel()
    private let balloon = CAShapeLayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        balloon.actions = ["path": NSNull(), "fillColor": NSNull(), "shadowPath": NSNull()]
        balloon.shadowColor = UIColor.black.cgColor
        balloon.shadowOpacity = 0.22
        balloon.shadowRadius = 6
        balloon.shadowOffset = CGSize(width: 0, height: 2)
        layer.addSublayer(balloon)
        label.font = .systemFont(ofSize: 33)
        label.textColor = .label
        label.textAlignment = .center
        addSubview(label)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    /// `room` is how far above the keys it can go.
    func show(_ letter: String, above key: CGRect, in width: CGFloat, room: CGFloat) {
        let wide = key.width + 24, lift = min(54, key.minY + room - 1), neck: CGFloat = 9
        let x = min(max(key.midX - wide / 2, 1), width - wide - 1)
        let frame = CGRect(x: x, y: key.minY - lift, width: wide, height: lift + key.height)
        let head = CGRect(x: 0, y: 0, width: wide, height: lift - neck)
        let stem = key.offsetBy(dx: -frame.minX, dy: -frame.minY)
        UIView.performWithoutAnimation {
            layer.removeAllAnimations()
            alpha = 1
            label.text = letter
            self.frame = frame
            label.frame = head
            // The top row's has less room.
            label.font = .systemFont(ofSize: min(33, head.height - 8))
            let path = Self.path(head: head, stem: stem)
            balloon.path = path
            balloon.shadowPath = path
            balloon.fillColor = KeyColours.popUp.resolvedColor(with: traitCollection).cgColor
        }
    }

    /// The head, the key, and a curve joining them.
    private static func path(head: CGRect, stem: CGRect) -> CGPath {
        let round: CGFloat = 13, middle = (head.maxY + stem.minY) / 2, low = stem.minY + KeyFace.corner
        let path = UIBezierPath(roundedRect: head, cornerRadius: round)
        path.append(UIBezierPath(roundedRect: stem, cornerRadius: KeyFace.corner))
        // The same way round as the two above, so where they overlap is filled.
        path.move(to: CGPoint(x: head.maxX, y: head.maxY - round))
        path.addCurve(to: CGPoint(x: stem.maxX, y: low), controlPoint1: CGPoint(x: head.maxX, y: middle), controlPoint2: CGPoint(x: stem.maxX, y: middle))
        path.addLine(to: CGPoint(x: stem.minX, y: low))
        path.addCurve(to: CGPoint(x: head.minX, y: head.maxY - round), controlPoint1: CGPoint(x: stem.minX, y: middle), controlPoint2: CGPoint(x: head.minX, y: middle))
        path.close()
        return path.cgPath
    }

    /// It stays a moment after a quick tap, so it doesn't flicker.
    func hide(quickly: Bool) {
        UIView.animate(withDuration: 0.06, delay: quickly ? 0 : 0.05, options: [.allowUserInteraction]) { self.alpha = 0 }
    }
}
