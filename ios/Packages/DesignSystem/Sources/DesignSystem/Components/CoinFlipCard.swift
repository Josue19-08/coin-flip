import SwiftUI

/// Rounded container. `.surface` for regular cards, `.hero` for the balance card.
public struct CoinFlipCard<Content: View>: View {
    public enum Style: Sendable {
        case surface
        case hero
    }

    private let style: Style
    private let content: Content

    public init(style: Style = .surface, @ViewBuilder content: () -> Content) {
        self.style = style
        self.content = content()
    }

    public var body: some View {
        content
            .padding(Spacing.medium)
            .frame(maxWidth: .infinity, alignment: .leading)
            .foregroundStyle(style == .hero ? Color.onHero : Color.ink)
            .background(
                style == .hero ? Color.hero : Color.surface,
                in: RoundedRectangle(cornerRadius: Radius.card)
            )
            .overlay {
                if style == .surface {
                    RoundedRectangle(cornerRadius: Radius.card)
                        .strokeBorder(Color.line, lineWidth: 1)
                }
            }
    }
}

#Preview("Cards") {
    VStack(spacing: Spacing.medium) {
        CoinFlipCard(style: .hero) {
            VStack(alignment: .leading, spacing: Spacing.small) {
                Text("Available balance").font(.text(13, weight: .medium))
                Text("1,250.40").font(.display(32)).monospacedDigit()
            }
        }
        CoinFlipCard {
            Text("Recent movements").font(.text(16, weight: .semibold))
        }
    }
    .padding(Spacing.medium)
    .background(Color.background)
}
