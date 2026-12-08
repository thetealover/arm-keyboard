public enum ArmenianLayout {
    public static func layout(for page: Page, options: LayoutOptions) -> PageLayout {
        switch page {
        case .letters: lettersPage(options)
        case .numbers: numbersPage(options)
        case .symbols: symbolsPage(options)
        }
    }

    // MARK: Key builders

    private static func letter(
        _ lower: String, title: String? = nil, upper: String? = nil,
        longPress: LongPress = .none, hint: String? = nil
    ) -> Key {
        let l =
            (title == nil && upper == nil)
            ? Letter(lower)
            : Letter(lower: lower, title: title ?? lower.uppercased(), upper: upper ?? lower.uppercased())
        return Key(id: "letter.\(lower)", action: .letter(l), width: .unit, longPress: longPress, hint: hint)
    }
    private static func letters(_ s: String) -> [Key] { s.map { letter(String($0)) } }
    private static func symbol(
        _ s: String, id: String? = nil, width: KeyWidth = .unit,
        longPress: LongPress = .none
    ) -> Key {
        Key(id: id ?? "symbol.\(s)", action: .symbol(s), width: width, longPress: longPress)
    }
    private static func symbols(_ s: String) -> [Key] { s.map { symbol(String($0)) } }
    private static func fn(_ id: String, _ action: KeyAction, _ width: KeyWidth = .unit) -> Key {
        Key(id: id, action: action, width: width)
    }

    /// Bottom row: page switch, globe (when iOS asks for one), `left`, space, `right`, return, dismiss (iPad).
    private static func bottomRow(first: Key, left: Key, right: Key, _ o: LayoutOptions) -> KeyRow {
        var lead = [first]
        if o.showsGlobe { lead.append(fn("nextKeyboard", .nextKeyboard, .units(1.2))) }
        lead.append(left)
        var trail = [right, fn("return", .returnKey, .units(2))]
        if o.showsDismiss { trail.append(fn("dismissKeyboard", .dismissKeyboard, .units(1.2))) }
        return KeyRow(leading: lead, center: [fn("space", .space, .flexible)], trailing: trail)
    }

    /// Held behind the bottom-row `,` (letters, after `։`) and `.` (123): Armenian marks, then everyday punctuation.
    private static let fullStopMenu: [KeyAction] = ["՞", "՜", "՛", "՝", "«", "»", "?", "!", ":", ";"].map(
        KeyAction.symbol)

    // MARK: Pages
    // Owner, 2026-12-08: follows the Android Armenian phonetic keyboard; 10 columns on every page.

    /// Letters with the symbol each one types when held; `nil` keeps the letter's own hold.
    private static func heldRow(_ keys: [Key], _ held: [String?]) -> [Key] {
        zip(keys, held).map { key, h in
            guard let h else { return key }
            return Key(id: key.id, action: key.action, width: key.width, longPress: .immediate(.symbol(h)), hint: h)
        }
    }

    private static func lettersPage(_ o: LayoutOptions) -> PageLayout {
        let ev = Letter(lower: "և", title: "Եվ", upper: "ԵՎ")
        let ye = letter("ե", longPress: .immediate(.letter(ev)), hint: "և")
        let u = letter("ու", title: "Ու", upper: "ՈՒ", longPress: .menu([.letter(Letter("ւ"))]))
        let row1 = heldRow(letters("էթփձջրչճժծ"), ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"])
        let row2 = heldRow(
            letters("քո") + [ye] + letters("ռտը") + [u] + letters("իօպ"),
            ["@", "#", nil, "֏", "_", "&", nil, "+", "(", ")"])
        let row3 = heldRow(letters("ասդֆգհյկլխ"), ["`", "\\", "%", "*", "\"", "'", ":", ";", "!", "?"])
        let row4 = KeyRow(
            leading: [fn("shift", .shift)],
            center: heldRow(letters("զղցվբնմշ"), ["/", "~", "[", "]", "{", "}", "<", ">"]),
            trailing: [fn("backspace", .backspace)])
        // Owner: `,` beside return; the Armenian full stop leads its hold menu.
        let comma = symbol(
            ",", id: "comma", width: .units(1.2), longPress: .menu([.symbol("։")] + fullStopMenu))
        return PageLayout(
            columns: 10,
            rows: [
                KeyRow(center: row1), KeyRow(center: row2), KeyRow(center: row3), row4,
                bottomRow(
                    first: fn("switchPage.numbers", .switchPage(.numbers), .units(1.5)),
                    left: fn("emojiKeyboard", .emojiKeyboard, .units(1.2)), right: comma, o),
            ])
    }

    private static func numbersPage(_ o: LayoutOptions) -> PageLayout {
        // Each digit sits where the letter that holds it does (1 under է … 0 under ծ).
        numberLikePage(
            "1234567890", "@#֏_&-+()/", third: "*\"':;!?", switchTo: .symbols,
            left: symbol(",", id: "comma", width: .units(1.2)),
            right: symbol(".", id: "period", width: .units(1.2), longPress: .menu(fullStopMenu)), o)
    }

    private static func symbolsPage(_ o: LayoutOptions) -> PageLayout {
        numberLikePage(
            "~`|•√π÷×¶Δ", "£€$¢^°={}\\", third: "%©®™✓[]", switchTo: .numbers,
            left: symbol("<", width: .units(1.2)), right: symbol(">", width: .units(1.2)), o)
    }

    private static func numberLikePage(
        _ r1: String, _ r2: String, third: String, switchTo: Page,
        left: Key, right: Key, _ o: LayoutOptions
    ) -> PageLayout {
        let row3 = KeyRow(
            leading: [fn("switchPage.\(switchTo)", .switchPage(switchTo), .units(1.5))],
            center: symbols(third),
            trailing: [fn("backspace", .backspace, .units(1.5))])
        // The letters page's grid, so every key is the size it is on the letters page.
        return PageLayout(
            columns: 10,
            rows: [
                KeyRow(center: symbols(r1)),
                KeyRow(center: symbols(r2)),
                row3,
                bottomRow(
                    first: fn("switchPage.letters", .switchPage(.letters), .units(1.5)), left: left, right: right, o),
            ])
    }
}
