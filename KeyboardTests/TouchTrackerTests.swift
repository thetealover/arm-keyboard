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
