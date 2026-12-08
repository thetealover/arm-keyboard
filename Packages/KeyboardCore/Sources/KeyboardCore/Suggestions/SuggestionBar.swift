/// The suggestion bar's three slots, left to right.
public enum SuggestionBar {
    /// Ranked words (best first) in slot order: second, best, third, as on Apple's keyboard. nil where empty.
    public static func slots(_ ranked: [String]) -> [String?] {
        let at = { (i: Int) in i < ranked.count ? ranked[i] : nil }
        return [at(1), at(0), at(2)]
    }
}
