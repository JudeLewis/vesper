import CoreGraphics
import Foundation

/// One key on the iPhone keyboard (SPEC.md 9.2).
public enum KeyKind: Hashable, Sendable {
    /// A letter, in lower case. Where it's typed depends on smart keys (SmartKeys).
    case letter(String)
    /// A number, a full stop or another mark, typed as it is.
    case character(String)
    case shift, delete, space, newLine, globe, undo, again
    /// Changes page: to the letters, or to numbers and punctuation.
    case page(letters: Bool)

    /// Acts when the finger touches it. The rest act when it lifts, so a letter can be put
    /// right first by sliding to another.
    public var actsOnTouch: Bool {
        switch self {
        case .shift, .delete, .page: true
        default: false
        }
    }

    /// A finger can slide from this key to another like it before lifting, and it shows above the finger.
    public var slides: Bool {
        switch self {
        case .letter, .character: true
        default: false
        }
    }
}

/// Where a key is: the part that answers a touch, and the part that's drawn. Touch areas
/// meet with no gaps between them.
public struct KeyPlace: Identifiable, Equatable, Sendable {
    public let kind: KeyKind
    public let touch: CGRect
    public let face: CGRect
    public var id: KeyKind { kind }
}

/// The keyboard's two pages of keys (SPEC.md 9.2).
public struct KeyboardLayout: Equatable, Sendable {
    public let keys: [KeyPlace]
    public let keyWidth: CGFloat

    /// Rows of 42 point keys with 10 points between them.
    public static let rowHeight: CGFloat = 52
    public static let height = rowHeight * 4

    private static let letterRows = ["qwertyuiop", "asdfghjkl", "zxcvbnm"]
    private static let symbolRows = [["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"],
                                     ["-", "/", ":", ";", "(", ")", "£", "&", "@", "\""]]

    public static func letters(width: CGFloat, globe: Bool) -> KeyboardLayout {
        let key = width / 10
        var keys: [KeyPlace] = []
        for (column, letter) in letterRows[0].enumerated() {
            keys.append(place(.letter(String(letter)), row: 0, from: CGFloat(column) * key, to: CGFloat(column + 1) * key))
        }
        for (column, letter) in letterRows[1].enumerated() {
            // Half a key in, with a and l reaching out to the edges.
            let from = (CGFloat(column) + 0.5) * key
            keys.append(place(.letter(String(letter)), row: 1, from: letter == "a" ? 0 : from, to: letter == "l" ? width : from + key,
                              faceFrom: from, faceTo: from + key))
        }
        // Shift and delete are drawn a little apart from z and m; the space between belongs to the letters.
        let side = key * 1.32
        keys.append(place(.shift, row: 2, from: 0, to: side, faceFrom: 0, faceTo: key * 1.25 + 6))
        for (column, letter) in letterRows[2].enumerated() {
            let from = (CGFloat(column) + 1.5) * key
            keys.append(place(.letter(String(letter)), row: 2, from: letter == "z" ? side : from, to: letter == "m" ? width - side : from + key,
                              faceFrom: from, faceTo: from + key))
        }
        keys.append(place(.delete, row: 2, from: width - side, to: width, faceFrom: width - key * 1.25 - 6, faceTo: width))
        keys += bottomRow([(.page(letters: false), 52)] + (globe ? [(.globe, 46)] : []), [(.character("."), 40), (.newLine, 84)], width: width)
        return KeyboardLayout(keys: keys, keyWidth: key)
    }

