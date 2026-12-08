import KeyboardCore
import Testing
import UIKit

/// Draws the real KeyboardView at each real keyboard size and page. Fails only if drawing crashes or produces
/// an empty image; when SNAPSHOT_DIR is set (TEST_RUNNER_SNAPSHOT_DIR for xcodebuild), the images are saved
/// there for a person to look at.
@MainActor
@Test(arguments: [
    ("phone-portrait", CGFloat(402), DeviceClass.phone, false), ("phone-floating", 320, .phone, false),
    ("phone-landscape", 874, .phone, true), ("ipad11-portrait", 834, .pad, false),
    ("ipad11-landscape", 1210, .pad, true), ("ipad13-portrait", 1032, .pad, false),
    ("ipad13-landscape", 1376, .pad, true),
])
func keyboardDrawsAtRealSizes(name: String, width: CGFloat, device: DeviceClass, landscape: Bool) throws {
    let metrics = KeyboardMetrics.standard(device: device, isLandscape: landscape)
    let engine = TypingEngine()
    // Every page under the default layout; the 11-column layout's letters and 123 pages too (#+= is shared,
    // which the core tests check); and the suggestion bar, with a word long enough to shrink and be cut.
    let none: [String?] = [nil, nil, nil]
    let words: [String?] = ["բարի", "բարև", "շնորհակալությունների"]
    let cases =
        Page.allCases.map { (LetterLayout.tenColumns, $0, "\($0)", none) } + [
            (LetterLayout.elevenColumns, Page.letters, "letters-11col", none),
            (LetterLayout.elevenColumns, Page.numbers, "numbers-11col", none),
            (LetterLayout.tenColumns, Page.letters, "letters-suggestions", words),
        ]
    for (letterLayout, page, label, suggestions) in cases {
        for isDark in [false, true] {
            let view = KeyboardView(frame: CGRect(x: 0, y: 0, width: width, height: metrics.height(rows: 5)))
            view.overrideUserInterfaceStyle = isDark ? .dark : .light
            let options = LayoutOptions(showsGlobe: device == .phone, showsDismiss: device == .pad)
            view.configure(
                layout: letterLayout.layout(for: page, options: options), metrics: metrics,
                labels: { engine.label(for: $0) }, shift: .off, returnLabel: nil, isDark: isDark,
                suggestions: suggestions)
            view.layoutIfNeeded()
            view.suggestionBar.layer.displayIfNeeded()  // the bar is drawn on its own layer
            let image = UIGraphicsImageRenderer(bounds: view.bounds).image { ctx in
                (isDark ? UIColor(white: 32 / 255, alpha: 1) : UIColor.systemGray5).setFill()  // dark: Apple's
                ctx.fill(view.bounds)
                view.layer.render(in: ctx.cgContext)
            }
            let png = try #require(image.pngData())
            #expect(png.count > 2_000)
            if let dir = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] {
                try png.write(
                    to: URL(fileURLWithPath: dir).appendingPathComponent("\(name)-\(label)\(isDark ? "-dark" : "").png")
                )
            }
        }
    }
}
