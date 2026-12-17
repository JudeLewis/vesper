import CoreGraphics
import Foundation

/// One key on the iPhone keyboard (SPEC.md 9.2).
public enum KeyKind: Hashable, Sendable {
    /// A letter, in lower case. Where it's typed depends on smart keys (SmartKeys).
    case letter(String)
    /// A number, a full stop or another mark, typed as it is.
    case character(String)
    case shift, delete, space, newLine, globe
    /// Changes page.
    case page(KeyboardPage)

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

/// What's below the keyboard's bar: the iPhone's own three pages of keys, and emoji.
public enum KeyboardPage: Hashable, Sendable { case letters, numbers, symbols, emoji }

/// Where a key is: the part that answers a touch, and the part that's drawn. Touch areas
/// meet with no gaps between them.
public struct KeyPlace: Identifiable, Equatable, Sendable {
    public let kind: KeyKind
    public let touch: CGRect
    public let face: CGRect
    public var id: KeyKind { kind }
}

/// Where the keys are on each page (SPEC.md 9.2): the same places and sizes as the iPhone's own,
/// measured on iOS 26.
public struct KeyboardLayout: Equatable, Sendable {
    public let keys: [KeyPlace]
    /// From one letter to the next.
    public let keyWidth: CGFloat
    public let height: CGFloat
    public let width: CGFloat

    /// Between a key and the next, and down the sides.
    static let gap: CGFloat = 6, margin: CGFloat = 6.5

    /// The iPhone is on its side.
    public static func isWide(_ width: CGFloat) -> Bool { width >= 500 }
    /// A row of keys and the space under it: bigger on big iPhones, smaller on their sides.
    public static func rowHeight(width: CGFloat) -> CGFloat { isWide(width) ? 42 : width >= 425 ? 56 : 54 }
    public static func height(width: CGFloat) -> CGFloat { rowHeight(width: width) * 4 }
    /// The bar above the keys: the mic, with a little space around it.
    public static func barHeight(width: CGFloat) -> CGFloat { micSize(width: width) + (isWide(width) ? 4 : 6) }
    public static func micSize(width: CGFloat) -> CGFloat { isWide(width) ? 40 : 50 }

    private static let letterRows = ["qwertyuiop", "asdfghjkl", "zxcvbnm"]

    private static func marks(_ page: KeyboardPage, british: Bool) -> [[String]] {
        let rows = page == .numbers ? ["1234567890", british ? "-/:;()£&@\"" : "-/:;()$&@\""]
            : ["[]{}#%^*+=", british ? "_\\|~<>€$¥•" : "_\\|~<>€£¥•"]
        return rows.map { $0.map(String.init) }
    }

