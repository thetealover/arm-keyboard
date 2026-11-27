import Testing
import KeyboardCore

let ka = Key(id: "a", action: .symbol("a"), width: .unit, alternates: [])
let kb = Key(id: "b", action: .symbol("b"), width: .unit, alternates: [])

@Test func tapCommitsOnLift() {
    var t = TouchTracker()
    #expect(t.began(1, on: ka) == [.highlight(ka)])
    #expect(t.ended(1) == [.commit(ka), .highlight(nil)])
}
@Test func secondFingerCommitsFirstKey() {
    var t = TouchTracker(); _ = t.began(1, on: ka)
    #expect(t.began(2, on: kb) == [.commit(ka), .highlight(kb)])
    #expect(t.ended(1) == [])
    #expect(t.ended(2) == [.commit(kb), .highlight(nil)])
}
@Test func slidingChangesKeyWithoutCommitting() {
    var t = TouchTracker(); _ = t.began(1, on: ka)
    #expect(t.moved(1, to: kb) == [.highlight(kb)])
    #expect(t.ended(1) == [.commit(kb), .highlight(nil)])
}
@Test func cancelNeverCommits() {                               // Review Focus 3
    var t = TouchTracker(); _ = t.began(1, on: ka)
    #expect(t.cancelled(1) == [.highlight(nil)]); #expect(t.activeKey == nil)
    _ = t.began(1, on: ka); _ = t.began(2, on: kb)
    #expect(t.cancelAll() == [.highlight(nil)]); #expect(t.ended(2) == [])
}
@Test func unknownTouchIsIgnored() { var t = TouchTracker(); #expect(t.ended(7) == []); #expect(t.moved(7, to: ka) == []) }

// MARK: Task 8

let ku = Key(id: "letter.ու", action: .letter(Letter(lower: "ու", title: "Ու", upper: "ՈՒ")),
             width: .unit, alternates: [Letter("ւ")])
let space = Key(id: "space", action: .space, width: .flexible, alternates: [])
let backspace = Key(id: "backspace", action: .backspace, width: .units(1.4), alternates: [])

@Test func longPressShowsAlternatesAndCommitsSelection() {
    var t = TouchTracker(); _ = t.began(1, on: ku)
    #expect(t.heldLongEnough(1) == [.showAlternates(ku, [Letter("ւ")])])
    #expect(t.movedOverAlternate(1, index: 0) == [.selectAlternate(0)])
    #expect(t.ended(1) == [.commitLetter(Letter("ւ")), .hideAlternates, .highlight(nil)])
}
@Test func liftingOutsideMenuCommitsNothing() {
    var t = TouchTracker(); _ = t.began(1, on: ku); _ = t.heldLongEnough(1)
    _ = t.movedOverAlternate(1, index: nil)
    #expect(t.ended(1) == [.hideAlternates, .highlight(nil)])
}
@Test func longPressOnPlainKeyDoesNothing() {
    var t = TouchTracker(); _ = t.began(1, on: ka); #expect(t.heldLongEnough(1) == [])
    #expect(t.ended(1) == [.commit(ka), .highlight(nil)])
}
@Test func spaceLongPressStartsCursorDragAndInsertsNoSpace() {
    var t = TouchTracker(); _ = t.began(1, on: space)
    #expect(t.heldLongEnough(1) == [.beginCursorDrag])
    #expect(t.ended(1) == [.endCursorDrag, .highlight(nil)])
}
@Test func staleLongPressTimerIsIgnored() {                     // Review Focus 3
    var t = TouchTracker(); _ = t.began(1, on: ku); _ = t.ended(1)
    #expect(t.heldLongEnough(1) == [])
    _ = t.began(2, on: ku); _ = t.cancelled(2); #expect(t.heldLongEnough(2) == [])
}
@Test func cancelDuringAlternatesHidesMenu() {                  // Review Focus 3
    var t = TouchTracker(); _ = t.began(1, on: ku); _ = t.heldLongEnough(1)
    #expect(t.cancelAll() == [.hideAlternates, .highlight(nil)])
}
@Test func backspaceCommitsOnTouchDownAndNotAgainOnLift() {
    var t = TouchTracker()
    #expect(t.began(1, on: backspace) == [.commit(backspace), .highlight(backspace)])
    #expect(t.ended(1) == [.highlight(nil)])
}
@Test func cancelDuringCursorDragEndsIt() {                     // Review Focus 3
    var t = TouchTracker(); _ = t.began(1, on: space); _ = t.heldLongEnough(1)
    #expect(t.cancelled(1) == [.endCursorDrag, .highlight(nil)])
}
@Test func slidingOnAlternatesOrDragDoesNotChangeKey() {
    var t = TouchTracker(); _ = t.began(1, on: ku); _ = t.heldLongEnough(1)
    #expect(t.moved(1, to: ka) == [])
}
