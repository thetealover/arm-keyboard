/// Owner, 2026-12-08: the second letters layout, from a screenshot of an 11-column iPhone Armenian keyboard
/// (close to this keyboard's layout before the Android change). The first ten top-row letters hold 1…0.
public struct ElevenColumnLayout: KeyboardLayout {
    private typealias B = KeyBuilders
    public init() {}

    public func lettersPage(_ o: LayoutOptions) -> PageLayout {
        let ev = B.letter("և", title: "Եվ", upper: "ԵՎ")
        let u = B.letter("ու", title: "Ու", upper: "ՈՒ", longPress: .menu([.letter(Letter("ւ"))]))
        let row1 =
            B.heldRow(
                B.letters("էթփձջ") + [ev] + B.letters("րչճժ"), ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"])
            + [B.letter("շ")]  // owner: շ holds nothing
        let row2 = B.letters("քոեռտը") + [u] + B.letters("իօպխ")
        let row3 =
            B.letters("ասդֆգհյկլ") + [
                B.symbol(",", id: "comma"), B.symbol("։", id: "fullStop", longPress: .menu(B.fullStopMenu)),
            ]
        let row4 = KeyRow(
            leading: [B.fn("shift", .shift, .units(1.4))],
            center: B.letters("զղցվբն") + B.heldRow(B.letters("մծ"), ["?", "!"]),
            trailing: [B.fn("backspace", .backspace, .units(1.4))])
        return PageLayout(
            columns: 11,
            rows: [
                KeyRow(center: row1), KeyRow(center: row2), KeyRow(center: row3), row4,
                B.bottomRow(
                    first: B.fn("switchPage.numbers", .switchPage(.numbers), .units(1.5)),
                    left: B.fn("emojiKeyboard", .emojiKeyboard, .units(1.2)), right: nil, columns: 11, o),
            ])
    }

    /// Owner, 2026-12-08: from a screenshot; the Armenian marks first, ։ last in the third row, emoji beside space.
    public func numbersPage(_ o: LayoutOptions) -> PageLayout {
        SharedPages.numberLikePage(
            "1234567890", "՝՞՜՛()«»@\"", third: ".,?!-։", switchTo: .symbols,
            left: B.fn("emojiKeyboard", .emojiKeyboard, .units(1.2)), right: nil, o)
    }
}
