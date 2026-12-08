import Testing

@testable import KeyboardCore

let opts = LayoutOptions(showsGlobe: false, showsDismiss: false)

private func rows(_ page: Page, _ o: LayoutOptions = opts, _ l: LetterLayout = .tenColumns) -> [KeyRow] {
    l.layout(for: page, options: o).rows
}
private func allKeys(_ page: Page, _ o: LayoutOptions = opts, _ l: LetterLayout = .tenColumns) -> [Key] {
    rows(page, o, l).flatMap(\.keys)
}

/// Lowercase text of the letter keys in a row (non-letter keys skipped).
func lowers(_ row: KeyRow) -> [String] {
    row.keys.compactMap { if case .letter(let l) = $0.action { l.lower } else { nil } }
}
/// Output text of letter and symbol keys in a row (function keys skipped).
func outputs(_ row: KeyRow) -> [String] {
    row.keys.compactMap {
        switch $0.action {
        case .letter(let l): l.lower
        case .symbol(let s): s
        default: nil
        }
    }
}
func outputs(_ page: Page) -> [String] { rows(page).flatMap(outputs) }
func ids(_ page: Page, _ o: LayoutOptions = opts, _ l: LetterLayout = .tenColumns) -> [String] {
    allKeys(page, o, l).map(\.id)
}
func key(_ id: String, _ page: Page = .letters) -> Key { allKeys(page).first { $0.id == id }! }
func allLetterKeys(_ page: Page) -> [Letter] {
    allKeys(page).compactMap { if case .letter(let l) = $0.action { l } else { nil } }
}