    public static func symbols(width: CGFloat, globe: Bool) -> KeyboardLayout {
        let key = width / 10
        var keys: [KeyPlace] = []
        for (row, marks) in symbolRows.enumerated() {
            for (column, mark) in marks.enumerated() {
                keys.append(place(.character(mark), row: row, from: CGFloat(column) * key, to: CGFloat(column + 1) * key))
            }
        }
        keys.append(place(.undo, row: 2, from: 0, to: 58))
        let marks = [".", ",", "?", "!", "'"]
        let wide = (width - 116) / CGFloat(marks.count)
        for (column, mark) in marks.enumerated() {
            keys.append(place(.character(mark), row: 2, from: 58 + CGFloat(column) * wide, to: 58 + CGFloat(column + 1) * wide))
        }
        keys.append(place(.delete, row: 2, from: width - 58, to: width))
        keys += bottomRow([(.page(letters: true), 52)] + (globe ? [(.globe, 46)] : []) + [(.again, 86)], [(.newLine, 84)], width: width)
        return KeyboardLayout(keys: keys, keyWidth: key)
    }

    /// Keys of a set width each side, and the space bar taking all the room between them.
    private static func bottomRow(_ left: [(KeyKind, CGFloat)], _ right: [(KeyKind, CGFloat)], width: CGFloat) -> [KeyPlace] {
        var keys: [KeyPlace] = []
        var x: CGFloat = 0
        let space = width - (left + right).reduce(0) { $0 + $1.1 }
        for (kind, wide) in left + [(.space, space)] + right {
            keys.append(place(kind, row: 3, from: x, to: x + wide))
            x += wide
        }
        return keys
    }

    private static func place(_ kind: KeyKind, row: Int, from: CGFloat, to: CGFloat, faceFrom: CGFloat? = nil, faceTo: CGFloat? = nil) -> KeyPlace {
        let y = CGFloat(row) * rowHeight
        let left = faceFrom ?? from, right = faceTo ?? to
        return KeyPlace(kind: kind,
                        touch: CGRect(x: from, y: y, width: to - from, height: rowHeight),
                        face: CGRect(x: left + 3, y: y + 5, width: right - left - 6, height: rowHeight - 10))
    }

    public func key(_ kind: KeyKind) -> KeyPlace? { keys.first { $0.kind == kind } }

    /// The key under a touch; just outside the keys, the nearest one.
    public func key(at point: CGPoint) -> KeyPlace? {
        keys.first { $0.touch.contains(point) } ?? nearest(to: point, in: keys)
    }

    /// The nearest key a finger can slide to.
    public func slideKey(at point: CGPoint) -> KeyPlace? {
        nearest(to: point, in: keys.filter(\.kind.slides))
    }

    private func nearest(to point: CGPoint, in keys: [KeyPlace]) -> KeyPlace? {
        keys.min { Self.distance(point, $0.touch) < Self.distance(point, $1.touch) }
    }

    static func distance(_ point: CGPoint, _ rect: CGRect) -> CGFloat {
        let dx = max(rect.minX - point.x, 0, point.x - rect.maxX), dy = max(rect.minY - point.y, 0, point.y - rect.maxY)
        return (dx * dx + dy * dy).squareRoot()
    }
}

/// Fingers on the keys: what each touch presses, and when it counts (SPEC.md 9.2). Letters
/// count as the finger lifts, or when the next finger lands, so fast typing keeps its order.
public struct KeyTouches: Sendable {
    public enum Effect: Equatable, Sendable {
        /// A key was touched: show it, and give the tap you feel.
        case pressed(KeyKind)
        /// Do what the key does. The point is where the finger landed; nil if it slid to
        /// the key, when where it first landed says nothing.
        case act(KeyKind, at: CGPoint?)
        /// A word was swiped.
        case swipe([SwipePoint])
        case stopDeleting
    }

    /// Further than this and a finger is sliding to another key, not tapping.
    public static let slide: CGFloat = 12
    /// How far a finger goes before it's swiping a word, in keys; further partway through a
    /// word typed on the keys, when it's likelier to be a slip.
    public static let swipe: CGFloat = 0.8, swipeMidWord: CGFloat = 1.6
    /// A finger that has stayed put this long is choosing a letter, not swiping.
    public static let pause: TimeInterval = 0.3
    /// A finger this far off a key like space or return has changed its mind.
    public static let letGo: CGFloat = 40

