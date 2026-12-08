import Testing

@testable import KeyboardCore

let ka = Key(id: "a", action: .symbol("a"), width: .unit)
let kb = Key(id: "b", action: .symbol("b"), width: .unit)

@Test func tapCommitsOnLift() {
    var t = TouchTracker()
    #expect(t.began(1, on: ka) == [.highlight(ka)])
    #expect(t.ended(1) == [.commit(ka), .highlight(nil)])
}
@Test func secondFingerCommitsFirstKey() {
    var t = TouchTracker()
    _ = t.began(1, on: ka)
    #expect(t.began(2, on: kb) == [.commit(ka), .highlight(kb)])
    #expect(t.ended(1) == [])
    #expect(t.ended(2) == [.commit(kb), .highlight(nil)])
}
@Test func slidingChangesKeyWithoutCommitting() {
    var t = TouchTracker()
    _ = t.began(1, on: ka)
    #expect(t.moved(1, to: kb) == [.highlight(kb)])
    #expect(t.ended(1) == [.commit(kb), .highlight(nil)])
}
@Test func cancelNeverCommits() {  // Review Focus 3
    var t = TouchTracker()
    _ = t.began(1, on: ka)
    #expect(t.cancelled(1) == [.highlight(nil)])
    #expect(t.activeKey == nil)
    _ = t.began(1, on: ka)
    _ = t.began(2, on: kb)
    #expect(t.cancelAll() == [.highlight(nil)])
    #expect(t.ended(2) == [])
}
@Test func unknownTouchIsIgnored() {
    var t = TouchTracker()
    #expect(t.ended(7) == [])
    #expect(t.moved(7, to: ka) == [])
}

// MARK: Task 8

let ku = Key(
    id: "letter.ու", action: .letter(Letter(lower: "ու", title: "Ու", upper: "ՈՒ")),
    width: .unit, longPress: .menu([.letter(Letter("ւ"))]))
let space = Key(id: "space", action: .space, width: .flexible)
let backspace = Key(id: "backspace", action: .backspace, width: .units(1.4))

@Test func longPressShowsAlternatesAndCommitsSelection() {
    var t = TouchTracker()
    _ = t.began(1, on: ku)
    #expect(t.heldLongEnough(1) == [.showAlternates(ku, [.letter(Letter("ւ"))])])
    #expect(t.movedOverAlternate(1, index: 0) == [.selectAlternate(0)])
    #expect(t.ended(1) == [.commitAlternate(.letter(Letter("ւ"))), .hideAlternates, .highlight(nil)])
}
@Test func liftingOutsideMenuCommitsNothing() {
    var t = TouchTracker()
    _ = t.began(1, on: ku)
    _ = t.heldLongEnough(1)
    _ = t.movedOverAlternate(1, index: nil)
    #expect(t.ended(1) == [.hideAlternates, .highlight(nil)])
}
@Test func longPressOnPlainKeyDoesNothing() {
    var t = TouchTracker()
    _ = t.began(1, on: ka)
    #expect(t.heldLongEnough(1) == [])
    #expect(t.ended(1) == [.commit(ka), .highlight(nil)])
}
@Test func spaceLongPressStartsCursorDragAndInsertsNoSpace() {
    var t = TouchTracker()
    _ = t.began(1, on: space)
    #expect(t.heldLongEnough(1) == [.beginCursorDrag])
    #expect(t.ended(1) == [.endCursorDrag, .highlight(nil)])
}
@Test func staleLongPressTimerIsIgnored() {  // Review Focus 3
    var t = TouchTracker()
    _ = t.began(1, on: ku)
    _ = t.ended(1)
    #expect(t.heldLongEnough(1) == [])
    _ = t.began(2, on: ku)
    _ = t.cancelled(2)
    #expect(t.heldLongEnough(2) == [])
}
@Test func cancelDuringAlternatesHidesMenu() {  // Review Focus 3
    var t = TouchTracker()
    _ = t.began(1, on: ku)
    _ = t.heldLongEnough(1)
    #expect(t.cancelAll() == [.hideAlternates, .highlight(nil)])
}
@Test func backspaceCommitsOnTouchDownAndNotAgainOnLift() {
    var t = TouchTracker()
    #expect(t.began(1, on: backspace) == [.commit(backspace), .highlight(backspace)])
    #expect(t.ended(1) == [.highlight(nil)])
}
@Test func cancelDuringCursorDragEndsIt() {  // Review Focus 3
    var t = TouchTracker()
    _ = t.began(1, on: space)
    _ = t.heldLongEnough(1)
    #expect(t.cancelled(1) == [.endCursorDrag, .highlight(nil)])
}
@Test func slidingOnAlternatesOrDragDoesNotChangeKey() {
    var t = TouchTracker()
    _ = t.began(1, on: ku)
    _ = t.heldLongEnough(1)
    #expect(t.moved(1, to: ka) == [])
}

