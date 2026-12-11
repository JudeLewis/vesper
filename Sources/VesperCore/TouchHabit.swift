import CoreGraphics
import Foundation

/// Where this person's fingers land (SPEC.md 9.2): most people tap a little below what they aim
/// for, and thumbs a little towards the middle, by an amount that differs from one person to the
/// next. As on Apple's keyboard, the keys learn it from words typed right, and allow for it.
/// Only the average distance off is kept, for nine parts of the keys: never a letter or a word.
public struct TouchHabit: Codable, Equatable, Sendable {
    /// For each part of the keys (three rows, each split into left, middle and right): how far
    /// off fingers land on average, across in keys and down in rows, and from how many touches.
    var across: [Double]
    var down: [Double]
    var touches: [Int]

    static let parts = 9
    /// Touches in a part before what's learnt counts in full; it counts in part before then.
    static let enough = 60
    /// Each new touch counts at least this much, so a change of habit (a new case) is learnt too.
    static let least = 1.0 / 400
    /// The furthest a touch is ever moved, in keys and rows: a habit, not a guess at a letter.
    static let most = (across: 0.25, down: 0.25)
    /// Touches further off than this are left out: they were probably aimed elsewhere.
    static let stray = 0.55

    public init() {
        across = Array(repeating: 0, count: Self.parts)
        down = Array(repeating: 0, count: Self.parts)
        touches = Array(repeating: 0, count: Self.parts)
    }

    /// As saved; anything that doesn't fit (damaged, or from another version) starts afresh.
    public init(from decoder: any Decoder) throws {
        self.init()
        let saved = try decoder.container(keyedBy: CodingKeys.self)
        guard let across = try? saved.decode([Double].self, forKey: .across), let down = try? saved.decode([Double].self, forKey: .down),
              let touches = try? saved.decode([Int].self, forKey: .touches),
              [across.count, down.count, touches.count].allSatisfy({ $0 == Self.parts }),
              (across + down).allSatisfy(\.isFinite), touches.allSatisfy({ $0 >= 0 }) else { return }
        (self.across, self.down, self.touches) = (across, down, touches)
    }

    /// Only the letters page, with the iPhone upright: thumbs land differently on their side.
    public static func learns(on layout: KeyboardLayout) -> Bool {
        layout.key(.letter("q")) != nil && !KeyboardLayout.isWide(layout.width)
    }

    /// Which part of the keys a letter's key is in.
    private static func part(_ letter: Int, _ places: LetterPlaces) -> Int {
        let middle = places.middles[letter], width = Double(places.keyWidth) * 10
        let down = min(max(Int(Double(middle.y) / Double(places.rowHeight)), 0), 2)
        let across = min(max(Int(3 * Double(middle.x) / max(width, 1)), 0), 2)
        return down * 3 + across
    }

    /// Where a finger that landed here was aiming: moved back by how far off this person's fingers
    /// land on the key it landed on. Only a touch that lands on a letter, and only to another
    /// letter, so space, return and the rest are never moved onto.
    public func aim(_ landed: CGPoint, on layout: KeyboardLayout, places: LetterPlaces) -> CGPoint {
        guard Self.learns(on: layout), case .letter(let under)? = layout.key(at: landed)?.kind,
              let byte = under.utf8.first, byte >= 97, byte <= 122 else { return landed }
        let part = Self.part(Int(byte) - 97, places)
        let sure = min(Double(touches[part]) / Double(Self.enough), 1)
        guard sure > 0 else { return landed }
        let x = min(max(across[part], -Self.most.across), Self.most.across) * sure
        let y = min(max(down[part], -Self.most.down), Self.most.down) * sure
        let aimed = CGPoint(x: Double(landed.x) - x * Double(places.keyWidth), y: Double(landed.y) - y * Double(places.rowHeight))
        guard case .letter? = layout.key(at: aimed)?.kind else { return landed }
        return aimed
    }

    /// A word typed right: each letter, and where its finger landed (nil if it slid there).
    public mutating func learn(_ word: String, landed: [CGPoint?], places: LetterPlaces) {
        for (character, point) in zip(word.lowercased(), landed) {
            guard let point, let letter = character.asciiValue, letter >= 97, letter <= 122 else { continue }
            let middle = places.middles[Int(letter) - 97]
            let x = Double(point.x - middle.x) / Double(places.keyWidth), y = Double(point.y - middle.y) / Double(places.rowHeight)
            guard abs(x) < Self.stray, abs(y) < Self.stray else { continue }
            let part = Self.part(Int(letter) - 97, places)
            touches[part] = min(touches[part] + 1, 100_000)
            let share = max(1 / Double(touches[part]), Self.least)
            across[part] += (x - across[part]) * share
            down[part] += (y - down[part]) * share
        }
    }
}
