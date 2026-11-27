import Testing
@testable import KeyboardCore

@Test func pagesExist() { #expect(Page.allCases.count == 3) }
