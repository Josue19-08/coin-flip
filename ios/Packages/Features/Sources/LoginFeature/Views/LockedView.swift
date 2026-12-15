import DesignSystem
import SwiftUI

/// A session from an earlier launch exists; it is resumed only after the user asks.
/// Face ID is added here by the biometrics story; for now one tap unlocks.
public struct LockedView: View {
    private let flow: SessionFlow

    public init(flow: SessionFlow) {
        self.flow = flow
    }

    public var body: some View {
        VStack(spacing: Spacing.medium) {
            CoinFlipLogo()
                .frame(maxWidth: .infinity, alignment: .leading)
            Spacer()
            Image(systemName: "lock.fill")
                .font(.system(size: 34, weight: .semibold))
                .foregroundStyle(Color.accent)
                .frame(width: 96, height: 96)
                .background(Color.hero, in: Circle())
                .accessibilityHidden(true)
            Text(LocalizedStringResource.login("locked.caption"))
                .font(.text(15))
                .foregroundStyle(Color.muted)
            Text(LocalizedStringResource.login("locked.title"))
                .font(.display(30))
                .foregroundStyle(Color.ink)
            if let error = flow.unlockError {
                Text(error.text)
                    .font(.text(14, weight: .medium))
                    .foregroundStyle(Color.danger)
            }
            Spacer()
            Button {
                Task { await flow.unlock() }
            } label: {
                if flow.isUnlocking {
                    ProgressView().tint(Color.onAction)
                } else {
                    Text(LocalizedStringResource.login("locked.unlock"))
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(flow.isUnlocking)
            Button(LocalizedStringResource.login("locked.sign-out")) {
                Task { await flow.signOut() }
            }
            .buttonStyle(SecondaryButtonStyle())
        }
        .padding(Spacing.large)
        .background(Color.background.ignoresSafeArea())
    }
}
