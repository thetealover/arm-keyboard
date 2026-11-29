import Testing

@testable import KeyboardCore

@MainActor
private func session(_ proxy: FakeTextProxy) -> KeyboardSession {
    KeyboardSession(proxy: proxy, settings: SharedSettings(defaults: nil))
}

@MainActor @Test func capitalisesAtFieldStartAndAfterArmenianFullStop() {
    let proxy = FakeTextProxy()
    var s = session(proxy)
    s.textDidChange()
    _ = s.perform(.letter(Letter("բ")), at: 0)
    #expect(proxy.text == "Բ")
    _ = s.perform(.letter(Letter("ա")), at: 1)
    #expect(proxy.text == "Բա")
    _ = s.perform(.symbol("։"), at: 2)
    _ = s.perform(.space, at: 3)
    _ = s.perform(.letter(Letter("ո")), at: 4)
    #expect(proxy.text == "Բա։ Ո")
}
@MainActor @Test func systemKeysReachTheControllerAndTypeNothing() {
    let proxy = FakeTextProxy()
    var s = session(proxy)
    #expect(s.perform(.nextKeyboard, at: 0) == [.advanceToNextKeyboard])
    #expect(s.perform(.dismissKeyboard, at: 0) == [.dismissKeyboard])
    #expect(proxy.text.isEmpty)
}
@MainActor @Test func returnLabelFollowsTheField() {
    let proxy = FakeTextProxy()
    proxy.returnKind = .send
    #expect(session(proxy).returnLabel == "Ուղարկել")
}
@MainActor @Test func noAutoCapitalInUsernameFields() {
    let proxy = FakeTextProxy()
    proxy.capitalization = .none
    var s = session(proxy)
    s.textDidChange()
    _ = s.perform(.letter(Letter("ա")), at: 0)
    #expect(proxy.text == "ա")
}
@MainActor @Test func emojiPickInsertsAndIsRememberedForTheSession() {
    let proxy = FakeTextProxy()
    var s = session(proxy)
    _ = s.perform(.emojiKeyboard, at: 0)
    _ = s.openEmojiPage()
    #expect(s.pickEmoji("🦒", base: "🦒").frequent == ["🦒"])
    #expect(proxy.text == "🦒")
    _ = s.perform(.switchPage(.letters), at: 1)
    #expect(!s.state.showsEmoji)
}
@MainActor @Test func deleteAndCursorReachTheProxy() {
    let proxy = FakeTextProxy()
    proxy.text = "աբ"
    var s = session(proxy)
    _ = s.perform(.backspace, at: 0)
    #expect(proxy.text == "ա")
    s.moveCursor(by: -1)
    #expect(proxy.cursorMoves == [-1])
}
