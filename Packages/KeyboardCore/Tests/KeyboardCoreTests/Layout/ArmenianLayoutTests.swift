import Testing

@testable import KeyboardCore

let opts = LayoutOptions(showsGlobe: false, showsDismiss: false)

private func rows(_ page: Page, _ o: LayoutOptions = opts) -> [KeyRow] {
    ArmenianLayout.layout(for: page, options: o).rows
}
private func allKeys(_ page: Page, _ o: LayoutOptions = opts) -> [Key] { rows(page, o).flatMap(\.keys) }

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
func ids(_ page: Page, _ o: LayoutOptions = opts) -> [String] { allKeys(page, o).map(\.id) }
func key(_ id: String, _ page: Page = .letters) -> Key { allKeys(page).first { $0.id == id }! }
func allLetterKeys(_ page: Page) -> [Letter] {
    allKeys(page).compactMap { if case .letter(let l) = $0.action { l } else { nil } }
}

@Test func lettersPageMatchesReference() {
    let rows = ArmenianLayout.layout(for: .letters, options: opts).rows
    #expect(rows.count == 5)
    #expect(lowers(rows[0]) == ["է", "թ", "փ", "ձ", "ջ", "և", "ր", "չ", "ճ", "ժ", "շ"])
    #expect(lowers(rows[1]) == ["ք", "ո", "ե", "ռ", "տ", "ը", "ու", "ի", "օ", "պ", "խ"])
    #expect(outputs(rows[2]) == ["ա", "ս", "դ", "ֆ", "գ", "հ", "յ", "կ", "լ", ",", "։"])
    #expect(lowers(rows[3]) == ["զ", "ղ", "ց", "վ", "բ", "ն", "մ", "ծ"])
}
@Test func everyArmenianLetterExceptBareYiwnHasAKey() {
    // U+0561...U+0586 is ա...ֆ; U+0582 (ւ) is reachable only via ու and its alternate
    let typed = Set(allLetterKeys(.letters).map(\.lower).joined().unicodeScalars)
    for v in 0x0561...0x0586 { #expect(typed.contains(Unicode.Scalar(v)!)) }
    #expect(allLetterKeys(.letters).filter { $0.lower == "ւ" }.isEmpty)
}
@Test func specialLetters() {
    #expect(key("letter.և").action == .letter(Letter(lower: "և", title: "Եվ", upper: "ԵՎ")))
    #expect(key("letter.ու").longPress == .menu([.letter(Letter("ւ"))]))
    #expect(Letter("ւ").upper == "Ւ")
}
@Test func globeAndDismissAreOptional() {
    #expect(!ids(.letters, opts).contains("nextKeyboard"))
    #expect(
        Set(ids(.letters, LayoutOptions(showsGlobe: true, showsDismiss: true)))
            .isSuperset(of: ["nextKeyboard", "dismissKeyboard"]))
}
@Test func keyIDsAreUniquePerPage() {
    for page in Page.allCases {
        let i = ids(page, opts)
        #expect(Set(i).count == i.count)
    }
}
@Test func numbersPageHasArmenianMarks() {
    #expect(Set(outputs(.numbers)).isSuperset(of: ["՞", "՜", "՛", "՝", "«", "»"]))
    #expect(Set(outputs(.symbols)).isSuperset(of: ["֏"]))
}

@Test func topRowHoldsDigitsAndShaHoldsMinusPlus() {
    let row = ArmenianLayout.layout(for: .letters, options: opts).rows[0].keys
    for (k, d) in zip(row.prefix(10), ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"]) {
        #expect(k.longPress == .immediate(.symbol(d)))
        #expect(k.hint == d)
    }
    #expect(row[10].longPress == .menu([.symbol("-"), .symbol("+")]))
    #expect(row[10].hint == "-+")
}
@Test func periodMenuOnEveryPage() {
    let marks = ["՞", "՜", "՛", "՝", "«", "»", "?", "!", ":", ";", "…"].map(KeyAction.symbol)
    for page in Page.allCases { #expect(key("period", page).longPress == .menu(marks)) }
}
@Test func emojiKeySitsLeftOfSpace() {
    let globe = LayoutOptions(showsGlobe: true, showsDismiss: false)
    for page in Page.allCases {
        let bottom = ArmenianLayout.layout(for: page, options: globe).rows.last!.keys.map(\.id)
        #expect(Array(bottom.dropFirst()) == ["nextKeyboard", "emojiKeyboard", "space", "period", "return"])
    }
}
@Test func menHoldsQuestionMarkAndTsaHoldsExclamation() {  // owner
    #expect(key("letter.մ").longPress == .immediate(.symbol("?")))
    #expect(key("letter.մ").hint == "?")
    #expect(key("letter.ծ").longPress == .immediate(.symbol("!")))
    #expect(key("letter.ծ").hint == "!")
}
@Test func numberPagesUseTheLetterGrid() {
    for page in [Page.numbers, .symbols] { #expect(ArmenianLayout.layout(for: page, options: opts).columns == 11) }
}
@Test func oneDashKeyHoldsTheOtherDashesAndCurrenciesTakeTheirPlace() {
    let row = ArmenianLayout.layout(for: .numbers, options: opts).rows[1]
    #expect(outputs(row) == ["՞", "՜", "՛", "՝", "«", "»", "(", ")", "₽", "£"])
    #expect(!outputs(.numbers).contains("֊") && !outputs(.numbers).contains("—"))
}
@Test func digitsSitUnderTheirLettersWithDashUnderSha() {  // owner: 1 where է is … 0 where ժ is, - where շ is
    let top = ArmenianLayout.layout(for: .numbers, options: opts).rows[0]
    #expect(outputs(top) == ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-"])
    #expect(key("symbol.-", .numbers).longPress == LongPress.none)
    #expect(outputs(.numbers).filter { $0 == "-" }.count == 1)
    #expect(
        outputs(ArmenianLayout.layout(for: .numbers, options: opts).rows[2]) == [".", ",", ":", ";", "?", "!", "+"])
}
/// Every string a page can type: key outputs plus everything held behind them.
private func everything(_ page: Page) -> [String] {
    ArmenianLayout.layout(for: page, options: opts).rows.flatMap(\.keys).flatMap { k -> [KeyAction] in
        switch k.longPress {
        case .none: [k.action]
        case .immediate(let a): [k.action, a]
        case .menu(let items): [k.action] + items
        }
    }.compactMap { if case .symbol(let s) = $0 { s } else { nil } }
}
@Test func oneDashAndOneEllipsisAcrossTheKeyboard() {  // owner: no look-alike variants
    let all = Page.allCases.flatMap(everything)
    for variant in ["֊", "–", "—", "․"] { #expect(!all.contains(variant)) }
    for page in Page.allCases { #expect(everything(page).filter { $0 == "…" }.count == 1) }  // the shared . menu
}
