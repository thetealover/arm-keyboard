import Testing

@testable import KeyboardCore

@Test func returnLabels() {
    #expect(ReturnKeyLabel.text(for: .default) == nil)
    #expect(ReturnKeyLabel.text(for: .search) == "Որոնել")
    #expect(ReturnKeyLabel.text(for: .send) == "Ուղարկել")
}
