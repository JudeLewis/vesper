import Foundation

/// Words said twice by accident (SPEC.md 3.1), for a speech model that keeps them: "compare it to
/// this, to this version" is "compare it to this version". Only phrases that start with a small word,
/// as those are how people pick up a sentence again: "very, very" and "no, no" are meant.
public enum Repeats {
    private static let pronouns: Set<String> = [
        "i", "we", "they", "he", "she", "you", "it", "i'm", "i've", "i'd", "i'll", "it's", "we're", "we've", "you're", "they're", "that's", "there's",
    ]
    private static let joins: Set<String> = ["if", "because", "when", "so", "but", "that"]
    private static let others: Set<String> = [
        "the", "a", "an", "my", "your", "our", "their", "this", "these", "to", "of", "with", "for", "from", "at", "in", "on", "by", "into", "about",
    ]
    /// The ones that are a slip even by themselves. Not "that that" or "is is", which can be right, or
    /// what a clause can end in: "where we're at at the moment", "what it's for, for example".
    private static let alone: Set<String> = [
        "the", "a", "an", "my", "your", "our", "their", "to", "and", "if", "because", "i", "we", "they", "he", "she",
    ]
    /// "So did I, I think": the first one ends something.
    private static let beforePronoun: Set<String> = [
        "did", "do", "does", "am", "are", "is", "was", "were", "have", "had", "has", "can", "could", "will", "would", "should", "than", "and", "or", "nor", "like",
    ]
    private static let openers: Set<String> = ["so", "but", "and", "because", "well", "yeah", "like", "think", "said"]
    /// Nothing ends in one of these, so saying it again is a fresh try.
    private static let unfinished: Set<String> = articles.union(prepositions).union(["these", "those", "some", "any", "his", "its", "very"])
    private static let prepositions: Set<String> = ["to", "of", "with", "for", "from", "at", "in", "on", "by", "into", "about"]
    private static let articles: Set<String> = ["the", "a", "an", "my", "your", "our", "their"]

    public static func remove(from text: String) -> String {
        var lines = text.components(separatedBy: "\n")
        for place in lines.indices { lines[place] = removed(fromLine: lines[place]) }
        return lines.joined(separator: "\n")
    }

    private static func removed(fromLine text: String) -> String {
        var words = text.split(separator: " ").map(String.init)
        var at = 0, hasChanged = false
        while at < words.count {
            if let length = repeated(words, at) {
                let first = words[at]
                words.removeSubrange(at..<(at + length))
                // The start of the sentence still has its capital; "iPhone" keeps its own.
                if first.first?.isUppercase == true, words[at] == words[at].lowercased() { words[at] = words[at].prefix(1).uppercased() + words[at].dropFirst() }
                hasChanged = true
            } else {
                at += 1
            }
        }
        return hasChanged ? words.joined(separator: " ") : text
    }

    /// How many of the words from here are said again straight after.
    private static func repeated(_ words: [String], _ at: Int) -> Int? {
        guard let first = plain(words[at]) else { return nil }
        for length in stride(from: 4, through: 1, by: -1) where at + length * 2 <= words.count {
            let one = words[at..<(at + length)].map(plain), two = words[(at + length)..<(at + length * 2)].map(plain)
            guard !one.contains(nil), one == two, runsOn(words[at..<(at + length)]) else { continue }
            let last = words[at + length * 2 - 1]
            // Straight on with the sentence, so not "I know, I know."
            let carriesOn = at + length * 2 < words.count && last.last.map { $0.isLetter } == true
            if length == 1 {
                guard alone.contains(first), carriesOn, !pronouns.contains(first) || startsAfresh(words, at) else { return nil }
            } else if pronouns.contains(first) || joins.contains(first) {
                guard carriesOn, startsAfresh(words, at) else { continue }
            } else {
                let hasComma = hasComma(words[at + length - 1]), isUnfinished = one.last.map { unfinished.contains($0 ?? "") } == true
                if prepositions.contains(first) {
                    // Not "of a friend of a friend", or "we'll have to have it painted".
                    guard hasComma || isUnfinished && first != "to" else { continue }
                } else {
                    // Not "calls a spade a spade", "by the lake, the lake was still" or "the more you have, the more you have to lose".
                    guard others.contains(first), isUnfinished, hasComma else { continue }
                }
            }
            // "We did what we had to to get by".
            if length == 1, first == "to", !hasComma(words[at]) { continue }
            // "Where I want to be, to be honest", "what I have to do to do it", and "plan A, a good one".
            if first == "to", let next = plain(words[at + (length == 1 ? 2 : 1)]), next == "be" || length == 2 && next == "do" { continue }
            if length == 1, at > 0, words[at].hasPrefix("A") { continue }
            // "Over and over and over".
            if length > 1, one.contains("and") || one.contains("or") { continue }
            if pronouns.contains(first), at > 0, let before = plain(words[at - 1]), beforePronoun.contains(before) { continue }
            return length
        }
        // "With the, with a": the same start, put another way.
        if prepositions.contains(first), at + 4 < words.count, let one = plain(words[at + 1]), plain(words[at + 2]) == first, let two = plain(words[at + 3]),
           articles.contains(one), articles.contains(two), runsOn(words[at..<(at + 2)]), words[at + 3].last?.isLetter == true { return 2 }
        return nil
    }

    /// At the start of a sentence, or near enough. Not "what he does, he does well" or "if it works, it works".
    private static func startsAfresh(_ words: [String], _ at: Int) -> Bool {
        guard at > 0 else { return true }
        return words[at - 1].last?.isLetter == false || openers.contains(words[at - 1].lowercased())
    }

    private static func hasComma(_ word: String) -> Bool { word.last?.isLetter == false }

    /// No stop in the middle, and at most a comma at the end.
    private static func runsOn(_ words: ArraySlice<String>) -> Bool {
        words.dropLast().allSatisfy { $0.last?.isLetter == true } && words.last?.last.map { $0.isLetter || ",\u{2026}-".contains($0) } == true
    }

    /// In small letters, without the comma after it. Nil if it isn't just a word: a number, say.
    private static func plain(_ word: String) -> String? {
        var letters = word.lowercased().replacing("\u{2019}", with: "'")[...]
        while let last = letters.last, ",.?!;:\u{2026}-".contains(last) { letters.removeLast() }
        guard let start = letters.first, start.isLetter, letters.allSatisfy({ $0.isLetter || $0 == "'" }) else { return nil }
        return String(letters)
    }
}