// MARK: Revisions — digit holds, system-switch keys, highlight ownership

let k1 = Key(id: "letter.է", action: .letter(Letter("է")), longPress: .immediate(.symbol("1")), hint: "1")
let kSha = Key(
    id: "letter.շ", action: .letter(Letter("շ")), longPress: .menu([.symbol("-"), .symbol("+")]), hint: "-+")
let globe = Key(id: "nextKeyboard", action: .nextKeyboard, width: .units(1.2))

@Test func holdTypesDigitAndLiftAddsNothing() {
    var t = TouchTracker()
    _ = t.began(1, on: k1)
    #expect(t.heldLongEnough(1) == [.commitAlternate(.symbol("1")), .showHeldOutput(.symbol("1"))])
    #expect(t.moved(1, to: ka) == [])
    #expect(t.ended(1) == [.highlight(nil)])
}
@Test func rolloverBeforeHoldTypesLetterNotDigit() {  // Review Focus 1
    var t = TouchTracker()
    _ = t.began(1, on: k1)
    #expect(t.began(2, on: ka) == [.commit(k1), .highlight(ka)])
    #expect(t.heldLongEnough(1) == [])
}
@Test func shaMenuCommitsChosenSymbol() {
    var t = TouchTracker()
    _ = t.began(1, on: kSha)
    #expect(t.heldLongEnough(1) == [.showAlternates(kSha, [.symbol("-"), .symbol("+")])])
    _ = t.movedOverAlternate(1, index: 1)
    #expect(t.ended(1) == [.commitAlternate(.symbol("+")), .hideAlternates, .highlight(nil)])
}
@Test func systemSwitchKeysNeverCommit() {  // Review Focus 5
    var t = TouchTracker()
    #expect(t.began(1, on: globe) == [.highlight(globe)])
    #expect(t.heldLongEnough(1) == [])
    #expect(t.ended(1) == [.highlight(nil)])
    _ = t.began(1, on: globe)
    #expect(t.began(2, on: ka) == [.highlight(ka)])
    #expect(t.ended(1) == [])
    #expect(t.ended(2) == [.commit(ka), .highlight(nil)])
}
@Test func liftingOlderTouchKeepsNewerHighlight() {  // Review Focus 2
    var t = TouchTracker()
    _ = t.began(1, on: backspace)
    _ = t.began(2, on: ka)
    #expect(t.ended(1) == [])
    #expect(t.activeKey == ka)
    #expect(t.ended(2) == [.commit(ka), .highlight(nil)])
}
@Test func aFingerOutsideTheKeysRollsOverThePendingKey() {  // final review I-4: a tap on the suggestion bar
    var t = TouchTracker()
    _ = t.began(1, on: ka)
    #expect(t.rollOver() == [.commit(ka)])
    #expect(t.rollOver() == [])
    #expect(t.ended(1) == [.highlight(nil)])
}
