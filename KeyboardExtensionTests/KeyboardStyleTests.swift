import Testing
import UIKit

/// Owner, 2026-12-08: key colours match Apple's keyboard, sampled from the owner's dark-mode screenshot (iOS 26).
private func rgb(_ c: UIColor) -> [Int] {
    var r: CGFloat = 0
    var g: CGFloat = 0
    var b: CGFloat = 0
    var a: CGFloat = 0
    c.getRed(&r, green: &g, blue: &b, alpha: &a)
    return [r, g, b, a].map { Int(($0 * 255).rounded()) }
}

@Test func darkKeysAreAllApplesGreyWithoutShadow() {
    let dark = KeyboardStyle(isDark: true, isPad: false)
    for function in [false, true] {
        #expect(rgb(dark.keyFill(function: function, pressed: false, shiftOn: false)) == [68, 68, 68, 255])
        #expect(rgb(dark.keyFill(function: function, pressed: true, shiftOn: false)) != [68, 68, 68, 255])
    }
    #expect(rgb(dark.shadow)[3] == 0)
    #expect(rgb(dark.text) == [255, 255, 255, 255])
}
@Test func darkShiftOnKeepsTheKeyGreyWithAWhiteArrow() {
    let dark = KeyboardStyle(isDark: true, isPad: false)
    #expect(rgb(dark.keyFill(function: true, pressed: false, shiftOn: true)) == [68, 68, 68, 255])
    #expect(rgb(dark.shiftOnGlyph) == [255, 255, 255, 255])
}
@Test func lightKeysAreUnchangedUntilALightScreenshot() {
    let light = KeyboardStyle(isDark: false, isPad: false)
    #expect(rgb(light.keyFill(function: false, pressed: false, shiftOn: false)) == [255, 255, 255, 255])
    #expect(rgb(light.keyFill(function: true, pressed: false, shiftOn: false)) == [173, 181, 191, 255])
    #expect(rgb(light.keyFill(function: false, pressed: true, shiftOn: false)) == [173, 181, 191, 255])
    #expect(rgb(light.keyFill(function: true, pressed: false, shiftOn: true)) == [255, 255, 255, 255])
    #expect(rgb(light.shiftOnGlyph) == [0, 0, 0, 255])
}
@Test func cornersAreRoundedLikeApples() {
    #expect(KeyboardStyle.keyCornerRadius == 8.5)
}
