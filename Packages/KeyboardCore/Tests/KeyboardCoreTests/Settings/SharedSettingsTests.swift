import Foundation
import Testing

@testable import KeyboardCore

func temp() -> UserDefaults { UserDefaults(suiteName: "test.\(UUID().uuidString)")! }

@Test func defaultsWhenNothingStored() {
    let s = SharedSettings(defaults: temp())
    #expect(s.hapticsEnabled && s.soundEnabled && !s.onboardingCompleted)
    #expect(s.keyboardLastSeen == nil && s.fullAccessLastSeen == nil)
}
@Test func valuesRoundTripBetweenInstances() {
    let d = temp()
    SharedSettings(defaults: d).hapticsEnabled = false
    #expect(SharedSettings(defaults: d).hapticsEnabled == false)
}
@Test func unreadableStoreFallsBackToDefaults() {  // Review Focus 5
    let s = SharedSettings(defaults: nil)
    s.hapticsEnabled = false
    s.letterLayout = .elevenColumns
    s.autoCapitalization = false
    s.recordKeyboardSeen(hasFullAccess: true, at: .now)
    #expect(s.hapticsEnabled && s.soundEnabled && s.fullAccessLastSeen == nil)
    #expect(s.letterLayout == .tenColumns)
    #expect(s.autoCapitalization)
}
@Test func fullAccessRecordedOnlyWhenOn() {
    let d = temp()
    let s = SharedSettings(defaults: d)
    let t = Date(timeIntervalSince1970: 1000)
    s.recordKeyboardSeen(hasFullAccess: false, at: t)
    #expect(s.keyboardLastSeen == t && s.fullAccessLastSeen == nil)
    s.recordKeyboardSeen(hasFullAccess: true, at: t)
    #expect(s.fullAccessLastSeen == t)
}
@Test func availabilityReflectsTheStore() {
    #expect(!SharedSettings(defaults: nil).isAvailable)
    #expect(SharedSettings(defaults: temp()).isAvailable)
}
@Test func appGroupComesFromTheBundlesInfoPlist() {
    #expect(SharedSettings.appGroup == nil)  // the test runner's bundle has no AppGroupIdentifier key
    #expect(!SharedSettings().isAvailable)
}
@Test func letterLayoutDefaultsToTenColumns() {
    #expect(SharedSettings(defaults: temp()).letterLayout == .tenColumns)
}
@Test func letterLayoutRoundTrips() {
    let d = temp()
    SharedSettings(defaults: d).letterLayout = .elevenColumns
    #expect(SharedSettings(defaults: d).letterLayout == .elevenColumns)
}
@Test func unknownLetterLayoutFallsBackToTenColumns() {  // a case removed or renamed in a later version
    let d = temp()
    d.set("twelveColumns", forKey: "letterLayout")
    #expect(SharedSettings(defaults: d).letterLayout == .tenColumns)
}
@Test func autoCapitalizationIsOnByDefaultAndRoundTrips() {
    let d = temp()
    #expect(SharedSettings(defaults: d).autoCapitalization)
    SharedSettings(defaults: d).autoCapitalization = false
    #expect(!SharedSettings(defaults: d).autoCapitalization)
}
