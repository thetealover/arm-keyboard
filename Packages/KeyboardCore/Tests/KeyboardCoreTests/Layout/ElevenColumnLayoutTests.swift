import Testing

@testable import KeyboardCore

// Owner, 2026-12-08: the second letters layout, from an 11-column iPhone screenshot.
private let eleven = ElevenColumnLayout()
private func letterRows(_ o: LayoutOptions = opts) -> [KeyRow] { eleven.layout(for: .letters, options: o).rows }
private func elevenKey(_ id: String) -> Key { letterRows().flatMap(\.keys).first { $0.id == id }! }

@Test func elevenColumnLettersMatchTheScreenshot() {
    let rows = letterRows()
    #expect(eleven.layout(for: .letters, options: opts).columns == 11)
    #expect(rows.count == 5)
    #expect(outputs(rows[0]) == ["է", "թ", "փ", "ձ", "ջ", "և", "ր", "չ", "ճ", "ժ", "շ"])
    #expect(outputs(rows[1]) == ["ք", "ո", "ե", "ռ", "տ", "ը", "ու", "ի", "օ", "պ", "խ"])
    #expect(outputs(rows[2]) == ["ա", "ս", "դ", "ֆ", "գ", "հ", "յ", "կ", "լ", ",", "։"])
    #expect(rows[3].keys.first!.action == .shift && rows[3].keys.last!.action == .backspace)
    #expect(outputs(rows[3]) == ["զ", "ղ", "ց", "վ", "բ", "ն", "մ", "ծ"])
    #expect(rows[3].keys.first!.width == .units(1.4) && rows[3].keys.last!.width == .units(1.4))
}
@Test func elevenColumnHolds() {
    let rows = letterRows()
    let digits = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"]
    #expect(rows[0].keys.prefix(10).map(\.hint) == digits)
    #expect(rows[0].keys.prefix(10).map(\.longPress) == digits.map { .immediate(.symbol($0)) })
    #expect(rows[0].keys[10].longPress == .none && rows[0].keys[10].hint == nil)  // owner: շ holds nothing
    #expect(elevenKey("letter.ու").longPress == .menu([.letter(Letter("ւ"))]))
    #expect(elevenKey("letter.ու").hint == nil)
    #expect(elevenKey("letter.ե").longPress == .none && elevenKey("letter.ե").hint == nil)
    #expect(elevenKey("letter.և").action == .letter(Letter(lower: "և", title: "Եվ", upper: "ԵՎ")))
    #expect(elevenKey("comma").longPress == .none)
    #expect(elevenKey("fullStop").longPress == .menu(KeyBuilders.fullStopMenu))
    #expect(elevenKey("fullStop").hint == nil)
    #expect(elevenKey("letter.մ").longPress == .immediate(.symbol("?")) && elevenKey("letter.մ").hint == "?")
    #expect(elevenKey("letter.ծ").longPress == .immediate(.symbol("!")) && elevenKey("letter.ծ").hint == "!")
    // Everything else in rows 2–4 holds nothing.
    let held: Set = ["letter.ու", "fullStop", "letter.մ", "letter.ծ"]
    for k in rows[1...3].flatMap(\.keys) where !held.contains(k.id) { #expect(k.longPress == .none) }
}
@Test func elevenColumnBottomRowHasNothingBesideReturn() {
    let bottom = letterRows(LayoutOptions(showsGlobe: true, showsDismiss: true)).last!.keys
    #expect(
        bottom.map(\.action) == [
            .switchPage(.numbers), .nextKeyboard, .emojiKeyboard, .space, .returnKey, .dismissKeyboard,
        ])
}
@Test func everyArmenianLetterHasAKeyInElevenColumns() {
    let letters = letterRows().flatMap(\.keys).compactMap { if case .letter(let l) = $0.action { l } else { nil } }
    let typed = Set(letters.map(\.lower).joined().unicodeScalars)
    for v in 0x0561...0x0586 { #expect(typed.contains(Unicode.Scalar(v)!)) }
    #expect(letters.contains { $0.lower == "և" })
    #expect(!letters.contains { $0.lower == "ւ" })  // reachable through ու
}
// Owner, 2026-12-08: the 11-column layout has its own 123 page, from a screenshot; #+= stays shared.
@Test func elevenColumnNumbersPageMatchesTheScreenshot() {
    let page = eleven.layout(for: .numbers, options: opts)
    let rows = page.rows
    #expect(page.columns == 10 && rows.count == 4)
    #expect(outputs(rows[0]) == ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"])
    #expect(outputs(rows[1]) == ["՝", "՞", "՜", "՛", "(", ")", "«", "»", "@", "\""])
    #expect(outputs(rows[2]) == [".", ",", "?", "!", "-", "։"])
    #expect(rows[2].keys.first!.action == .switchPage(.symbols) && rows[2].keys.last!.action == .backspace)
    #expect(rows.flatMap(\.keys).allSatisfy { $0.longPress == .none && $0.hint == nil })
    let bottom = eleven.layout(for: .numbers, options: LayoutOptions(showsGlobe: true, showsDismiss: true)).rows.last!
    #expect(
        bottom.keys.map(\.action) == [
            .switchPage(.letters), .nextKeyboard, .emojiKeyboard, .space, .returnKey, .dismissKeyboard,
        ])
}
@Test func symbolsPageIsSharedByEveryLayout() {
    #expect(
        LetterLayout.elevenColumns.layout(for: .symbols, options: opts)
            == LetterLayout.tenColumns.layout(for: .symbols, options: opts))
}
