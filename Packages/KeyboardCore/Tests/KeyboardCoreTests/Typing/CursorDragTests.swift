import Testing

@testable import KeyboardCore

// Owner, 2026-12-08: dragging on space moves the cursor up and down across lines ended by Return.

@Test func upKeepsTheColumn() {
    var d = CursorDrag(before: "ab\ncd", after: "ef\ng")  // cursor after "cd"
    #expect(d.move(lines: -1) == -3)  // to after "ab"
}
@Test func downKeepsTheColumnOrStopsAtAShorterLineEnd() {
    var d = CursorDrag(before: "ab\ncd", after: "ef\ng")
    #expect(d.move(lines: 1) == 4)  // "ef\ng": to the end of "g"
}
@Test func theColumnSurvivesAShortLineInBetween() {
    var d = CursorDrag(before: "abcd\nx\nabc", after: "d")
    #expect(d.move(lines: -1) == -4)  // to the end of "x"
    #expect(d.move(lines: -1) == -3)  // back to column 3 of "abcd", not 1
}
@Test func sidewaysStepsMoveOneCharacterAndResetTheColumn() {
    var d = CursorDrag(before: "abcd\nx\nabc", after: "d")
    #expect(d.move(lines: -1) == -4)
    #expect(d.move(horizontally: -1) == -1)  // now column 0 of "x"
    #expect(d.move(lines: -1) == -5)  // column 0 of "abcd"
}
@Test func noLineAboveOrBelowMeansNoMove() {
    var d = CursorDrag(before: "abc", after: "def")
    #expect(d.move(lines: -1) == 0)
    #expect(d.move(lines: 1) == 0)
    var none = CursorDrag(before: nil, after: nil)  // a field that shares no text
    #expect(none.move(lines: -1) == 0)
    #expect(none.move(horizontally: 1) == 1)
}
@Test func sidewaysPastTheKnownTextStillMovesButStopsLineMoves() {
    var d = CursorDrag(before: "a\nb", after: "")
    #expect(d.move(horizontally: 1) == 1)  // the host may have more text than it shared
    #expect(d.move(lines: -1) == 0)
}
@Test func offsetsCountUTF16UnitsButColumnsCountCharacters() {
    var d = CursorDrag(before: "a😀b\nc", after: "")
    #expect(d.move(lines: -1) == -5)  // to after "a": "😀b\nc" is 5 UTF-16 units
}
