import Foundation
import Testing

@testable import KeyboardCore

/// A store that accepts writes and keeps nothing, like the App Group seen from a keyboard without Full Access.
private final class UnwritableDefaults: UserDefaults {
    override func set(_ value: Any?, forKey defaultName: String) {}
}
private func writable() -> UserDefaults { UserDefaults(suiteName: "test.\(UUID().uuidString)")! }

@Test func savesAfterEveryTenFinishedWordsAndOnFlush() {
    let settings = SharedSettings(defaults: writable())
    var s = LearnedWordsSession(settings: settings)
    for _ in 0..<9 { s.recordUse(of: "բարև", isKnown: true, startsCapitalised: nil) }
    #expect(settings.learnedWords == LearnedWords())
    s.recordUse(of: "բարև", isKnown: true, startsCapitalised: nil)
    #expect(settings.learnedWords.contains(folded: "բարեվ"))
    s.recordUse(of: "բարի", isKnown: true, startsCapitalised: nil)
    s.flush()
    #expect(settings.learnedWords.contains(folded: "բարի"))
}
@Test func unwritableStoreKeepsWordsForTheSession() {  // Full Access off
    var s = LearnedWordsSession(
        settings: SharedSettings(defaults: UnwritableDefaults(suiteName: "test.\(UUID().uuidString)")!))
    s.recordUse(of: "բարև", isKnown: true, startsCapitalised: nil)
    s.flush()
    #expect(s.current.contains(folded: "բարեվ"))
}
@Test func freshSessionNeverOverwritesStoredWords() {
    let settings = SharedSettings(defaults: writable())
    var first = LearnedWordsSession(settings: settings)
    first.recordUse(of: "բարև", isKnown: true, startsCapitalised: nil)
    first.flush()
    var second = LearnedWordsSession(settings: settings)
    second.recordUse(of: "բարի", isKnown: true, startsCapitalised: nil)
    second.flush()
    #expect(settings.learnedWords.contains(folded: "բարեվ") && settings.learnedWords.contains(folded: "բարի"))
}
@Test func eitherSwitchOffLearnsNothingAndRememberOffClears() {
    let settings = SharedSettings(defaults: writable())
    var s = LearnedWordsSession(settings: settings)
    s.recordUse(of: "բարև", isKnown: true, startsCapitalised: nil)
    s.flush()
    settings.rememberWords = false
    #expect(settings.learnedWords == LearnedWords())
    settings.rememberWords = true
    settings.wordSuggestions = false
    var off = LearnedWordsSession(settings: settings)
    off.recordUse(of: "բարի", isKnown: true, startsCapitalised: nil)
    off.flush()
    #expect(off.current == LearnedWords() && settings.learnedWords == LearnedWords())
}
@Test func wordSettingsDefaultToOn() {
    let settings = SharedSettings(defaults: writable())
    #expect(settings.wordSuggestions && settings.rememberWords)
}
