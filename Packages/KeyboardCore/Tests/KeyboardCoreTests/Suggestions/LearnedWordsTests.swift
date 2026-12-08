import Foundation
import Testing

@testable import KeyboardCore

@Test func unknownWordIsLearnedOnItsThirdUse() {
    var w = LearnedWords()
    w.recordUse(of: "Արամիկ", isKnown: false, startsCapitalised: true)
    w.recordUse(of: "Արամիկ", isKnown: false, startsCapitalised: true)
    #expect(w.completions(ofFolded: "արա", limit: 3) == [])
    w.recordUse(of: "Արամիկ", isKnown: false, startsCapitalised: true)
    #expect(w.completions(ofFolded: "արա", limit: 3) == ["Արամիկ"])
    #expect(w.candidateCount == 0 && w.learnedCount == 1)
}
@Test func knownWordIsLearnedOnFirstUse() {
    var w = LearnedWords()
    w.recordUse(of: "բարև", isKnown: true, startsCapitalised: nil)
    #expect(w.completions(ofFolded: "բա", limit: 3) == ["բարև"])
}
@Test func rankedByCountThenRecency() {
    var w = LearnedWords()
    for word in ["բարի", "բարև", "բարև", "բարձր"] { w.recordUse(of: word, isKnown: true, startsCapitalised: nil) }
    #expect(w.completions(ofFolded: "բար", limit: 3) == ["բարև", "բարձր", "բարի"])
}
@Test func theTypedWordItselfIsNotACompletion() {
    var w = LearnedWords()
    w.recordUse(of: "բարև", isKnown: true, startsCapitalised: nil)
    #expect(w.completions(ofFolded: "բարեվ", limit: 3) == [])
}
@Test func aLowercaseUseClearsTheNameFlagAndSentenceStartsDoNotCount() {
    var w = LearnedWords()
    w.recordUse(of: "Գարուն", isKnown: true, startsCapitalised: nil)  // at a sentence start: no information
    #expect(w.completions(ofFolded: "գա", limit: 1) == ["գարուն"])
    w.recordUse(of: "Գարուն", isKnown: true, startsCapitalised: true)
    #expect(w.completions(ofFolded: "գա", limit: 1) == ["Գարուն"])
    w.recordUse(of: "գարուն", isKnown: true, startsCapitalised: false)
    #expect(w.completions(ofFolded: "գա", limit: 1) == ["գարուն"])
}
@Test func theMostUsedSpellingWins() {
    var w = LearnedWords()
    w.recordUse(of: "Երեվան", isKnown: true, startsCapitalised: true)
    w.recordUse(of: "Երևան", isKnown: true, startsCapitalised: true)
    w.recordUse(of: "Երևան", isKnown: true, startsCapitalised: true)
    #expect(w.completions(ofFolded: "երե", limit: 3) == ["Երևան"])
}
@Test func fullStoresDropTheLeastRecentAndCandidatesNeverPushOutLearnedWords() {
    var w = LearnedWords()
    for i in 0..<LearnedWords.capacity + 1 { w.recordUse(of: "բառ\(i)", isKnown: true, startsCapitalised: nil) }
    #expect(w.learnedCount == LearnedWords.capacity && !w.contains(folded: "բառ0"))
    for i in 0..<LearnedWords.candidateCapacity + 1 {
        w.recordUse(of: "նոր\(i)", isKnown: false, startsCapitalised: nil)
    }
    #expect(w.candidateCount == LearnedWords.candidateCapacity && w.learnedCount == LearnedWords.capacity)
}
@Test func survivesARoundTripThroughItsStoredForm() {
    var w = LearnedWords()
    w.recordUse(of: "Երևան", isKnown: true, startsCapitalised: true)
    w.recordUse(of: "Երեվան", isKnown: true, startsCapitalised: nil)
    w.recordUse(of: "նոր", isKnown: false, startsCapitalised: false)
    #expect(LearnedWords(serialized: w.serialized()) == w)
    #expect(LearnedWords(serialized: Data("{}".utf8)) == nil)
    #expect(LearnedWords(serialized: Data()) == nil)
}
@Test func wordsWithTabsOrNewlinesAreNotKept() {
    var w = LearnedWords()
    w.recordUse(of: "բա\tրև", isKnown: true, startsCapitalised: nil)
    w.recordUse(of: "բա\nրև", isKnown: true, startsCapitalised: nil)
    #expect(w.learnedCount == 0)
}
@Test func allCapitalsDoNotVoteForASpelling() {
    var w = LearnedWords()
    w.recordUse(of: "երևան", isKnown: true, startsCapitalised: nil)
    for _ in 0..<3 { w.recordUse(of: "ԵՐԵՎԱՆ", isKnown: true, startsCapitalised: nil) }
    #expect(w.completions(ofFolded: "երե", limit: 1) == ["երևան"])
}
