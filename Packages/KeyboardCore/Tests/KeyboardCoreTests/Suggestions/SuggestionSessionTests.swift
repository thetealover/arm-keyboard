import Foundation
import Testing

@testable import KeyboardCore

private func writable() -> UserDefaults { UserDefaults(suiteName: "test.\(UUID().uuidString)")! }

/// A session with a small list. The list's order is բարև, բարի, բարձր, so a learned բարձր shows up first.
@MainActor
private func suggesting(_ proxy: FakeTextProxy, settings: SharedSettings = SharedSettings(defaults: writable()))
    -> KeyboardSession
{
    let s = KeyboardSession(proxy: proxy, settings: settings)
    s.setWordList(WordList(words: ["բարև", "բարի", "բարձր", "ինչու"]))
    return s
}

/// A field with "x " before the cursor and no auto-capitals, so typed letters stay lowercase.
@MainActor
private func plainField() -> FakeTextProxy {
    let proxy = FakeTextProxy()
    proxy.capitalization = .none
    proxy.text = "x "
    return proxy
}

@MainActor
private func type(_ s: KeyboardSession, _ text: String) {
    for c in text { _ = s.perform(.letter(Letter(String(c))), at: 0) }
}

@Test func slotsPutTheBestInTheMiddle() {
    #expect(SuggestionBar.slots(["ա", "բ", "գ"]) == ["բ", "ա", "գ"])
    #expect(SuggestionBar.slots(["ա", "բ"]) == ["բ", "ա", nil])
    #expect(SuggestionBar.slots(["ա"]) == [nil, "ա", nil])
    #expect(SuggestionBar.slots([]) == [nil, nil, nil])
}
@MainActor @Test func typingShowsCompletionsInTheTypedCase() {
    let proxy = FakeTextProxy()  // field start: auto-capital
    let s = suggesting(proxy)
    s.textDidChange()
    type(s, "բար")
    #expect(proxy.text == "Բար")
    #expect(s.suggestions == ["Բարև", "Բարի", "Բարձր"])
}
@MainActor @Test func pickReplacesTheTypedLettersAndAddsASpace() {
    let proxy = plainField()
    let s = suggesting(proxy)
    type(s, "բար")
    s.pickSuggestion("բարև")
    #expect(proxy.text == "x բարև ")
    #expect(s.suggestions == [])
}
@MainActor @Test func punctuationAfterAPickTakesTheSpace() {
    let proxy = plainField()
    let s = suggesting(proxy)
    type(s, "բար")
    s.pickSuggestion("բարև")
    _ = s.perform(.symbol("։"), at: 0)
    #expect(proxy.text == "x բարև։")

    let other = plainField()
    let t = suggesting(other)
    type(t, "բար")
    t.pickSuggestion("բարև")
    type(t, "ա")
    _ = t.perform(.symbol("։"), at: 0)
    #expect(other.text == "x բարև ա։")
}
@MainActor @Test func pickDeletesMarksInsideTheTypedWord() {
    let proxy = plainField()
    proxy.text = "ինչո՞"
    let s = suggesting(proxy)
    s.textDidChange()
    #expect(s.suggestions == ["ինչու"])
    s.pickSuggestion("ինչու")
    #expect(proxy.text == "ինչու ")
}
@MainActor @Test func pickSurvivesHostReportingEachEdit() {
    let proxy = plainField()
    let s = suggesting(proxy)
    proxy.onEdit = { [unowned s] in s.textDidChange() }
    type(s, "բար")
    s.pickSuggestion("բարև")
    _ = s.perform(.symbol(","), at: 0)
    #expect(proxy.text == "x բարև,")
}
@MainActor @Test func nilContextShowsNothingAndLearnsNothing() {
    let proxy = plainField()
    proxy.givesContext = false
    let s = suggesting(proxy)
    type(s, "բարձր")
    #expect(s.suggestions == [])
    _ = s.perform(.space, at: 0)
    proxy.givesContext = true
    proxy.text = "x "
    type(s, "բար")
    #expect(s.suggestions.first == "բարև")
}
@MainActor @Test func noSuggestionsOrLearningWhereTheFieldSaysNo() {
    let proxy = plainField()
    proxy.autocorrectionDisabled = true
    let s = suggesting(proxy)
    type(s, "բար")
    #expect(s.suggestions == [])

    proxy.autocorrectionDisabled = false
    proxy.spellCheckingDisabled = true
    type(s, "ձր")
    _ = s.perform(.space, at: 0)
    type(s, "բար")
    #expect(s.suggestions.first == "բարև")  // shown, but բարձր was not learned
    proxy.spellCheckingDisabled = false
}
@MainActor @Test func aFinishedWordIsLearnedAndRanksFirst() {
    let proxy = plainField()
    let s = suggesting(proxy)
    type(s, "բարձր")
    _ = s.perform(.space, at: 0)
    type(s, "բար")
    #expect(s.suggestions.first == "բարձր")
}
@MainActor @Test func aPickedWordIsLearned() {
    let proxy = plainField()
    let s = suggesting(proxy)
    type(s, "բար")
    s.pickSuggestion("բարձր")
    type(s, "բար")
    #expect(s.suggestions.first == "բարձր")
}
@MainActor @Test func theLastWordOfAMessageIsLearnedWhenTheHostClearsTheField() {
    let proxy = plainField()
    let s = suggesting(proxy)
    type(s, "բարձր")
    proxy.text = ""  // the app's Send button
    s.textDidChange()
    type(s, "բար")
    #expect(s.suggestions.first == "բարձր")
}
@MainActor @Test func aBackspacedOrMovedAwayWordIsNotLearned() {
    let proxy = plainField()
    let s = suggesting(proxy)
    type(s, "բարձր")
    _ = s.perform(.backspace, at: 0)
    proxy.text = ""
    s.textDidChange()
    type(s, "բար")
    #expect(s.suggestions.first == "բարև")

    proxy.text = "x "
    type(s, "բարձր")
    proxy.text = "բարձր ok"  // the user moved on in the field
    s.textDidChange()
    proxy.text = ""
    s.textDidChange()
    type(s, "բար")
    #expect(s.suggestions.first == "բարև")
}
@MainActor @Test func aCapitalInsideASentenceMarksAName() {
    let proxy = plainField()
    proxy.capitalization = .sentences
    let s = suggesting(proxy)
    s.textDidChange()
    for _ in 0..<3 {
        _ = s.perform(.shift, at: 0)
        type(s, "արամ")
        _ = s.perform(.space, at: 0)
    }
    #expect(proxy.text == "x Արամ Արամ Արամ ")  // mid-sentence: the capitals came from shift
    type(s, "ար")
    #expect(s.suggestions.first == "Արամ")
}
@MainActor @Test func wordsTheKeyboardDidNotTypeAreNotLearned() {  // final review I-3
    let proxy = plainField()
    let s = suggesting(proxy)
    proxy.text = "x բարձր"  // pasted, dictated or already in the field
    s.textDidChange()
    _ = s.perform(.space, at: 0)
    type(s, "բար")
    #expect(s.suggestions.first == "բարև")
}
@MainActor @Test func suggestionsOffShowsNothing() {
    let settings = SharedSettings(defaults: writable())
    settings.wordSuggestions = false
    let proxy = plainField()
    let s = suggesting(proxy, settings: settings)
    type(s, "բար")
    #expect(s.suggestions == [])
}
@MainActor @Test func theEmojiPageShowsNothing() {
    let proxy = plainField()
    let s = suggesting(proxy)
    type(s, "բար")
    _ = s.perform(.emojiKeyboard, at: 0)
    #expect(s.suggestions == [])
}
@MainActor @Test func keysThatDoNotEditKeepThePendingWord() {
    let proxy = plainField()
    let s = suggesting(proxy)
    type(s, "բարձր")
    _ = s.perform(.shift, at: 0)
    _ = s.perform(.switchPage(.numbers), at: 0)
    proxy.text = ""
    s.textDidChange()
    _ = s.perform(.switchPage(.letters), at: 0)
    type(s, "բար")
    #expect(s.suggestions.first?.lowercased() == "բարձր")
}
@MainActor @Test func noSuggestionsWhileTextIsSelected() {
    let proxy = plainField()
    let s = suggesting(proxy)
    type(s, "բար")
    proxy.selected = "x"
    s.textDidChange()
    #expect(s.suggestions == [])
    s.pickSuggestion("բարև")
    #expect(proxy.text == "x բար")
}
@MainActor @Test func capsLockSaysNothingAboutNames() {
    let proxy = plainField()
    let s = suggesting(proxy)
    _ = s.perform(.shift, at: 0)
    _ = s.perform(.shift, at: 0.1)  // caps lock
    type(s, "բարի")
    _ = s.perform(.space, at: 1)
    _ = s.perform(.shift, at: 2)  // off
    type(s, "բա")
    #expect(s.suggestions.first == "բարի")
}
@MainActor @Test func aSentenceStartSaysNothingAboutNamesEvenWithAutoCapitalsOff() {
    let settings = SharedSettings(defaults: writable())
    settings.autoCapitalization = false
    let proxy = FakeTextProxy()  // sentences field, empty: a sentence start
    let s = suggesting(proxy, settings: settings)
    s.textDidChange()
    _ = s.perform(.shift, at: 0)
    type(s, "բարի")
    #expect(proxy.text == "Բարի")
    _ = s.perform(.space, at: 1)
    type(s, "բա")
    #expect(s.suggestions.first == "բարի")
}
@MainActor @Test func aMarkAtTheEndKeepsTheLastWordForLearning() {
    let proxy = plainField()
    let s = suggesting(proxy)
    type(s, "բարձր")
    _ = s.perform(.symbol("՜"), at: 0)
    proxy.text = ""  // the app's Send button
    s.textDidChange()
    type(s, "բար")
    #expect(s.suggestions.first == "բարձր")
}
@MainActor @Test func punctuationOnThe123PageStillTakesTheTapsSpace() {
    let proxy = plainField()
    let s = suggesting(proxy)
    type(s, "բար")
    s.pickSuggestion("բարև")
    _ = s.perform(.switchPage(.numbers), at: 0)
    _ = s.perform(.symbol("."), at: 0)
    #expect(proxy.text == "x բարև.")
}
