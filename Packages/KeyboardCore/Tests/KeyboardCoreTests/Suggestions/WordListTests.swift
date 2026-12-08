import Foundation
import Testing

@testable import KeyboardCore

private let list = WordList(words: ["բարև", "բարի", "Երևան", "բարձր", "բար", "երեվան"])

@Test func completionsAreByFrequencyAndSkipTheTypedWord() {
    #expect(list.completions(ofFolded: "բար", limit: 3) == ["բարև", "բարի", "բարձր"])
    #expect(list.completions(ofFolded: "բարև", limit: 3) == [])
}
@Test func evAndEVMatchEachOtherAndDuplicatesKeepTheFirstSpelling() {
    #expect(list.completions(ofFolded: ArmenianWord.folded("Երեվ"), limit: 3) == ["Երևան"])
    #expect(list.count == 5)
    #expect(list.contains(folded: "երեվան"))
}
@Test func readsTheFileFormat() throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).txt")
    try "բարև\n\nբարի\n".write(to: url, atomically: true, encoding: .utf8)
    #expect(WordList(contentsOf: url)?.completions(ofFolded: "բա", limit: 3) == ["բարև", "բարի"])
}
