import DesignSystem
import SwiftUI

/// Stands in for the home screen until the accounts feature exists. Offers sign-out.
public struct SignedInPlaceholderView: View {
    private let flow: SessionFlow

    public init(flow: SessionFlow) {
        self.flow = flow
    }

    public var body: some View {
        VStack(spacing: Spacing.large) {
            CoinFlipLogo()
            Text(LocalizedStringResource.login("session.signed-in"))
                .font(.display(26))
                .foregroundStyle(Color.ink)
            Button(LocalizedStringResource.login("session.sign-out")) {
                Task { await flow.signOut() }
            }
            .buttonStyle(DestructiveButtonStyle())
        }
        .padding(Spacing.large)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.background.ignoresSafeArea())
    }
}
