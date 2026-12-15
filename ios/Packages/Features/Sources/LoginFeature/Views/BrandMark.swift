import DesignSystem
import SwiftUI

/// The Coin Flip wordmark with its coin. Decorative: screen readers read the name once.
struct BrandMark: View {
    var foreground: Color = .ink

    var body: some View {
        HStack(spacing: Spacing.small) {
            ZStack {
                RoundedRectangle(cornerRadius: 9)
                    .fill(foreground)
                    .frame(width: 34, height: 30)
                Ellipse()
                    .fill(Color.accent)
                    .frame(width: 20, height: 12)
                    .rotationEffect(.degrees(-18))
            }
            Text(verbatim: "coin flip")
                .font(.display(22))
                .foregroundStyle(foreground)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "Coin Flip"))
        .accessibilityAddTraits(.isHeader)
    }
}
