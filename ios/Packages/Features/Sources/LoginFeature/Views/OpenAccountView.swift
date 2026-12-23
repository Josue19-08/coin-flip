import DesignSystem
import SwiftUI

/// "Open account" from the sign-in screen: not available yet (RF-16).
struct OpenAccountView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        // Centred while it fits; scrolls with large text, so nothing is cut.
        ViewThatFits(in: .vertical) {
            message
            ScrollView { message }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .safeAreaInset(edge: .bottom) {
            Button {
                dismiss()
            } label: {
                Text(LocalizedStringResource.login("open-account.back"))
            }
            .buttonStyle(SecondaryButtonStyle())
        }
        .padding(.horizontal, Spacing.large)
        .padding(.bottom, Spacing.medium)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.background.ignoresSafeArea())
        .toolbar(.visible, for: .navigationBar)
    }

    private var message: some View {
        VStack(spacing: Spacing.medium) {
            CoinFlipLogo(height: 120, showsWordmark: false, flipsOnce: true)
                .accessibilityHidden(true)
            Text(LocalizedStringResource.login("open-account.badge"))
                .font(.text(13, weight: .bold))
                .foregroundStyle(Color.accent)
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(Color.hero, in: Capsule())
            Text(LocalizedStringResource.login("open-account.title"))
                .font(.display(24, relativeTo: .title))
                .foregroundStyle(Color.ink)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            Text(LocalizedStringResource.login("open-account.message"))
                .font(.text(15))
                .foregroundStyle(Color.muted)
                .multilineTextAlignment(.center)
        }
    }
}
