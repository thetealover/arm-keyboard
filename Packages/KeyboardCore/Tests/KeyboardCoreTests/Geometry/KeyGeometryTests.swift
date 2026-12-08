import CoreGraphics
import Testing

@testable import KeyboardCore

let m = KeyboardMetrics.standard(device: .phone, isLandscape: false)
let letters = TenColumnLayout().layout(for: .letters, options: .init(showsGlobe: false, showsDismiss: false))
let size = CGSize(width: 393, height: m.height(rows: 5))
var frames: [KeyFrame] { KeyGeometry.frames(for: letters, in: size, metrics: m) }

@Test func keyHeightsWithATopStripForPopups() {
    // Owner: 15% shorter than the first build, then "a little bigger" so the digit hints clear the letters.
    #expect(m.rowPitch - m.gap == 42)
    #expect(m.topMargin == 40)  // 8 pt margin + 32 pt strip
    #expect(m.height(rows: 5) == 282)
    #expect(KeyboardMetrics.standard(device: .phone, isLandscape: true).height(rows: 5) == 217)
    #expect(KeyboardMetrics.standard(device: .pad, isLandscape: false).height(rows: 5) == 332)
    #expect(KeyboardMetrics.standard(device: .pad, isLandscape: true).height(rows: 5) == 382)
}
@Test func topRowPopupAndMenuFitAboveTheKey() {  // owner: pop-ups straight above, not beside
    let sha = frames.first { $0.key.id == "letter.ծ" }!.frame  // top-right key
    let bounds = CGRect(origin: .zero, size: size)
    let p = KeyGeometry.popupFrame(size: CGSize(width: sha.width * 1.3, height: sha.height * 1.5), for: sha, in: bounds)
    #expect(abs(p.midX - min(sha.midX, bounds.maxX - p.width / 2)) < 0.01)
    #expect(p.minY == bounds.minY)
    #expect(p.maxY <= sha.minY - 8)  // pinned to the top, clear of the key
    #expect(p.height >= 28)
    #expect(bounds.contains(p))
    let cells = KeyGeometry.menuCells(count: 2, above: sha, in: bounds)
    #expect(cells.allSatisfy { $0.minY == bounds.minY && $0.maxY <= sha.minY - 8 && bounds.contains($0) })
    #expect(cells.allSatisfy { $0.height >= 28 })
}
@Test func everyKeyGetsAFrameInsideBounds() {
    #expect(frames.count == letters.rows.flatMap(\.keys).count)
    for f in frames { #expect(CGRect(origin: .zero, size: size).contains(f.frame)) }
}
@Test func framesDoNotOverlap() {
    for (i, a) in frames.enumerated() { for b in frames.dropFirst(i + 1) { #expect(!a.frame.intersects(b.frame)) } }
}
@Test func topRowHasTenEqualKeys() {
    let row = frames.filter { $0.row == 0 }
    #expect(row.count == 10)
    #expect(Set(row.map { ($0.frame.width * 100).rounded() }).count == 1)
    #expect(abs(row[0].frame.width - (393.0 / 10 - 6)) < 0.01)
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
@Test func touchInGapOrMarginGoesToNearestKey() {  // Review Focus 4
    let first = frames[0]
    #expect(KeyGeometry.nearest(to: CGPoint(x: 0, y: 0), in: frames) == first)
    let betweenRows = CGPoint(x: first.frame.midX, y: first.frame.maxY + 1)
    #expect(KeyGeometry.nearest(to: betweenRows, in: frames) == first)
    #expect(KeyGeometry.nearest(to: CGPoint(x: 9999, y: 9999), in: frames)?.key.action == .returnKey)
}
@Test func degenerateSizesProduceNoFrames() {  // Review Focus 4
    #expect(KeyGeometry.frames(for: letters, in: .zero, metrics: m).isEmpty)
    #expect(KeyGeometry.nearest(to: .zero, in: []) == nil)
}
@Test func allPagesAndOptionsLayOut() {
    for page in Page.allCases {
        for g in [false, true] {
            for d in [false, true] {
                let l = TenColumnLayout().layout(for: page, options: .init(showsGlobe: g, showsDismiss: d))
                let f = KeyGeometry.frames(for: l, in: CGSize(width: 320, height: 270), metrics: m)
                #expect(f.allSatisfy { $0.frame.width > 10 })
            }
        }
    }
}

// MARK: Long-press menus

private func noOverlaps(_ c: [CGRect]) -> Bool {
    c.indices.allSatisfy { i in c.indices.allSatisfy { j in i == j || !c[i].intersects(c[j]) } }
}
@Test func elevenItemMenuWrapsOnNarrowPhone() {  // Review Focus 3
    let bounds = CGRect(x: 0, y: 0, width: 320, height: 235)
    let cells = KeyGeometry.menuCells(count: 11, above: CGRect(x: 250, y: 190, width: 30, height: 39), in: bounds)
    #expect(cells.count == 11)
    #expect(Set(cells.map(\.minY)).count == 2)
    #expect(cells.allSatisfy { bounds.contains($0) && $0.width >= 32 })
    #expect(noOverlaps(cells))
}
@Test func shortMenuIsOneRowCentredOnKey() {
    let key = CGRect(x: 180, y: 100, width: 30, height: 39)
    let cells = KeyGeometry.menuCells(count: 2, above: key, in: CGRect(x: 0, y: 0, width: 393, height: 235))
    #expect(Set(cells.map(\.minY)).count == 1)
    #expect(abs(cells[0].union(cells[1]).midX - key.midX) < 0.01)
    #expect(cells[0].maxY <= key.minY)
}
@Test func topRowMenuStaysInsideBounds() {
    let bounds = CGRect(x: 0, y: 0, width: 393, height: 235)
    let cells = KeyGeometry.menuCells(count: 2, above: CGRect(x: 360, y: 11, width: 30, height: 39), in: bounds)
    #expect(cells.allSatisfy { bounds.contains($0) })
}
@Test func emptyMenuHasNoCells() { #expect(KeyGeometry.menuCells(count: 0, above: .zero, in: .zero).isEmpty) }

// MARK: Pop-ups and menus on the top row go beside the key, not under the finger

let phoneBounds = CGRect(x: 0, y: 0, width: 393, height: 235)
let topRightKey = CGRect(x: 360, y: 11, width: 30, height: 39)  // շ
let secondRowKey = CGRect(x: 180, y: 56, width: 30, height: 39)

@Test func popupGoesAboveWhenThereIsRoom() {
    let p = KeyGeometry.popupFrame(size: CGSize(width: 39, height: 62), for: secondRowKey, in: phoneBounds)
    #expect(abs(p.midX - secondRowKey.midX) < 0.01)
    #expect(p.minY == 0)
    #expect(phoneBounds.contains(p))
}
@Test func topRowPopupSitsBesideKeyTowardCentre() {
    let p = KeyGeometry.popupFrame(size: CGSize(width: 39, height: 62), for: topRightKey, in: phoneBounds)
    #expect(!p.intersects(topRightKey))
    #expect(phoneBounds.contains(p))
    #expect(p.maxX <= topRightKey.minX - topRightKey.width / 2)
    #expect(p.minY == phoneBounds.minY)  // up and to the left
    let left = CGRect(x: 3, y: 11, width: 30, height: 39)
    let q = KeyGeometry.popupFrame(size: CGSize(width: 39, height: 62), for: left, in: phoneBounds)
    #expect(q.minX >= left.maxX + left.width / 2)
    #expect(phoneBounds.contains(q))
    #expect(q.minY == phoneBounds.minY)
}
@Test func topRowMenuSitsBesideKeyNotOverIt() {
    let cells = KeyGeometry.menuCells(count: 2, above: topRightKey, in: phoneBounds)
    #expect(cells.count == 2)
    #expect(cells.allSatisfy { phoneBounds.contains($0) && !$0.intersects(topRightKey) })
    #expect(cells.allSatisfy { $0.maxX <= topRightKey.minX - topRightKey.width / 2 && $0.minY == phoneBounds.minY })
}

// MARK: Numbers and symbols pages use the letter keys' size (owner: same keys, spaces left between)

@Test func numberPagesKeepLetterKeySizeAndBottomRow() {
    let stretched = KeyboardMetrics(
        rowPitch: (size.height - m.topMargin - m.bottomMargin) / 4, gap: m.gap,
        topMargin: m.topMargin, bottomMargin: m.bottomMargin)
    let letterCap = frames.first { $0.key.id == "letter.է" }!.frame.size
    let letterBottom = frames.filter { $0.row == 4 }.map(\.frame)
    for page in [Page.numbers, .symbols] {
        let l = TenColumnLayout().layout(for: page, options: .init(showsGlobe: false, showsDismiss: false))
        let f = KeyGeometry.frames(for: l, in: size, metrics: stretched, maxKeyHeight: m.rowPitch - m.gap)
        for k in f where k.key.width == .unit { #expect(abs(k.frame.width - letterCap.width) < 0.01) }
        #expect(f.allSatisfy { abs($0.frame.height - letterCap.height) < 0.01 })
        #expect(f.filter { $0.row == 3 }.map(\.frame) == letterBottom)  // bottom row does not move
    }
}
// Owner: the bottom row sits where it does on the letters page. On 11 columns the letters page has no key
// beside return, so the page switch, the key after it and return must line up with the 123 and #+= pages.
@Test(arguments: [false, true])
func elevenColumnBottomRowLinesUpWithTheOtherPages(withGlobeAndDismiss: Bool) {
    let o = LayoutOptions(showsGlobe: withGlobeAndDismiss, showsDismiss: withGlobeAndDismiss)
    func bottom(_ page: Page) -> [KeyFrame] {
        let l = LetterLayout.elevenColumns.layout(for: page, options: o)
        let metrics = KeyboardMetrics(
            rowPitch: (size.height - m.topMargin - m.bottomMargin) / CGFloat(l.rows.count), gap: m.gap,
            topMargin: m.topMargin, bottomMargin: m.bottomMargin)
        let f = KeyGeometry.frames(for: l, in: size, metrics: metrics, maxKeyHeight: m.rowPitch - m.gap)
        return f.filter { $0.row == l.rows.count - 1 }
    }
    let letterRow = bottom(.letters)
    let numberRow = bottom(.numbers)
    func same(_ a: ArraySlice<KeyFrame>, _ b: ArraySlice<KeyFrame>) -> Bool {
        a.count == b.count
            && zip(a, b).allSatisfy { x, y in
                [
                    x.frame.minX - y.frame.minX, x.frame.minY - y.frame.minY, x.frame.width - y.frame.width,
                    x.frame.height - y.frame.height,
                ].allSatisfy { abs($0) < 0.01 }
            }
    }
    let lead = withGlobeAndDismiss ? 3 : 2  // page switch, [globe], emoji / `<`
    let tail = withGlobeAndDismiss ? 2 : 1  // return, [dismiss]
    for page in [Page.numbers, .symbols] {
        let row = bottom(page)
        #expect(same(letterRow.prefix(lead), row.prefix(lead)), "\(page)")
        #expect(same(letterRow.suffix(tail), row.suffix(tail)), "\(page)")
    }
}
@Test func digitKeysLineUpWithTopRowLetters() {
    let numbers = TenColumnLayout().layout(for: .numbers, options: .init(showsGlobe: false, showsDismiss: false))
    let f = KeyGeometry.frames(for: numbers, in: size, metrics: m)
    let letterTop = frames.filter { $0.row == 0 }.map(\.frame.minX)
    #expect(f.filter { $0.row == 0 }.map(\.frame.minX) == letterTop)
}

// MARK: Acceptance — every page at every real keyboard width (iPhone, iPad 11"/13" both ways, floating)

@Test(arguments: [
    (CGFloat(320), DeviceClass.phone, false), (402, .phone, false), (874, .phone, true),
    (834, .pad, false), (1210, .pad, true), (1032, .pad, false), (1376, .pad, true),
])
func everyPageFitsAtRealKeyboardWidths(width: CGFloat, device: DeviceClass, landscape: Bool) {
    let metrics = KeyboardMetrics.standard(device: device, isLandscape: landscape)
    let bounds = CGRect(x: 0, y: 0, width: width, height: metrics.height(rows: 5))
    for letterLayout in LetterLayout.allCases {
        for page in Page.allCases {
            let layout = letterLayout.layout(
                for: page, options: .init(showsGlobe: device == .phone, showsDismiss: device == .pad))
            var m = metrics
            m.rowPitch = (bounds.height - m.topMargin - m.bottomMargin) / CGFloat(layout.rows.count)
            let f = KeyGeometry.frames(
                for: layout, in: bounds.size, metrics: m, maxKeyHeight: metrics.rowPitch - metrics.gap)
            #expect(f.count == layout.rows.flatMap(\.keys).count)
            #expect(f.allSatisfy { bounds.contains($0.frame) && $0.frame.width > 10 })
            for (i, a) in f.enumerated() { for b in f.dropFirst(i + 1) { #expect(!a.frame.intersects(b.frame)) } }
        }
    }
}
@Test func threeEqualSuggestionSlotsFillTheStrip() {
    let slots = KeyGeometry.suggestionSlots(width: 402, metrics: .standard(device: .phone, isLandscape: false))
    #expect(slots.count == 3)
    #expect(slots[0].minX == 0 && slots[1].minX == 134 && slots[2].maxX == 402)
    #expect(slots.allSatisfy { $0.minY == 0 && $0.height == 32 })
}
