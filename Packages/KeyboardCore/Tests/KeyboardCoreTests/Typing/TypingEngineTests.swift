import Testing

@testable import KeyboardCore

let a = Letter("ա")
let u = Letter(lower: "ու", title: "Ու", upper: "ՈՒ")
let ev = Letter(lower: "և", title: "Եվ", upper: "ԵՎ")

@Test func lowercaseByDefault() {
    var e = TypingEngine()
    #expect(e.handle(.letter(a), at: 0) == [.insert("ա")])
}
@Test func shiftCapitalisesOneLetterThenReleases() {
    var e = TypingEngine()
    _ = e.handle(.shift, at: 0)
    #expect(e.handle(.letter(u), at: 1) == [.insert("Ու")])
    #expect(e.state.shift == .off)
    #expect(e.handle(.letter(u), at: 2) == [.insert("ու")])
}
@Test func doubleTapLocksAndThirdTapReleases() {
    var e = TypingEngine()
    _ = e.handle(.shift, at: 0)
    _ = e.handle(.shift, at: 0.2)
    #expect(e.state.shift == .locked)
    #expect(e.handle(.letter(ev), at: 1) == [.insert("ԵՎ")])
    #expect(e.handle(.letter(u), at: 2) == [.insert("ՈՒ")])
    #expect(e.state.shift == .locked)
    _ = e.handle(.shift, at: 3)
    #expect(e.state.shift == .off)
}
@Test func slowSecondTapTogglesOff() {
    var e = TypingEngine()
    _ = e.handle(.shift, at: 0)
    _ = e.handle(.shift, at: 0.5)
    #expect(e.state.shift == .off)
}
@Test func letterBetweenShiftTapsResetsDoubleTap() {
    var e = TypingEngine()
    _ = e.handle(.shift, at: 0)
    _ = e.handle(.letter(a), at: 0.1)
    _ = e.handle(.shift, at: 0.2)
    #expect(e.state.shift == .on)
}
@Test func symbolsIgnoreShift() {
    var e = TypingEngine()
    _ = e.handle(.shift, at: 0)
    #expect(e.handle(.symbol("։"), at: 1) == [.insert("։")])
    #expect(e.state.shift == .on)
}
@Test func pageSwitchingAndSpaceReturn() {
    var e = TypingEngine()
    _ = e.handle(.shift, at: 0)
    _ = e.handle(.shift, at: 0.1)
    _ = e.handle(.switchPage(.numbers), at: 1)
    #expect(e.state.page == .numbers)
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
    var e = TypingEngine()
    let k = Key(id: "letter.ու", action: .letter(u), width: .unit)
    #expect(e.label(for: k) == "ու")
    _ = e.handle(.shift, at: 0)
    #expect(e.label(for: k) == "Ու")
}
@Test func pageSwitchAndSpaceLabelsFollowTheAndroidReference() {  // owner, 2026-12-08
    let e = TypingEngine()
    #expect(e.label(for: Key(id: "a", action: .switchPage(.numbers))) == "?123")
    #expect(e.label(for: Key(id: "b", action: .switchPage(.symbols))) == "=\\<")
    #expect(e.label(for: Key(id: "c", action: .switchPage(.letters))) == "ԱԲԳ")
    #expect(e.label(for: Key(id: "space", action: .space)) == "Հայերեն")
}

@Test func menuAndHoldSymbolsLeaveShiftAlone() {  // Review Focus 4
    var e = TypingEngine()
    _ = e.handle(.shift, at: 0)
    #expect(e.handle(.symbol("+"), at: 1) == [.insert("+")])
    #expect(e.state.shift == .on)
    var l = TypingEngine()
    _ = l.handle(.shift, at: 0)
    _ = l.handle(.shift, at: 0.1)  // locked
    #expect(l.handle(.symbol("1"), at: 1) == [.insert("1")])
    #expect(l.state.shift == .locked)
}
@Test func menuLetterFollowsAndReleasesOneShotShift() {  // Review Focus 4
    var e = TypingEngine()
    _ = e.handle(.shift, at: 0)
    #expect(e.handle(.letter(Letter("ւ")), at: 1) == [.insert("Ւ")])
    #expect(e.state.shift == .off)
}
@Test func smileyOpensEmojiPageAndABCClosesIt() {
    var e = TypingEngine()
    #expect(e.handle(.emojiKeyboard, at: 0) == [])
    #expect(e.state.showsEmoji)
    #expect(e.handle(.symbol("😀"), at: 1) == [.insert("😀")])
    _ = e.handle(.switchPage(.letters), at: 2)
    #expect(!e.state.showsEmoji)
    #expect(!KeyAction.emojiKeyboard.isSystemKeyboardSwitch && KeyAction.nextKeyboard.isSystemKeyboardSwitch)
}
@Test func oneBackspaceDeletesTheLetterOuWhole() {  // owner, 2026-12-08: ու is one key, one letter
    for before in ["կու", "Ու", "ԿՈՒ", "ու"] {
        var e = TypingEngine()
        e.contextDidChange(TextContext(before: before, mode: .none))
        #expect(e.handle(.backspace, at: 0) == [.deleteBackward, .deleteBackward], "\(before)")
    }
    var e = TypingEngine()
    e.contextDidChange(TextContext(before: "կւ", mode: .none))
    #expect(e.handle(.backspace, at: 0) == [.deleteBackward])
}
@Test func withASelectionBackspaceDeletesOnlyTheSelection() {
    var e = TypingEngine()
    e.contextDidChange(TextContext(before: "կու", mode: .none, hasSelection: true))
    #expect(e.handle(.backspace, at: 0) == [.deleteBackward])
}
