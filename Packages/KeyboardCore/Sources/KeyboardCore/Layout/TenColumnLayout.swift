/// Owner, 2026-12-08: follows the Android Armenian phonetic keyboard; 10 columns. The default layout.
public struct TenColumnLayout: KeyboardLayout {
    private typealias B = KeyBuilders
    public init() {}

    public func lettersPage(_ o: LayoutOptions) -> PageLayout {
        let ev = Letter(lower: "և", title: "Եվ", upper: "ԵՎ")
        let ye = B.letter("ե", longPress: .immediate(.letter(ev)), hint: "և")
        let u = B.letter("ու", title: "Ու", upper: "ՈՒ", longPress: .menu([.letter(Letter("ւ"))]))
        let row1 = B.heldRow(B.letters("էթփձջրչճժծ"), ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"])
        let row2 = B.heldRow(
            B.letters("քո") + [ye] + B.letters("ռտը") + [u] + B.letters("իօպ"),
            ["@", "#", nil, "֏", "_", "&", nil, "+", "(", ")"])
        let row3 = B.heldRow(B.letters("ասդֆգհյկլխ"), ["`", "\\", "%", "*", "\"", "'", ":", ";", "!", "?"])
        let row4 = KeyRow(
            leading: [B.fn("shift", .shift)],
            center: B.heldRow(B.letters("զղցվբնմշ"), ["/", "~", "[", "]", "{", "}", "<", ">"]),
            trailing: [B.fn("backspace", .backspace)])
        // Owner: `,` beside return; the Armenian full stop leads its hold menu.
        let comma = B.symbol(
            ",", id: "comma", width: .units(1.2), longPress: .menu([.symbol("։")] + B.fullStopMenu))
        return PageLayout(
            columns: 10,
            rows: [
                KeyRow(center: row1), KeyRow(center: row2), KeyRow(center: row3), row4,
                B.bottomRow(
                    first: B.fn("switchPage.numbers", .switchPage(.numbers), .units(1.5)),
                    left: B.fn("emojiKeyboard", .emojiKeyboard, .units(1.2)), right: comma, o),
            ])
    }
}