    private struct Finger: Sendable {
        let id: Int
        var kind: KeyKind
        let start: CGPoint
        var slid = false
        /// It has already done what it does, and only needs lifting.
        var done = false
        /// It has moved off its key, so lifting does nothing.
        var off = false
        /// How far it must go to be swiping; nil if it can't be.
        var swipeFrom: CGFloat?
        var swiping = false
        /// Everywhere it has been, while it could be swiping.
        var path: [SwipePoint] = []

        var act: Effect { swiping ? .swipe(path) : .act(kind, at: slid ? nil : start) }
    }

    private var fingers: [Finger] = []

    public init() {}

    /// The keys to draw as pressed.
    public var pressed: Set<KeyKind> { Set(fingers.filter { !$0.off && !$0.swiping && (!$0.done || $0.kind.actsOnTouch) }.map(\.kind)) }

    /// The letter or mark to show above the newest finger.
    public var raised: KeyKind? { fingers.last { !$0.done && !$0.swiping && $0.kind.slides }?.kind }

    /// Where a swiping finger has been.
    public var trail: [SwipePoint] { fingers.last { $0.swiping && !$0.done }?.path ?? [] }

    /// Before a new finger lands: the ones already down count now, so letters come out in the
    /// order they were touched. A held delete stops.
    public mutating func finishOthers() -> [Effect] {
        var effects: [Effect] = []
        for place in fingers.indices where !fingers[place].done {
            fingers[place].done = true
            if !fingers[place].off { effects.append(fingers[place].act) }
        }
        if let delete = fingers.firstIndex(where: { $0.kind == .delete }) {
            fingers.remove(at: delete)
            effects.append(.stopDeleting)
        }
        return effects
    }

    /// `swipeFrom` is how far it must go to swipe a word; nil where it can't.
    public mutating func began(_ id: Int, on kind: KeyKind, at point: CGPoint, time: TimeInterval = 0, swipeFrom: CGFloat? = nil) -> [Effect] {
        fingers.removeAll { $0.id == id }
        var finger = Finger(id: id, kind: kind, start: point, done: kind.actsOnTouch)
        if case .letter = kind, let swipeFrom {
            finger.swipeFrom = swipeFrom
            finger.path = [SwipePoint(point, at: time)]
        }
        fingers.append(finger)
        return [.pressed(kind)] + (kind.actsOnTouch ? [.act(kind, at: point)] : [])
    }

    public mutating func moved(_ id: Int, to point: CGPoint, time: TimeInterval = 0, on layout: KeyboardLayout) {
        guard let place = fingers.firstIndex(where: { $0.id == id }), !fingers[place].done else { return }
        if let from = fingers[place].swipeFrom {
            fingers[place].path.append(SwipePoint(point, at: time))
            if fingers[place].swiping { return }
            let start = fingers[place].start
            if time - fingers[place].path[0].time > Self.pause {
                fingers[place].swipeFrom = nil
                fingers[place].path = []
            } else if hypot(point.x - start.x, point.y - start.y) >= from {
                fingers[place].swiping = true
                return
            }
        }
        let finger = fingers[place]
        guard finger.kind.slides else {
            if let key = layout.key(finger.kind) { fingers[place].off = KeyboardLayout.distance(point, key.touch) > Self.letGo }
            return
        }
        if !finger.slid, hypot(point.x - finger.start.x, point.y - finger.start.y) < Self.slide { return }
        fingers[place].slid = true
        if let key = layout.slideKey(at: point) { fingers[place].kind = key.kind }
    }

    public mutating func ended(_ id: Int) -> [Effect] {
        guard let place = fingers.firstIndex(where: { $0.id == id }) else { return [] }
        let finger = fingers.remove(at: place)
        if finger.kind == .delete { return [.stopDeleting] }
        return finger.done || finger.off ? [] : [finger.act]
    }

    /// iOS took the touch away (a banner, a swipe): nothing is typed.
    public mutating func cancelled(_ id: Int) -> [Effect] {
        guard let place = fingers.firstIndex(where: { $0.id == id }) else { return [] }
        return fingers.remove(at: place).kind == .delete ? [.stopDeleting] : []
    }
}