    /// `globe` is for iPhones that don't show their own below the keyboard.
    public init(_ page: KeyboardPage, width: CGFloat, globe: Bool, british: Bool = true) {
        // As the keyboard opens, it has no width yet.
        let width = max(width, 200)
        let key = (width - 2 * Self.margin + Self.gap) / 10
        let row = Self.rowHeight(width: width)
        var keys: [KeyPlace] = []

        /// Keys in a row, each so many letters wide, from so many letters in. The first and last
        /// answer touches out to `reach`.
        func add(_ kinds: [(KeyKind, CGFloat)], row number: Int, from: CGFloat, reach: ClosedRange<CGFloat>) {
            var x = from
            for (place, (kind, wide)) in kinds.enumerated() {
                let left = Self.margin + x * key, right = left + wide * key
                let touchLeft = place == 0 ? reach.lowerBound : left - Self.gap / 2
                let touchRight = place == kinds.count - 1 ? reach.upperBound : right - Self.gap / 2
                keys.append(KeyPlace(
                    kind: kind,
                    touch: CGRect(x: touchLeft, y: CGFloat(number) * row, width: touchRight - touchLeft, height: row),
                    face: CGRect(x: left, y: CGFloat(number) * row + Self.drop(row), width: max(0, wide * key - Self.gap), height: row - 2 * Self.drop(row))))
                x += wide
            }
        }
        func one(_ characters: [KeyKind]) -> [(KeyKind, CGFloat)] { characters.map { ($0, 1) } }

        // Shift and delete are drawn a little apart from the keys between them; most of the space
        // between belongs to those.
        let side = 1.5 - 9 / key
        let edge = Self.margin + side * key
        func third(_ left: KeyKind, _ middle: [(KeyKind, CGFloat)]) {
            add([(left, side)], row: 2, from: 0, reach: 0...edge)
            add(middle, row: 2, from: 1.5, reach: edge...(width - edge))
            add([(.delete, side)], row: 2, from: 10 - side, reach: (width - edge)...width)
        }

        switch page {
        case .letters:
            let letters = Self.letterRows.map { $0.map { KeyKind.letter(String($0)) } }
            add(one(letters[0]), row: 0, from: 0, reach: 0...width)
            add(one(letters[1]), row: 1, from: 0.5, reach: 0...width)
            third(.shift, one(letters[2]))
        case .numbers, .symbols:
            for (number, marks) in Self.marks(page, british: british).enumerated() {
                add(one(marks.map { .character($0) }), row: number, from: 0, reach: 0...width)
            }
            third(.page(page == .numbers ? .symbols : .numbers), [".", ",", "?", "!", "'"].map { (.character($0), 1.4) })
        case .emoji:
            break
        }
        if page != .emoji {
            let left: [(KeyKind, CGFloat)] = [(.page(page == .letters ? .numbers : .letters), 1.25)] + (globe ? [(.globe, 1.25)] : []) + [(.page(.emoji), 1.25)]
            add(left + [(.space, globe ? 3.75 : 5), (.newLine, 2.5)], row: 3, from: 0, reach: 0...width)
        }
        self.keys = keys
        keyWidth = key
        height = row * 4
        self.width = width
    }

    /// Half the space between rows.
    private static func drop(_ row: CGFloat) -> CGFloat { row >= 50 ? 5.5 : 3.5 }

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
        /// Do what the key does. The point is where the finger landed, as moved for where this
        /// person's fingers land (TouchHabit); nil if it slid to the key, when where it first
        /// landed says nothing. `landed` is where it really landed, when it was moved.
        case act(KeyKind, at: CGPoint?, landed: CGPoint? = nil)
        /// A word was swiped.
        case swipe([SwipePoint])
        case stopDeleting
        /// Space was held: the cursor follows the finger, and the keys go blank.
        case startCursor
        /// Move the cursor this many letters (left is less than 0) and lines (up is less than 0).
        case moveCursor(across: Int, down: Int)
        /// The finger moving the cursor lifted: the keys come back, and nothing is typed.
        case endCursor
    }

    /// Further than this and a finger is sliding to another key, not tapping.
    public static let slide: CGFloat = 12
    /// How far a finger goes before it's swiping a word, in keys; further partway through a
    /// word typed on the keys, when it's likelier to be a slip.
    public static let swipe: CGFloat = 0.8, swipeMidWord: CGFloat = 1.6
    /// A finger that has stayed put this long is choosing a letter, not swiping.
    public static let pause: TimeInterval = 0.3
    /// Before that, it must go this far, in keys, to slide to another letter.
    public static let quickSlide: CGFloat = 0.5
    /// A finger lifted sooner than this was a tap where it landed, however it rolled as it lifted:
    /// thumbs typing fast roll as far as a key, and that dropped letters or typed the one next door
    /// (17 Dec 2026). Real swipes this quick are rare, and cross at least `quickSwipe` keys.
    public static let quickTap: TimeInterval = 0.15
    public static let quickSwipe: CGFloat = 2
    /// A finger this far off a key like space or return has changed its mind.
    public static let letGo: CGFloat = 40
    /// Space held this long moves the cursor instead, as on Apple's keyboard.
    public static let hold: TimeInterval = 0.4
    /// While it does, this far across moves it a letter, and this far up or down a line.
    public static let cursorLetter: CGFloat = 9, cursorLine: CGFloat = 28

