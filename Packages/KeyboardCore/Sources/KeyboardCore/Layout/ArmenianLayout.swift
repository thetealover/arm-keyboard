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

    /// Bottom row shared by all pages; `first` is the page-switch key.
    private static func bottomRow(first: Key, _ o: LayoutOptions) -> KeyRow {
        var lead = [first]
        if o.showsGlobe { lead.append(fn("nextKeyboard", .nextKeyboard, .units(1.2))) }
        lead.append(fn("emojiKeyboard", .emojiKeyboard, .units(1.2)))
        let period = symbol(".", id: "period", width: .units(1.2), longPress: .menu(periodMenu))
        var trail = [period, fn("return", .returnKey, .units(2))]
        if o.showsDismiss { trail.append(fn("dismissKeyboard", .dismissKeyboard, .units(1.2))) }
        return KeyRow(leading: lead, center: [fn("space", .space, .flexible)], trailing: trail)
    }

    /// Held behind the bottom-row `.`: Armenian marks first, then everyday punctuation.
    private static let periodMenu: [KeyAction] = ["՞", "՜", "՛", "՝", "«", "»", "?", "!", ":", ";", "…"].map(
        KeyAction.symbol)
    private static let digits = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"]

    // MARK: Pages

    private static func lettersPage(_ o: LayoutOptions) -> PageLayout {
        let ev = letter("և", title: "Եվ", upper: "ԵՎ")
        let u = letter("ու", title: "Ու", upper: "ՈՒ", longPress: .menu([.letter(Letter("ւ"))]))
        // Top row: holding the first ten keys types 1…0; holding շ offers - and +.
        let plain = letters("էթփձջ") + [ev] + letters("րչճժ")
        let row1 =
            zip(plain, digits).map { key, d in
                Key(id: key.id, action: key.action, width: key.width, longPress: .immediate(.symbol(d)), hint: d)
            } + [letter("շ", longPress: .menu([.symbol("-"), .symbol("+")]), hint: "-+")]
        let row2 = letters("քոեռտը") + [u] + letters("իօպխ")
        let row3 = letters("ասդֆգհյկլ") + [symbol(","), symbol("։")]
        let row4 = KeyRow(
            leading: [fn("shift", .shift, .units(1.4))],
            center: letters("զղցվբն") + [
                letter("մ", longPress: .immediate(.symbol("?")), hint: "?"),
                letter("ծ", longPress: .immediate(.symbol("!")), hint: "!"),
            ],
            trailing: [fn("backspace", .backspace, .units(1.4))])
        return PageLayout(
            columns: 11,
            rows: [
                KeyRow(center: row1), KeyRow(center: row2), KeyRow(center: row3), row4,
                bottomRow(first: fn("switchPage.numbers", .switchPage(.numbers), .units(1.5)), o),
            ])
    }

    private static func numbersPage(_ o: LayoutOptions) -> PageLayout {
        // Each digit sits where the letter that holds it does (1 under է … 0 under ժ); - sits under շ.
        numberLikePage(
            digits.map { symbol($0) } + [symbol("-")],
            ["՞", "՜", "՛", "՝", "«", "»", "(", ")", "₽", "£"].map { symbol($0) },
            third: [".", ",", ":", ";", "?", "!", "+"],
            switchTo: .symbols, o)
    }

    private static func symbolsPage(_ o: LayoutOptions) -> PageLayout {
        numberLikePage(
            ["[", "]", "{", "}", "#", "%", "^", "*", "+", "="].map { symbol($0) },
            ["_", "\\", "|", "~", "<", ">", "֏", "$", "€", "@"].map { symbol($0) },
            third: ["&", "/", "'", "\"", "•"],  // one dash and one ellipsis (held on .) across the keyboard
            switchTo: .numbers, o)
    }

    private static func numberLikePage(
        _ r1: [Key], _ r2: [Key], third: [String],
        switchTo: Page, _ o: LayoutOptions
    ) -> PageLayout {
        let row3 = KeyRow(
            leading: [fn("switchPage.\(switchTo)", .switchPage(switchTo), .units(1.4))],
            center: third.map { symbol($0, id: "symbol.row3.\($0)") },
            trailing: [fn("backspace", .backspace, .units(1.4))])
        // The letters page's 11-column grid, so every key is the size it is on the letters page.
        return PageLayout(
            columns: 11,
            rows: [
                KeyRow(center: r1),
                KeyRow(center: r2),
                row3,
                bottomRow(first: fn("switchPage.letters", .switchPage(.letters), .units(1.5)), o),
            ])
    }
}