@Test func lettersPageMatchesAndroidReference() {  // owner, 2026-12-08: 10 columns, from screenshots
    let rows = TenColumnLayout().layout(for: .letters, options: opts).rows
    #expect(rows.count == 5)
    #expect(outputs(rows[0]) == ["է", "թ", "փ", "ձ", "ջ", "ր", "չ", "ճ", "ժ", "ծ"])
    #expect(outputs(rows[1]) == ["ք", "ո", "ե", "ռ", "տ", "ը", "ու", "ի", "օ", "պ"])
    #expect(outputs(rows[2]) == ["ա", "ս", "դ", "ֆ", "գ", "հ", "յ", "կ", "լ", "խ"])
    #expect(rows[3].keys.map(\.id).first == "shift" && rows[3].keys.map(\.id).last == "backspace")
    #expect(outputs(rows[3]) == ["զ", "ղ", "ց", "վ", "բ", "ն", "մ", "շ"])
    #expect(rows[3].keys.allSatisfy { $0.width == .unit })
}
@Test func lettersHoldTheirCornerHints() {
    let hints: [[String?]] = [
        ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"],
        ["@", "#", "և", "֏", "_", "&", nil, "+", "(", ")"],
        ["`", "\\", "%", "*", "\"", "'", ":", ";", "!", "?"],
        ["/", "~", "[", "]", "{", "}", "<", ">"],
    ]
    let rows = TenColumnLayout().layout(for: .letters, options: opts).rows
    for (row, expected) in zip(rows, hints) {
        let letterKeys = row.keys.filter { if case .letter = $0.action { true } else { false } }
        #expect(letterKeys.map(\.hint) == expected)
        for (k, h) in zip(letterKeys, expected) where h != nil && h != "և" {
            #expect(k.longPress == .immediate(.symbol(h!)))
        }
    }
}
@Test func everyArmenianLetterExceptBareYiwnHasAKey() {
    // U+0561...U+0586 is ա...ֆ; U+0582 (ւ) is reachable only via ու and its alternate
    let typed = Set(allLetterKeys(.letters).map(\.lower).joined().unicodeScalars)
    for v in 0x0561...0x0586 { #expect(typed.contains(Unicode.Scalar(v)!)) }
    #expect(allLetterKeys(.letters).filter { $0.lower == "ւ" }.isEmpty)
}
@Test func specialLetters() {  // owner: ու keeps its key; և is held on ե
    #expect(key("letter.ու").longPress == .menu([.letter(Letter("ւ"))]))
    #expect(key("letter.ու").hint == nil)
    #expect(key("letter.ե").longPress == .immediate(.letter(Letter(lower: "և", title: "Եվ", upper: "ԵՎ"))))
    #expect(!ids(.letters).contains("letter.և"))
    #expect(Letter("ւ").upper == "Ւ")
}
@Test func globeAndDismissAreOptional() {
    #expect(!ids(.letters, opts).contains("nextKeyboard"))
    #expect(
        Set(ids(.letters, LayoutOptions(showsGlobe: true, showsDismiss: true)))
            .isSuperset(of: ["nextKeyboard", "dismissKeyboard"]))
}
@Test(arguments: LetterLayout.allCases) func keyIDsAreUniquePerPage(layout: LetterLayout) {
    for page in Page.allCases {
        let i = ids(page, LayoutOptions(showsGlobe: true, showsDismiss: true), layout)
        #expect(Set(i).count == i.count)
    }
}
@Test func numbersPageMatchesAndroidReference() {
    let rows = TenColumnLayout().layout(for: .numbers, options: opts).rows
    #expect(outputs(rows[0]) == ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"])
    #expect(outputs(rows[1]) == ["@", "#", "֏", "_", "&", "-", "+", "(", ")", "/"])
    #expect(outputs(rows[2]) == ["*", "\"", "'", ":", ";", "!", "?"])
    #expect(rows[2].keys.first!.action == .switchPage(.symbols) && rows[2].keys.last!.action == .backspace)
}
@Test func symbolsPageMatchesAndroidReference() {
    let rows = TenColumnLayout().layout(for: .symbols, options: opts).rows
    #expect(outputs(rows[0]) == ["~", "`", "|", "•", "√", "π", "÷", "×", "¶", "Δ"])
    #expect(outputs(rows[1]) == ["£", "€", "$", "¢", "^", "°", "=", "{", "}", "\\"])
    #expect(outputs(rows[2]) == ["%", "©", "®", "™", "✓", "[", "]"])
    #expect(rows[2].keys.first!.action == .switchPage(.numbers) && rows[2].keys.last!.action == .backspace)
}
private let marks = ["՞", "՜", "՛", "՝", "«", "»", "?", "!", ":", ";"].map(KeyAction.symbol)
@Test func bottomRows() {  // owner: emoji only on letters, no comma there; «Հայերեն» on space is a label
    let globe = LayoutOptions(showsGlobe: true, showsDismiss: false)
    func bottom(_ p: Page) -> [Key] { TenColumnLayout().layout(for: p, options: globe).rows.last!.keys }
    #expect(
        bottom(.letters).map(\.action) == [
            .switchPage(.numbers), .nextKeyboard, .emojiKeyboard, .space, .symbol(","), .returnKey,
        ])
    #expect(bottom(.letters)[4].longPress == .menu([.symbol("։")] + marks))  // owner: `,` beside return
    #expect(
        bottom(.numbers).map(\.action) == [
            .switchPage(.letters), .nextKeyboard, .symbol(","), .space, .symbol("."), .returnKey,
        ])
    #expect(bottom(.numbers)[4].longPress == .menu(marks))
    #expect(
        bottom(.symbols).map(\.action) == [
            .switchPage(.letters), .nextKeyboard, .symbol("<"), .space, .symbol(">"), .returnKey,
        ])
}
@Test func everyPageUsesTheTenColumnGrid() {
    for page in Page.allCases { #expect(TenColumnLayout().layout(for: page, options: opts).columns == 10) }
}
@Test func armenianMarksAreHeldBesideReturn() {
    #expect(Set(everything(.letters)).isSuperset(of: ["։", "՞", "՜", "՛", "՝", "«", "»"]))
    #expect(Set(everything(.numbers)).isSuperset(of: ["՞", "՜", "՛", "՝", "«", "»", "֏"]))
}
/// Every string a page can type: key outputs plus everything held behind them.
func everything(_ page: Page, _ l: LetterLayout = .tenColumns) -> [String] {
    l.layout(for: page, options: opts).rows.flatMap(\.keys).flatMap { k -> [KeyAction] in
        switch k.longPress {
        case .none: [k.action]
        case .immediate(let a): [k.action, a]
        case .menu(let items): [k.action] + items
        }
    }.compactMap { if case .symbol(let s) = $0 { s } else { nil } }
}
// owner: no look-alike variants; 2026-12-08: drop …
@Test(arguments: LetterLayout.allCases) func oneDashAndNoEllipsisAcrossTheKeyboard(layout: LetterLayout) {
    let all = Page.allCases.flatMap { everything($0, layout) }
    for variant in ["֊", "–", "—", "․", "…", "₽"] { #expect(!all.contains(variant)) }
    #expect(all.filter { $0 == "-" }.count == 1)
}
@Test func letterLayoutForwardsToItsKeyboardLayout() {
    for page in Page.allCases {
        #expect(
            LetterLayout.tenColumns.layout(for: page, options: opts)
                == TenColumnLayout().layout(for: page, options: opts))
    }
}
