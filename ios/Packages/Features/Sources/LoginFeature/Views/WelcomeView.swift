import DesignSystem
import SwiftUI

/// First screen without a session: the brand and the way in.
struct WelcomeView: View {
    let onSignIn: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.large) {
            HStack {
                CoinFlipLogo(height: 34, foreground: .onHero, animated: true)
                Spacer()
                LanguageButton(onDark: true)
            }
            Spacer()
            CardStack()
                .frame(maxWidth: .infinity)
            Spacer()
            // Texts never get cut: they keep their height and the card stack gives way instead.
            Text(LocalizedStringResource.login("welcome.title"))
                .font(.display(40, relativeTo: .largeTitle))
                .foregroundStyle(Color.onHero)
                .minimumScaleFactor(0.75)
                .fixedSize(horizontal: false, vertical: true)
            Text(LocalizedStringResource.login("welcome.subtitle"))
                .font(.text(17))
                .foregroundStyle(Color.onHero.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)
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
            Button(LocalizedStringResource.login("welcome.create-account")) {}
                .font(.text(16, weight: .semibold))
                .foregroundStyle(Color.onHero)
                .frame(maxWidth: .infinity, minHeight: TouchTarget.control)
                .overlay {
                    RoundedRectangle(cornerRadius: Radius.button)
                        .strokeBorder(Color.onHero.opacity(0.3), lineWidth: 1.5)
                }
        }
        .padding(Spacing.large)
        .background(Color.hero.ignoresSafeArea())
    }
}

/// Three cards fanned out, as in the design. On appear they open from a closed stack.
private struct CardStack: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var fanned = false
    @State private var scale: CGFloat = 1

    private static let cardSize = CGSize(width: 250, height: 156)

    var body: some View {
        ZStack {
            plainCard(Color.accent)
                .rotationEffect(.degrees(fanned ? -16 : -2))
                .offset(x: fanned ? -18 : 0, y: fanned ? -34 : 0)
            plainCard(Color.soft)
                .rotationEffect(.degrees(fanned ? -7 : -1))
                .offset(x: fanned ? -4 : 0, y: fanned ? -14 : 0)
            frontCard
                .rotationEffect(.degrees(fanned ? 5 : 0))
                .offset(x: fanned ? 14 : 0, y: fanned ? 12 : 0)
        }
        .frame(width: Self.cardSize.width, height: 260)
        // On short screens the stack shrinks to the space left, keeping its proportions.
        .scaleEffect(scale, anchor: .center)
        .frame(minHeight: 120, maxHeight: 260)
        .onGeometryChange(for: CGFloat.self) {
            $0.size.height
        } action: { height in
            scale = min(1, height / 260)
        }
        .accessibilityHidden(true)
        .task {
            guard !reduceMotion else {
                fanned = true
                return
            }
            withAnimation(.spring(duration: 0.9, bounce: 0.18).delay(0.25)) { fanned = true }
        }
    }

    private var frontCard: some View {
        VStack(alignment: .leading) {
            HStack(alignment: .top) {
                Text(verbatim: "coin flip")
                    .font(.display(17))
                Spacer()
                CoinFlipLogo(height: 30, showsWordmark: false)
            }
            Spacer()
            Text(verbatim: "•••• 4821")
                .font(.display(22))
                .monospacedDigit()
        }
        .foregroundStyle(Color.ink)
        .padding(Spacing.large)
        .frame(width: Self.cardSize.width, height: Self.cardSize.height)
        .background {
            // Shadow on the card shape only, so the text and logo stay crisp.
            RoundedRectangle(cornerRadius: Radius.card)
                .fill(Color.surface)
                .shadow(color: .black.opacity(0.35), radius: 18, y: 10)
        }
    }

    private func plainCard(_ color: Color) -> some View {
        RoundedRectangle(cornerRadius: Radius.card)
            .fill(color)
            .frame(width: Self.cardSize.width, height: Self.cardSize.height)
            .shadow(color: .black.opacity(0.25), radius: 12, y: 6)
    }
}

#Preview {
    WelcomeView {}
}
