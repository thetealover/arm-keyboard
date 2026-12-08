/// The #+= page, shared by every letters layout, and the 123 page of layouts without their own. Owner, 2026-12-08: follow the Android Armenian
/// phonetic keyboard, 10 columns.
enum SharedPages {
    private typealias B = KeyBuilders

    static func numbersPage(_ o: LayoutOptions) -> PageLayout {
        // Each digit sits where the 10-column letter that holds it does (1 under է … 0 under ծ).
        numberLikePage(
            "1234567890", "@#֏_&-+()/", third: "*\"':;!?", switchTo: .symbols,
            left: B.symbol(",", id: "comma", width: .units(1.2)),
            right: B.symbol(".", id: "period", width: .units(1.2), longPress: .menu(B.fullStopMenu)), o)
    }

    static func symbolsPage(_ o: LayoutOptions) -> PageLayout {
        numberLikePage(
            "~`|•√π÷×¶Δ", "£€$¢^°={}\\", third: "%©®™✓[]", switchTo: .numbers,
            left: B.symbol("<", width: .units(1.2)), right: B.symbol(">", width: .units(1.2)), o)
    }

    /// Digits or symbols in two rows of 10, a shorter third row between the page switch and backspace, and the
    /// bottom row with `left` and `right` (if any) beside space.
    static func numberLikePage(
        _ r1: String, _ r2: String, third: String, switchTo: Page,
        left: Key, right: Key?, _ o: LayoutOptions
    ) -> PageLayout {
        let row3 = KeyRow(
            leading: [B.fn("switchPage.\(switchTo)", .switchPage(switchTo), .units(1.5))],
            center: B.symbols(third),
            trailing: [B.fn("backspace", .backspace, .units(1.5))])
        // The 10-column letters page's grid, so every key is the size it is there.
        return PageLayout(
            columns: 10,
            rows: [
                KeyRow(center: B.symbols(r1)),
                KeyRow(center: B.symbols(r2)),
                row3,
                B.bottomRow(
                    first: B.fn("switchPage.letters", .switchPage(.letters), .units(1.5)), left: left, right: right,
                    o),
            ])
    }
}
