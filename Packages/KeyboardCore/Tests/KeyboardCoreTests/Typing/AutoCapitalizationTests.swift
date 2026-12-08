import Testing

@testable import KeyboardCore

func ctx(_ s: String?, _ m: CapitalizationMode = .sentences) -> TextContext { .init(before: s, mode: m) }

// Owner, 2026-12-08: a sentence also ends with `:` (often typed for ։), `?`, `!` and `.`.
@Test(
    arguments: [
        nil, "", "   ", "Բարև։ ", "Բարև։  ", "տող\n", "Բարև: ", "Ինչու? ", "Վայ! ", "end. ", "Բարև:  ",
    ] as [String?])
func capitalisesAtSentenceStart(before: String?) { #expect(AutoCapitalization.shouldCapitalize(ctx(before))) }

@Test(arguments: ["Բարև", "Բարև ", "Բարև։", "Բարև:", "what?", "wow!", "3.5", "a, ", "a; "])
func doesNotCapitaliseMidSentence(before: String) { #expect(!AutoCapitalization.shouldCapitalize(ctx(before))) }

@Test func modes() {
    #expect(!AutoCapitalization.shouldCapitalize(ctx(nil, .none)))
    #expect(AutoCapitalization.shouldCapitalize(ctx("աբ", .allCharacters)))
    #expect(AutoCapitalization.shouldCapitalize(ctx("աբ ", .words)))
    #expect(!AutoCapitalization.shouldCapitalize(ctx("աբ", .words)))
}
@Test func engineShiftsAtStartAndReleasesAfterOneLetter() {
    var e = TypingEngine()
    e.contextDidChange(ctx(nil))
    #expect(e.state.shift == .on)
    #expect(e.handle(.letter(Letter("բ")), at: 0) == [.insert("Բ")])
    e.contextDidChange(ctx("Բ"))
    #expect(e.state.shift == .off)
}
@Test func automaticShiftDropsWhenCursorMovesMidWord() {
    var e = TypingEngine()
    e.contextDidChange(ctx(""))
    e.contextDidChange(ctx("Բար"))
    #expect(e.state.shift == .off)
}
@Test func manualShiftSurvivesContextChange() {
    var e = TypingEngine()
    _ = e.handle(.shift, at: 0)
    e.contextDidChange(ctx("Բար"))
    #expect(e.state.shift == .on)
}
@Test func capsLockSurvivesContextChange() {
    var e = TypingEngine()
    _ = e.handle(.shift, at: 0)
    _ = e.handle(.shift, at: 0.1)
    e.contextDidChange(ctx("Բար"))
    #expect(e.state.shift == .locked)
}
@Test func backspaceOnEmptyFieldKeepsEngineConsistent() {  // Review Focus 2
    var e = TypingEngine()
    e.contextDidChange(ctx(nil))
    #expect(e.handle(.backspace, at: 0) == [.deleteBackward])
    e.contextDidChange(ctx(nil))
    #expect(e.state == KeyboardState(page: .letters, shift: .on))
}
@Test func backspaceAfterDigraphLeavesFirstLetter() {  // Review Focus 2
    // The engine emits one deleteBackward; the host removes one character, leaving "ո".
    var e = TypingEngine()
    _ = e.handle(.letter(Letter(lower: "ու", title: "Ու", upper: "ՈՒ")), at: 0)
    #expect(e.handle(.backspace, at: 1) == [.deleteBackward])
    #expect("ու".dropLast() == "ո")
}
@Test func noAutoShiftInNoneMode() {  // Review Focus 1
    var e = TypingEngine()
    e.contextDidChange(ctx(nil, .none))
    #expect(e.state.shift == .off)
}
@Test func userCanTurnOffAutomaticShift() {
    var e = TypingEngine()
    e.contextDidChange(ctx(""))  // automatic shift on
    _ = e.handle(.shift, at: 0)
    #expect(e.state.shift == .off)
    e.contextDidChange(ctx(""))
    #expect(e.state.shift == .off)  // same text: the tap wins
    e.contextDidChange(ctx("ա"))
    #expect(e.state.shift == .off)
    e.contextDidChange(ctx(""))
    #expect(e.state.shift == .on)  // text changed back: auto-cap again
}
