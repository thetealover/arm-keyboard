/// Key builders shared by every layout and the shared pages.
enum KeyBuilders {
    static func letter(
        _ lower: String, title: String? = nil, upper: String? = nil,
        longPress: LongPress = .none, hint: String? = nil
    ) -> Key {
        let l =
            (title == nil && upper == nil)
            ? Letter(lower)
            : Letter(lower: lower, title: title ?? lower.uppercased(), upper: upper ?? lower.uppercased())
        return Key(id: "letter.\(lower)", action: .letter(l), width: .unit, longPress: longPress, hint: hint)
    }
    static func letters(_ s: String) -> [Key] { s.map { letter(String($0)) } }
    static func symbol(
        _ s: String, id: String? = nil, width: KeyWidth = .unit,
        longPress: LongPress = .none
    ) -> Key {
        Key(id: id ?? "symbol.\(s)", action: .symbol(s), width: width, longPress: longPress)
    }
    static func symbols(_ s: String) -> [Key] { s.map { symbol(String($0)) } }
    static func fn(_ id: String, _ action: KeyAction, _ width: KeyWidth = .unit) -> Key {
        Key(id: id, action: action, width: width)
    }

    /// Bottom row: page switch, globe (when iOS asks for one), `left`, space, `right` (if any), return,
    /// dismiss (iPad).
    static func bottomRow(first: Key, left: Key, right: Key?, _ o: LayoutOptions) -> KeyRow {
        var lead = [first]
        if o.showsGlobe { lead.append(fn("nextKeyboard", .nextKeyboard, .units(1.2))) }
        lead.append(left)
        var trail = right.map { [$0] } ?? []
        trail.append(fn("return", .returnKey, .units(2)))
        if o.showsDismiss { trail.append(fn("dismissKeyboard", .dismissKeyboard, .units(1.2))) }
        return KeyRow(leading: lead, center: [fn("space", .space, .flexible)], trailing: trail)
    }

    /// Armenian marks first, then everyday punctuation: held behind `,` (10 columns, after `։`), `։` (11
    /// columns) and `.` (123).
    static let fullStopMenu: [KeyAction] = ["՞", "՜", "՛", "՝", "«", "»", "?", "!", ":", ";"].map(
        KeyAction.symbol)

    /// Letters with the symbol each one types when held; `nil` keeps the letter's own hold.
    static func heldRow(_ keys: [Key], _ held: [String?]) -> [Key] {
        zip(keys, held).map { key, h in
            guard let h else { return key }
            return Key(id: key.id, action: key.action, width: key.width, longPress: .immediate(.symbol(h)), hint: h)
        }
    }
}
