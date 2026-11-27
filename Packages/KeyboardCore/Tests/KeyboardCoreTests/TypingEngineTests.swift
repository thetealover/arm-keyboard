import Testing
@testable import KeyboardCore

let a = Letter("ա"); let u = Letter(lower: "ու", title: "Ու", upper: "ՈՒ")
let ev = Letter(lower: "և", title: "Եվ", upper: "ԵՎ")

@Test func lowercaseByDefault() {
    var e = TypingEngine(); #expect(e.handle(.letter(a), at: 0) == [.insert("ա")])
}
@Test func shiftCapitalisesOneLetterThenReleases() {
    var e = TypingEngine(); _ = e.handle(.shift, at: 0)
    #expect(e.handle(.letter(u), at: 1) == [.insert("Ու")])
    #expect(e.state.shift == .off)
    #expect(e.handle(.letter(u), at: 2) == [.insert("ու")])
}
@Test func doubleTapLocksAndThirdTapReleases() {
    var e = TypingEngine(); _ = e.handle(.shift, at: 0); _ = e.handle(.shift, at: 0.2)
    #expect(e.state.shift == .locked)
    #expect(e.handle(.letter(ev), at: 1) == [.insert("ԵՎ")])
    #expect(e.handle(.letter(u), at: 2) == [.insert("ՈՒ")])
    #expect(e.state.shift == .locked)
    _ = e.handle(.shift, at: 3); #expect(e.state.shift == .off)
}
@Test func slowSecondTapTogglesOff() {
    var e = TypingEngine(); _ = e.handle(.shift, at: 0); _ = e.handle(.shift, at: 0.5)
    #expect(e.state.shift == .off)
}
@Test func letterBetweenShiftTapsResetsDoubleTap() {
    var e = TypingEngine(); _ = e.handle(.shift, at: 0); _ = e.handle(.letter(a), at: 0.1)
    _ = e.handle(.shift, at: 0.2); #expect(e.state.shift == .on)
}
@Test func symbolsIgnoreShift() {
    var e = TypingEngine(); _ = e.handle(.shift, at: 0)
    #expect(e.handle(.symbol("։"), at: 1) == [.insert("։")]); #expect(e.state.shift == .on)
}
@Test func pageSwitchingAndSpaceReturn() {
    var e = TypingEngine(); _ = e.handle(.shift, at: 0); _ = e.handle(.shift, at: 0.1)
    _ = e.handle(.switchPage(.numbers), at: 1); #expect(e.state.page == .numbers)
    #expect(e.handle(.space, at: 2) == [.insert(" ")])
    #expect(e.state == KeyboardState(page: .letters, shift: .locked))
}
@Test func passThroughActions() {
    var e = TypingEngine()
    #expect(e.handle(.backspace, at: 0) == [.deleteBackward])
    #expect(e.handle(.returnKey, at: 0) == [.insert("\n")])
    #expect(e.handle(.nextKeyboard, at: 0) == [.advanceToNextKeyboard])
    #expect(e.handle(.dismissKeyboard, at: 0) == [.dismissKeyboard])
}
@Test func labelsFollowShift() {
    var e = TypingEngine(); let k = Key(id: "letter.ու", action: .letter(u), width: .unit, alternates: [])
    #expect(e.label(for: k) == "ու"); _ = e.handle(.shift, at: 0); #expect(e.label(for: k) == "Ու")
}

@Test func handleLetterBehavesLikeLetterAction() {
    var viaAction = TypingEngine(); var viaLetter = TypingEngine()
    _ = viaAction.handle(.shift, at: 0); _ = viaLetter.handle(.shift, at: 0)
    #expect(viaLetter.handle(letter: u, at: 1) == viaAction.handle(.letter(u), at: 1))
    #expect(viaLetter.state == viaAction.state)
    #expect(viaLetter.state.shift == .off)
}