    private struct Finger: Sendable {
        let id: Int
        var kind: KeyKind
        /// The key it landed on, before any slide.
        let landedOn: KeyKind
        /// Where it landed, for how far it has gone.
        let start: CGPoint
        /// Where it was aiming (TouchHabit), if that's somewhere else.
        var aimed: CGPoint?
        let time: TimeInterval
        var slid = false
        /// It has already done what it does, and only needs lifting.
        var done = false
        /// It has moved off its key, so lifting does nothing.
        var off = false
        /// How far it must go to be swiping; nil if it can't be.
        var swipeFrom: CGFloat?
        var swiping = false
        /// Long or far enough to show as a swipe: until then it looks like the tap it may be.
        var swipeShows = false
        /// Everywhere it has been, while it could be swiping.
        var path: [SwipePoint] = []
        /// Where it was last seen.
        var last: CGPoint
        /// Space held: where the cursor last moved from, as the finger goes on moving it.
        var cursor: CGPoint?
        /// The furthest it has gone from where it landed, in keys.
        var reach: CGFloat = 0

        /// What it does, lifted at `time`, or when `another` finger lands at `time`. Without a time,
        /// as if it had stayed down a while.
        func act(at time: TimeInterval?, another: Bool = false) -> Effect {
            let tap = Effect.act(landedOn, at: aimed ?? start, landed: aimed == nil ? nil : start)
            let quick = time.map { $0 - self.time < KeyTouches.quickTap } ?? false
            // Nobody swipes a word while the other thumb taps.
            if swiping { return another || quick && reach < KeyTouches.quickSwipe ? tap : .swipe(path) }
            if slid { return quick ? tap : .act(kind, at: nil) }
            return tap
        }
    }

    private var fingers: [Finger] = []

    public init() {}

    /// The keys to draw as pressed.
    public var pressed: Set<KeyKind> {
        Set(fingers.filter { !$0.off && !$0.swipeShows && $0.cursor == nil && (!$0.done || $0.kind.actsOnTouch) }.map(\.kind))
    }

    /// Space is held and moving the cursor: the keys are blank, and other fingers type nothing.
    public var movesCursor: Bool { fingers.contains { $0.cursor != nil } }

    /// The letter or mark to show above the newest finger.
    public var raised: KeyKind? { fingers.last { !$0.done && !$0.swipeShows && $0.kind.slides }?.kind }

    /// Whether this finger has gone far enough to be swiping, shown yet or not.
    public func isSwiping(_ id: Int) -> Bool { fingers.contains { $0.id == id && $0.swiping && !$0.done } }

    /// Where a swiping finger has been.
    public var trail: [SwipePoint] { fingers.last { $0.swipeShows && !$0.done }?.path ?? [] }

    /// Before a new finger lands, at `time`: the ones already down count now, so letters come out
    /// in the order they were touched. A held delete stops.
    public mutating func finishOthers(at time: TimeInterval? = nil) -> [Effect] {
        var effects: [Effect] = []
        for place in fingers.indices where !fingers[place].done && fingers[place].cursor == nil {
            fingers[place].done = true
            if !fingers[place].off { effects.append(fingers[place].act(at: time, another: true)) }
        }
        if let delete = fingers.firstIndex(where: { $0.kind == .delete }) {
            fingers.remove(at: delete)
            effects.append(.stopDeleting)
        }
        return effects
    }

    /// `swipeFrom` is how far it must go to swipe a word; nil where it can't. `aimed` is where
    /// the finger was aiming (TouchHabit), if that isn't where it landed.
    public mutating func began(_ id: Int, on kind: KeyKind, at point: CGPoint, aimed: CGPoint? = nil, time: TimeInterval = 0,
                               swipeFrom: CGFloat? = nil) -> [Effect] {
        fingers.removeAll { $0.id == id }
        var finger = Finger(id: id, kind: kind, landedOn: kind, start: point, aimed: aimed == point ? nil : aimed, time: time, done: kind.actsOnTouch, last: point)
        if case .letter = kind, let swipeFrom {
            finger.swipeFrom = swipeFrom
            finger.path = [SwipePoint(point, at: time)]
        }
        fingers.append(finger)
        return [.pressed(kind)] + (kind.actsOnTouch ? [.act(kind, at: point)] : [])
    }

    /// A finger still on space after `hold`: the cursor follows it from now on. Fingers that stay
    /// put send no moves, so the keyboard asks when the time is up.
    public mutating func held(_ id: Int, time: TimeInterval) -> [Effect] {
        guard let place = fingers.firstIndex(where: { $0.id == id }), fingers[place].kind == .space, !fingers[place].done,
              !fingers[place].off, fingers[place].cursor == nil, time - fingers[place].time >= Self.hold - 0.01 else { return [] }
        fingers[place].cursor = fingers[place].last
        return [.startCursor]
    }

