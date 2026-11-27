import Testing
import CoreGraphics
@testable import KeyboardCore

let m = KeyboardMetrics.standard(device: .phone, isLandscape: false)
let letters = ArmenianLayout.layout(for: .letters, options: .init(showsGlobe: false, showsDismiss: false))
let size = CGSize(width: 393, height: m.height(rows: 5))
var frames: [KeyFrame] { KeyGeometry.frames(for: letters, in: size, metrics: m) }

@Test func keysAreFifteenPercentShorter() {
    #expect(m.height(rows: 5) == 235); #expect(m.rowPitch - m.gap == 39)
    #expect(KeyboardMetrics.standard(device: .phone, isLandscape: true).height(rows: 5) == 175)
    #expect(KeyboardMetrics.standard(device: .pad, isLandscape: false).height(rows: 5) == 280)
    #expect(KeyboardMetrics.standard(device: .pad, isLandscape: true).height(rows: 5) == 330)
}
@Test func everyKeyGetsAFrameInsideBounds() {
    #expect(frames.count == letters.rows.flatMap(\.keys).count)
    for f in frames { #expect(CGRect(origin: .zero, size: size).contains(f.frame)) }
}
@Test func framesDoNotOverlap() {
    for (i, a) in frames.enumerated() { for b in frames.dropFirst(i + 1) { #expect(!a.frame.intersects(b.frame)) } }
}
@Test func topRowHasElevenEqualKeys() {
    let row = frames.filter { $0.row == 0 }; #expect(row.count == 11)
    #expect(Set(row.map { ($0.frame.width * 100).rounded() }).count == 1)
    #expect(abs(row[0].frame.width - (393.0 / 11 - 6)) < 0.01)
}
@Test func fourthRowLettersAreCentredAndUnitWidth() {
    let row = frames.filter { $0.row == 3 }
    #expect(row.first!.key.id == "shift" && row.first!.frame.minX == 3)
    #expect(row.last!.key.id == "backspace" && abs(row.last!.frame.maxX - 390) < 0.01)
    let lettersMid = (row[1].frame.minX + row[8].frame.maxX) / 2
    #expect(abs(lettersMid - 393.0 / 2) < 0.01)
}
@Test func spaceFillsRemainingWidth() {
    let row = frames.filter { $0.row == 4 }
    let total = row.reduce(0) { $0 + $1.frame.width + 6 }
    #expect(abs(total - 393) < 0.01)
}
@Test func touchInGapOrMarginGoesToNearestKey() {              // Review Focus 4
    let first = frames[0]
    #expect(KeyGeometry.nearest(to: CGPoint(x: 0, y: 0), in: frames) == first)
    let betweenRows = CGPoint(x: first.frame.midX, y: first.frame.maxY + 1)
    #expect(KeyGeometry.nearest(to: betweenRows, in: frames) == first)
    #expect(KeyGeometry.nearest(to: CGPoint(x: 9999, y: 9999), in: frames)?.key.action == .returnKey)
}
@Test func degenerateSizesProduceNoFrames() {                  // Review Focus 4
    #expect(KeyGeometry.frames(for: letters, in: .zero, metrics: m).isEmpty)
    #expect(KeyGeometry.nearest(to: .zero, in: []) == nil)
}
@Test func allPagesAndOptionsLayOut() {
    for page in Page.allCases { for g in [false, true] { for d in [false, true] {
        let l = ArmenianLayout.layout(for: page, options: .init(showsGlobe: g, showsDismiss: d))
        let f = KeyGeometry.frames(for: l, in: CGSize(width: 320, height: 270), metrics: m)
        #expect(f.allSatisfy { $0.frame.width > 10 })
    } } }
}
