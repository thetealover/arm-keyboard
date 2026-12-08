import Testing

@testable import KeyboardCore

@Test func currentWordIsTheRunOfLettersBeforeTheCursor() {
    #expect(ArmenianWord.current(before: "Բարև բար", after: "") == TypedWord(text: "բար", letters: "բար"))
    #expect(ArmenianWord.current(before: "ok ինչո՞", after: nil) == TypedWord(text: "ինչո՞", letters: "ինչո"))
    #expect(ArmenianWord.current(before: "բարև ", after: "") == nil)
    #expect(ArmenianWord.current(before: "abc", after: "") == nil)
    #expect(ArmenianWord.current(before: nil, after: nil) == nil)
    #expect(ArmenianWord.current(before: "x-բար", after: "") == TypedWord(text: "բար", letters: "բար"))
}
@Test func cursorInsideAWordHasNoCurrentWord() {
    #expect(ArmenianWord.current(before: "բար", after: "և") == nil)
    #expect(ArmenianWord.current(before: "բար", after: " ընկեր") != nil)
}
@Test func foldingLowercasesAndSpellsOutEv() {
    #expect(ArmenianWord.folded("Երևան") == "երեվան")
    #expect(ArmenianWord.folded("ԵՎ") == "եվ")
}
@Test func caseUsesTheKeyboardsForms() {
    #expect(ArmenianWord.capitalizedFirst("և") == "Եվ")
    #expect(ArmenianWord.capitalizedFirst("ուր") == "Ուր")
    #expect(ArmenianWord.allCapitals("արև") == "ԱՐԵՎ")
    #expect(ArmenianWord.matchCase("բարև", typed: "Բա", capsLock: false) == "Բարև")
    #expect(ArmenianWord.matchCase("բարև", typed: "ԲԱ", capsLock: false) == "ԲԱՐԵՎ")
    #expect(ArmenianWord.matchCase("բարև", typed: "Բ", capsLock: true) == "ԲԱՐԵՎ")
    #expect(ArmenianWord.matchCase("Երևան", typed: "եր", capsLock: false) == "Երևան")
}
@Test func aMarkRightAfterTheCursorMeansInsideAWord() {  // ինչո|՞ւ
    #expect(ArmenianWord.current(before: "ինչո", after: "՞ւ") == nil)
    #expect(ArmenianWord.current(before: "ինչո", after: "՞") == nil)
}
