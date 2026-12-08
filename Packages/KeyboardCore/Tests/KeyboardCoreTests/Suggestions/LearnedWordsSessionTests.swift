import Foundation
import Testing

@testable import KeyboardCore

/// A store that accepts writes and keeps nothing, like the App Group seen from a keyboard without Full Access.
private final class UnwritableDefaults: UserDefaults {
    override func set(_ value: Any?, forKey defaultName: String) {}
}
private func writable() -> UserDefaults { UserDefaults(suiteName: "test.\(UUID().uuidString)")! }

@Test func savesAfterEveryTenFinishedWordsAndOnFlush() async {
    let settings = SharedSettings(defaults: writable())
    var s = LearnedWordsSession(settings: settings)
    for _ in 0..<9 { s.recordUse(of: "բարև", isKnown: true, startsCapitalised: nil) }
    await s.waitForSaves()
    #expect(settings.learnedWords == LearnedWords())
    s.recordUse(of: "բարև", isKnown: true, startsCapitalised: nil)
    await s.waitForSaves()
    #expect(settings.learnedWords.contains(folded: "բարեվ"))
    s.recordUse(of: "բարի", isKnown: true, startsCapitalised: nil)
    s.flush()
    await s.waitForSaves()
    #expect(settings.learnedWords.contains(folded: "բարի"))
}
@Test func unwritableStoreKeepsWordsForTheSession() {  // Full Access off
    var s = LearnedWordsSession(
        settings: SharedSettings(defaults: UnwritableDefaults(suiteName: "test.\(UUID().uuidString)")!))
    s.recordUse(of: "բարև", isKnown: true, startsCapitalised: nil)
    s.flush()
    #expect(s.current.contains(folded: "բարեվ"))
}
@Test func freshSessionNeverOverwritesStoredWords() async {
    let settings = SharedSettings(defaults: writable())
    var first = LearnedWordsSession(settings: settings)
    first.recordUse(of: "բարև", isKnown: true, startsCapitalised: nil)
    first.flush()
    var second = LearnedWordsSession(settings: settings)
    second.recordUse(of: "բարի", isKnown: true, startsCapitalised: nil)
    second.flush()
    await second.waitForSaves()
    #expect(settings.learnedWords.contains(folded: "բարեվ") && settings.learnedWords.contains(folded: "բարի"))
}
@Test func eitherSwitchOffLearnsNothingAndRememberOffClears() async {
    let settings = SharedSettings(defaults: writable())
    var s = LearnedWordsSession(settings: settings)
    s.recordUse(of: "բարև", isKnown: true, startsCapitalised: nil)
    s.flush()
    await s.waitForSaves()
    settings.rememberWords = false
    #expect(settings.learnedWords == LearnedWords())
    settings.rememberWords = true
    settings.wordSuggestions = false
    var off = LearnedWordsSession(settings: settings)
    off.recordUse(of: "բարի", isKnown: true, startsCapitalised: nil)
    off.flush()
    await off.waitForSaves()
    #expect(off.current == LearnedWords() && settings.learnedWords == LearnedWords())
}
@Test func wordSettingsDefaultToOn() {
    let settings = SharedSettings(defaults: writable())
    #expect(settings.wordSuggestions && settings.rememberWords)
}
@Test func switchTurnedOnMidSessionNeverOverwritesSavedWords() async {  // final review I-2
    let settings = SharedSettings(defaults: writable())
    var first = LearnedWordsSession(settings: settings)
    first.recordUse(of: "բարև", isKnown: true, startsCapitalised: nil)
    first.flush()
    await first.waitForSaves()
    settings.wordSuggestions = false
    var open = LearnedWordsSession(settings: settings)
    _ = open.current  // the keyboard appears while suggestions are off
    settings.wordSuggestions = true  // turned on in the app, keyboard still open (iPad)
    for _ in 0..<LearnedWordsSession.saveEvery { open.recordUse(of: "բարի", isKnown: true, startsCapitalised: nil) }
    await open.waitForSaves()
    #expect(settings.learnedWords.contains(folded: "բարեվ") && settings.learnedWords.contains(folded: "բարի"))
}
@Test func forgetInTheAppIsNotUndoneByAnOpenKeyboard() async {  // final review I-2
    let settings = SharedSettings(defaults: writable())
    var open = LearnedWordsSession(settings: settings)
    open.recordUse(of: "բարև", isKnown: true, startsCapitalised: nil)
    open.flush()
    settings.clearLearnedWords()  // "Forget learned words" in the app
    open.recordUse(of: "բարի", isKnown: true, startsCapitalised: nil)
    open.flush()
    await open.waitForSaves()
    #expect(!settings.learnedWords.contains(folded: "բարեվ"))
    #expect(!open.current.contains(folded: "բարեվ"))
}
/// A store at both capacities, with words shaped like Armenian ones.
private func fullStore() -> LearnedWords {
    let letters = Array("աբգդեզէըթժիլխծկհձղճմյնշոչպջռսվտրցւփքօֆ")
    var generator = SystemRandomNumberGenerator()
    func word() -> String {
        String((0..<Int.random(in: 4...10, using: &generator)).map { _ in letters.randomElement()! })
    }
    var words = LearnedWords()
    for _ in 0..<LearnedWords.capacity { words.recordUse(of: word(), isKnown: true, startsCapitalised: false) }
    for _ in 0..<LearnedWords.candidateCapacity { words.recordUse(of: word(), isKnown: false, startsCapitalised: nil) }
    return words
}
@Test func savingAFullStoreDoesNotHoldUpTheKeyPress() async {  // final review I-1: saves run on a key press
    let settings = SharedSettings(defaults: writable())
    let full = fullStore()
    #expect(settings.storeLearnedWords(full))
    var s = LearnedWordsSession(settings: settings)
    let loaded = s.current
    #expect(loaded == full)
    for _ in 0..<LearnedWordsSession.saveEvery - 1 { s.recordUse(of: "բարև", isKnown: true, startsCapitalised: nil) }
    let clock = ContinuousClock()
    let press = clock.measure { s.recordUse(of: "բարև", isKnown: true, startsCapitalised: nil) }  // the 10th: saves
    #expect(press < .milliseconds(2), "the saving key press took \(press)")
    await s.waitForSaves()
    #expect(settings.learnedWords.contains(folded: "բարեվ"))
}
@Test func aStoreThatCannotBeReadIsNotOverwritten() async {
    let defaults = writable()
    let unreadable = Data("from a later version".utf8)
    defaults.set(unreadable, forKey: "learnedWords")
    var s = LearnedWordsSession(settings: SharedSettings(defaults: defaults))
    for _ in 0..<LearnedWordsSession.saveEvery { s.recordUse(of: "բարև", isKnown: true, startsCapitalised: nil) }
    s.flush()
    await s.waitForSaves()
    #expect(defaults.data(forKey: "learnedWords") == unreadable)
    #expect(s.current.contains(folded: "բարեվ"))  // still learned for the session
}
