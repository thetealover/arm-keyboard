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

/// Counts loads across threads.
private final class LoadCounter: @unchecked Sendable {  // guarded by lock
    private let lock = NSLock()
    private var count = 0
    func increment() { lock.withLock { count += 1 } }
    var value: Int { lock.withLock { count } }
}
@MainActor @Test func twoKeyboardsAskingWhileItLoadsShareOneLoad() async {
    let loader = WordListLoader()
    let loads = LoadCounter()
    let load: @Sendable () -> WordList = {
        loads.increment()
        Thread.sleep(forTimeInterval: 0.05)
        return WordList(words: ["բարև"])
    }
    async let first = loader.list(load)
    async let second = loader.list(load)
    let (a, b) = await (first, second)
    #expect(a.count == 1 && b.count == 1)
    #expect(loads.value == 1)
    #expect(await loader.list(load).count == 1 && loads.value == 1)
}
