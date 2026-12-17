import DesignSystem
import SwiftUI

/// The Settings tab until the settings feature exists (#51): sign out (the account stays
/// remembered for Face ID) or forget this iPhone (ADR-013).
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
            .buttonStyle(SecondaryButtonStyle())
            VStack(spacing: Spacing.small) {
                Button(LocalizedStringResource.login("session.forget-device")) {
                    Task { await flow.forgetDevice() }
                }
                .buttonStyle(DestructiveButtonStyle())
                Text(LocalizedStringResource.login("session.forget-device.footnote"))
                    .font(.text(13))
                    .foregroundStyle(Color.muted)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(Spacing.large)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.background.ignoresSafeArea())
        .tabItem {
            Label {
                Text(LocalizedStringResource.login("tab.settings"))
            } icon: {
                Image(systemName: "slider.horizontal.3")
            }
        }
    }
}
