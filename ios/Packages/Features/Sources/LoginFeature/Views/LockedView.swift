import DesignSystem
import SwiftUI

/// A session from an earlier launch exists; it is resumed only after Face ID (or Touch ID).
/// The prompt opens as soon as the screen shows; the button asks again after a cancel.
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
                    Label {
                        Text(unlockTitle)
                    } icon: {
                        if let unlockIcon { Image(systemName: unlockIcon) }
                    }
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
        .task { await flow.unlock() }
    }

    private var unlockTitle: LocalizedStringResource {
        switch flow.biometricKind {
        case .faceID: .login("locked.unlock-face-id")
        case .touchID: .login("locked.unlock-touch-id")
        case .none: .login("locked.unlock")
        }
    }

    private var unlockIcon: String? {
        switch flow.biometricKind {
        case .faceID: "faceid"
        case .touchID: "touchid"
        case .none: nil
        }
    }
}
