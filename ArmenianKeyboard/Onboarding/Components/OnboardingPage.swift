import SwiftUI

/// One walkthrough step: hero, big title, subtitle, then the step's content, scrolling when it does not fit.
struct OnboardingPage<Hero: View, Title: View, Subtitle: View, Content: View>: View {
    @ViewBuilder var hero: Hero
    @ViewBuilder var title: Title
    @ViewBuilder var subtitle: Subtitle
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                hero.padding(.top, 20)
                VStack(spacing: 8) {
                    // At accessibility sizes long Armenian words would split mid-word: shrink to two lines instead.
                    title
                        .font(.largeTitle.bold())
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.5)
                        .accessibilityAddTraits(.isHeader)
                    // Wraps freely: its words are short enough not to split, and the page scrolls.
                    subtitle
                        .font(.title3)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                content.padding(.top, 6)
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 24)
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}
