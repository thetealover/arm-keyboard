import Testing
import Foundation
@testable import KeyboardCore

private func bases(_ c: EmojiCategory, _ v: Double = 99) -> [String] { EmojiCatalog.emoji(in: c, maxVersion: v).map(\.base) }
private func find(_ s: String, _ v: Double = 99) -> Emoji {
    EmojiCategory.allCases.flatMap { EmojiCatalog.emoji(in: $0, maxVersion: v) }.first { $0.base == s }!
}

@Test func categoriesFollowApple() {
    #expect(bases(.smileysPeople).first == "😀"); #expect(bases(.frequent).isEmpty)
    #expect(bases(.symbols).contains("❤️") && bases(.symbols).contains("💯") && !bases(.smileysPeople).contains("❤️"))
    #expect(bases(.animalsNature).contains("☀️") && !bases(.travelPlaces).contains("☀️"))
    #expect(bases(.flags).contains("🇦🇲")); #expect(!bases(.smileysPeople).contains("👍🏽"))   // tones are not separate entries
}
@Test func tonesComeFromUnicode() {
    #expect(find("👍").text(in: .medium) == "👍🏽"); #expect(find("☝️").text(in: .dark) == "☝🏿")
    #expect(find("👩‍💻").text(in: .light) == "👩🏻‍💻"); #expect(find("😀").tones == nil)
    #expect(find("😀").text(in: .dark) == "😀")
}
@Test func newerEmojiAreHiddenOnOlderIOS() {                    // Review Focus 1
    let all15 = EmojiCategory.allCases.flatMap { EmojiCatalog.emoji(in: $0, maxVersion: 15.0) }
    #expect(all15.allSatisfy { $0.version <= 15.0 }); #expect(!all15.map(\.base).contains("🙂‍↔️"))   // 15.1
    #expect(EmojiCatalog.maxEmojiVersion(iOS: .init(majorVersion: 17, minorVersion: 0, patchVersion: 0)) == 15.0)
    #expect(EmojiCatalog.maxEmojiVersion(iOS: .init(majorVersion: 17, minorVersion: 4, patchVersion: 0)) == 15.1)
    #expect(EmojiCatalog.maxEmojiVersion(iOS: .init(majorVersion: 18, minorVersion: 4, patchVersion: 0)) == 16.0)
    #expect(EmojiCatalog.maxEmojiVersion(iOS: .init(majorVersion: 26, minorVersion: 4, patchVersion: 0)) == 17.0)
}
@Test func newerTonesOfOlderEmojiAreHiddenToo() {               // 👯 is Emoji 0.6; its tones arrived in 17.0
    #expect(find("👯", 15.0).tones == nil); #expect(find("👯", 15.0).text(in: .medium) == "👯")
    #expect(find("👯", 17.0).text(in: .medium) == "👯🏽")
}
@Test func everyCategoryButFrequentHasEmojiAndTitles() {
    for c in EmojiCategory.allCases where c != .frequent { #expect(bases(c, 15.0).count > 50) }
    #expect(EmojiCategory.smileysPeople.title == "Սմայլիկներ և մարդիկ")
}
