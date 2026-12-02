import Foundation

/// UK or US English (SPEC.md 4.1): one choice for spelling, money, snippet dates, saying
/// "period", and what the AI is asked for. Passed around as `british`: true for UK English.
public enum English {
    /// Places that write American English. Everywhere else starts on UK English.
    static let americanRegions: Set<String> = ["US", "PR", "GU", "VI", "AS", "MP", "UM", "PH"]

    /// The choice saved the first time a copy opens: UK English for a copy that was in use
    /// before the choice existed (30 Nov 2026), as that was all there was; otherwise by region.
    public static func startingChoice(region: String?, usedBefore: Bool) -> Bool {
        usedBefore || britishByDefault(region: region)
    }

    /// What a new install starts on, from the Mac's or iPhone's region ("GB", "US").
    public static func britishByDefault(region: String?) -> Bool {
        guard let region else { return true }
        return !americanRegions.contains(region.uppercased())
    }
}
