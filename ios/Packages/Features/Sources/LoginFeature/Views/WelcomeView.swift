import DesignSystem
import SwiftUI

/// First screen without a session: the brand and the way in.
struct WelcomeView: View {
    let onSignIn: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.large) {
            CoinFlipLogo(height: 34, foreground: .onHero, animated: true)
            Spacer()
            CardStack()
                .frame(maxWidth: .infinity)
            Spacer()
            Text(LocalizedStringResource.login("welcome.title"))
                .font(.display(40, relativeTo: .largeTitle))
                .foregroundStyle(Color.onHero)
            Text(LocalizedStringResource.login("welcome.subtitle"))
                .font(.text(17))
                .foregroundStyle(Color.onHero.opacity(0.8))
            Button(action: onSignIn) {
                HStack(spacing: Spacing.small) {
                    Text(LocalizedStringResource.login("welcome.sign-in"))
                    Image(systemName: "arrow.right")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Color.onAccent)
                        .frame(width: 30, height: 30)
                        .background(Color.accent, in: Circle())
                        .accessibilityHidden(true)
                }
            }
            .buttonStyle(SecondaryButtonStyle())
        }
        .padding(Spacing.large)
        .background(Color.hero.ignoresSafeArea())
    }
}

/// Three tilted cards, as in the design. Pure decoration.
private struct CardStack: View {
    var body: some View {
        ZStack {
            card(Color.accent).rotationEffect(.degrees(-14)).offset(x: -6, y: -18)
            card(Color.soft).rotationEffect(.degrees(-4)).offset(y: -6)
            card(Color.surface)
                .overlay(alignment: .bottomLeading) {
                    Text(verbatim: "•••• 4821")
                        .font(.display(22))
                        .foregroundStyle(Color.ink)
                        .padding(Spacing.large)
                }
                .rotationEffect(.degrees(6))
        }
        .frame(height: 220)
        .accessibilityHidden(true)
    }

    private func card(_ color: Color) -> some View {
        RoundedRectangle(cornerRadius: Radius.card)
            .fill(color)
            .frame(width: 260, height: 160)
    }
}

#Preview {
    WelcomeView {}
}