    @discardableResult
    public mutating func moved(_ id: Int, to point: CGPoint, time: TimeInterval = 0, on layout: KeyboardLayout) -> [Effect] {
        guard let place = fingers.firstIndex(where: { $0.id == id }), !fingers[place].done else { return [] }
        fingers[place].last = point
        let start = fingers[place].start
        fingers[place].reach = max(fingers[place].reach, hypot(point.x - start.x, point.y - start.y) / max(layout.keyWidth, 1))
        if let from = fingers[place].cursor {
            // Whole letters and lines only; the rest waits for the finger to go further.
            let across = Int((point.x - from.x) / Self.cursorLetter), down = Int((point.y - from.y) / Self.cursorLine)
            guard across != 0 || down != 0 else { return [] }
            fingers[place].cursor = CGPoint(x: from.x + CGFloat(across) * Self.cursorLetter, y: from.y + CGFloat(down) * Self.cursorLine)
            return [.moveCursor(across: across, down: down)]
        }
        if let from = fingers[place].swipeFrom {
            fingers[place].path.append(SwipePoint(point, at: time))
            if fingers[place].swiping {
                showSwipe(place, at: time)
                return []
            }
            if time - fingers[place].path[0].time > Self.pause {
                fingers[place].swipeFrom = nil
                fingers[place].path = []
            } else if hypot(point.x - start.x, point.y - start.y) >= from {
                fingers[place].swiping = true
                showSwipe(place, at: time)
                return []
            }
        }
        let finger = fingers[place]
        guard finger.kind.slides else {
            if let key = layout.key(finger.kind) { fingers[place].off = KeyboardLayout.distance(point, key.touch) > Self.letGo }
            return []
        }
        let gone = hypot(point.x - finger.start.x, point.y - finger.start.y)
        if !finger.slid, gone < Self.slide { return [] }
        // A quick tap's finger rolls a little as it lifts, and that typed the key next door
        // (11 Dec 2026): until it has stayed down a moment, it counts where it landed.
        if !finger.slid, time - finger.time <= Self.pause, gone < layout.keyWidth * Self.quickSlide { return [] }
        fingers[place].slid = true
        if let key = layout.slideKey(at: point) { fingers[place].kind = key.kind }
        return []
    }

    /// A swipe shows once it's gone on long enough, or far enough, not to be a quick tap.
    private mutating func showSwipe(_ place: Int, at time: TimeInterval) {
        let finger = fingers[place]
        if time - finger.time >= Self.quickTap || finger.reach >= Self.quickSwipe { fingers[place].swipeShows = true }
    }

    /// The finger lifted, at `time`.
    public mutating func ended(_ id: Int, at time: TimeInterval? = nil) -> [Effect] {
        guard let place = fingers.firstIndex(where: { $0.id == id }) else { return [] }
        let finger = fingers.remove(at: place)
        if finger.cursor != nil { return [.endCursor] }
        if finger.kind == .delete { return [.stopDeleting] }
        return finger.done || finger.off ? [] : [finger.act(at: time)]
    }

    /// Fingers iOS lost without saying (it can, near the screen's edges) are let go, so held space
    /// can't leave the keys blank, or delete repeating, for good. `on` is every finger on the screen.
    public mutating func forgetLost(_ on: Set<Int>) -> [Effect] {
        let lost = fingers.filter { !on.contains($0.id) }
        fingers.removeAll { !on.contains($0.id) }
        return (lost.contains { $0.cursor != nil } ? [.endCursor] : []) + (lost.contains { $0.kind == .delete } ? [.stopDeleting] : [])
    }

    /// iOS took the touch away (a banner, a swipe): nothing is typed.
    public mutating func cancelled(_ id: Int) -> [Effect] {
        guard let place = fingers.firstIndex(where: { $0.id == id }) else { return [] }
        let finger = fingers.remove(at: place)
        if finger.cursor != nil { return [.endCursor] }
        return finger.kind == .delete ? [.stopDeleting] : []
    }
}
