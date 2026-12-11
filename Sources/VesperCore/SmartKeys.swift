import CoreGraphics
import Foundation

/// Where the letters are, for working out which one a touch meant.
public struct LetterPlaces: Equatable, Sendable {
    /// The middle of each letter key, a to z.
    let middles: [CGPoint]
    let keyWidth: CGFloat
    let rowHeight: CGFloat

    public init(_ layout: KeyboardLayout) {
        var middles = [CGPoint](repeating: .zero, count: 26)
        for key in layout.keys {
            guard case .letter(let letter) = key.kind, let byte = letter.utf8.first else { continue }
            middles[Int(byte) - 97] = CGPoint(x: key.face.midX, y: key.face.midY)
        }
        self.middles = middles
        keyWidth = layout.keyWidth
        rowHeight = layout.height / 4
    }

    /// How unlikely a finger aiming for a letter is to land here: fingers usually land within
    /// about a quarter of a key of the middle, a little less surely up and down.
    func miss(_ point: CGPoint, _ letter: Int, spread share: Double = 0.28) -> Double {
        let spread = Double(keyWidth) * share
        let dx = Double(point.x - middles[letter].x) / spread
        let dy = Double(point.y - middles[letter].y) / (spread * 1.15)
        return (dx * dx + dy * dy) / 2
    }

    /// Whether two keys touch.
    func areNeighbours(_ one: Int, _ other: Int) -> Bool {
        abs(middles[one].x - middles[other].x) < keyWidth * 1.1 && abs(middles[one].y - middles[other].y) < rowHeight * 1.1
    }
}

/// Smart keys (SPEC.md 9.2): the letters likely to come next get a bigger touch area, which
/// can't be seen, as on Apple's keyboard. The middle of a key always types that key's letter.
public enum SmartKeys {
    struct Tuning: Sendable {
        /// How much of a key, each way from its middle, always types its letter.
        var sure: CGFloat = 0.22
        /// How much the likely next letter counts, against where the finger landed.
        var weight = 0.6
        /// How far from a key's middle fingers usually land, in keys.
        var spread = 0.28
    }

    /// The letter a touch meant. `under` is the letter key it landed on.
    public static func letter(at point: CGPoint, under: String, places: LetterPlaces, chances: [Double]) -> String {
        letter(at: point, under: under, places: places, chances: chances, tuning: Tuning())
    }

    static func letter(at point: CGPoint, under: String, places: LetterPlaces, chances: [Double], tuning: Tuning) -> String {
        guard let byte = under.utf8.first, byte >= 97, byte <= 122, chances.count == 26 else { return under }
        let here = Int(byte) - 97
        let middle = places.middles[here]
        let sure = tuning.sure
        if abs(point.x - middle.x) <= places.keyWidth * sure, abs(point.y - middle.y) <= places.rowHeight * sure { return under }

        func score(_ letter: Int) -> Double { tuning.weight * log(max(chances[letter], 0.0001)) - places.miss(point, letter, spread: tuning.spread) }
        var best = here, bestScore = score(here)
        for letter in 0..<26 where letter != here {
            let middle = places.middles[letter]
            guard abs(point.x - middle.x) < places.keyWidth, abs(point.y - middle.y) < places.rowHeight else { continue }
            let score = score(letter)
            if score > bestScore { (best, bestScore) = (letter, score) }
        }
        return String(UnicodeScalar(UInt8(best + 97)))
    }
}
