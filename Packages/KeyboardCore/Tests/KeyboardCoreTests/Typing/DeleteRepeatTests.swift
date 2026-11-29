import Testing

@testable import KeyboardCore

@Test func deleteAccelerates() {
    #expect(DeleteRepeat.interval(heldFor: 0.5) == 0.1)
    #expect(DeleteRepeat.interval(heldFor: 2.5) == 0.04)
}
