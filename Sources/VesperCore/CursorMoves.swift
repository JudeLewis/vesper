import CoreGraphics
import Foundation

/// iPhone keyboard: where the cursor goes when space is held and the finger moves (SPEC.md 9.2).
/// A keyboard can only move the cursor by a count from where it is, and only sees some of the
/// text either side of it, so lines are worked out from that text.
public enum CursorMoves {
    /// About how many letters fit on a line of a text box this wide. iOS doesn't tell keyboards
    /// where a long paragraph wraps, so moving up or down within one is by this many letters.
    public static func lineLength(width: CGFloat) -> Int { max(20, Int((width / 9.5).rounded())) }

    /// How far to move the cursor, as iOS counts, from text read just now.
    public static func offset(across: Int, down: Int, before: String?, after: String?, lineLength: Int) -> Int {
        var text = CursorText(before: before, after: after)
        return text.move(across: across, down: down, lineLength: lineLength)
    }
}

/// The text either side of the cursor while held space moves it. It's read once and then moved
/// along with the cursor, as what iOS tells the keyboard can be a move or two behind.
public struct CursorText: Sendable {
    private var before: [Character], after: [Character]

    public init(before: String?, after: String?) {
        self.before = Array(before ?? "")
        self.after = Array(after ?? "")
    }

    /// Nothing is known on the side the cursor is going: worth reading the text again.
    public func runsOut(across: Int, down: Int) -> Bool {
        ((across < 0 || down < 0) && before.isEmpty) || ((across > 0 || down > 0) && after.isEmpty)
    }

    /// Moves `across` letters (left is less than 0), then `down` lines (up is less than 0), and
    /// says how far as iOS counts (UTF-16, so an emoji can be two or more). Up and down keep to
    /// the same place along the line where the text has new lines. Past what the keyboard can
    /// see, a letter counts one and a line is `lineLength` letters, as iOS often gives a keyboard
    /// only part of the text; the text box itself stops the cursor at the start and end.
    public mutating func move(across: Int, down: Int, lineLength: Int) -> Int {
        let text = before + after
        let line = max(lineLength, 1)
        let from = before.count
        var at = from + across
        for _ in 0..<abs(down) {
            if at < 0 || at > text.count {
                at += down < 0 ? -line : line
            } else {
                at = down < 0 ? Self.up(from: at, in: text, line: line) : Self.down(from: at, in: text, line: line)
            }
        }
        let low = min(at, from), high = max(at, from)
        let seen = max(low, 0)..<min(high, text.count)
        let units = (seen.isEmpty ? 0 : text[seen].reduce(0) { $0 + $1.utf16.count }) + max(-low, 0) + max(high - text.count, 0)
        let place = min(max(at, 0), text.count)
        before = Array(text[..<place])
        after = Array(text[place...])
        return at < from ? -units : units
    }

    /// Where the line holding `at` starts.
    private static func lineStart(_ at: Int, in text: [Character]) -> Int {
        var start = at
        while start > 0, text[start - 1] != "\n" { start -= 1 }
        return start
    }

    /// Where the line holding `at` ends, before its new line.
    private static func lineEnd(_ at: Int, in text: [Character]) -> Int {
        var end = at
        while end < text.count, text[end] != "\n" { end += 1 }
        return end
    }

    private static func up(from at: Int, in text: [Character], line: Int) -> Int {
        let start = lineStart(at, in: text)
        let column = at - start
        // Further along a long paragraph, or the line above can't be seen: a line's worth back.
        if column >= line || start == 0 { return at - line }
        // The last part of the paragraph above, as far along.
        let above = lineStart(start - 1, in: text), length = start - 1 - above
        let last = above + max(length - 1, 0) / line * line
        return min(last + column, start - 1)
    }

    private static func down(from at: Int, in text: [Character], line: Int) -> Int {
        let start = lineStart(at, in: text), end = lineEnd(at, in: text)
        let column = (at - start) % line
        // More of this paragraph below.
        if (at - start) / line < max(end - start - 1, 0) / line { return min(at + line, end) }
        // The line below can't be seen: a line's worth on.
        guard end < text.count else { return at + line }
        let below = end + 1
        return min(below + column, lineEnd(below, in: text))
    }
}
