import Core
import DesignSystem
import SwiftUI

/// A session from an earlier launch exists ("02 · Desbloqueo" in the mockups).
///
/// Nothing happens on its own: the user chooses "Use Face ID" (the system prompt opens then) or
/// "Use another account", which signs out.
public struct LockedView: View {
    private let flow: SessionFlow

    public init(flow: SessionFlow) {
        self.flow = flow
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack {
                CoinFlipLogo(height: 28)
                Spacer()
                LanguageButton()
            }
            Spacer()
            avatar
            Text(LocalizedStringResource.login("locked.caption"))
                .font(.text(14))
                .foregroundStyle(Color.muted)
                .padding(.top, Spacing.large - 4)
            Text(greeting)
                .font(.display(24, relativeTo: .title))
                .foregroundStyle(Color.ink)
                .multilineTextAlignment(.center)
                .padding(.top, 6)
            Spacer()
            status
                .frame(minHeight: 44)
            VStack(spacing: Spacing.small + 4) {
                unlockButton
                Button(LocalizedStringResource.login("locked.sign-out")) {
                    Task { await flow.signOut() }
                }
                .buttonStyle(SecondaryButtonStyle())
            }
        }
        .padding(.horizontal, Spacing.large)
        .padding(.bottom, Spacing.medium)
        .background(Color.background.ignoresSafeArea())
    }

    // MARK: Pieces

    /// The user's initials in the brand colours; a lock while the name is not known yet.
    private var avatar: some View {
        Group {
            if let initials = flow.profile?.initials, !initials.isEmpty {
                Text(verbatim: initials)
                    .font(.display(24, relativeTo: .title))
            } else {
                Image(systemName: "lock.fill")
                    .font(.system(size: 26, weight: .semibold))
            }
        }
        .foregroundStyle(Color.accent)
        .frame(width: 76, height: 76)
        .background(Color.hero, in: Circle())
        .accessibilityHidden(true)
    }

    private var greeting: LocalizedStringResource {
        if let name = flow.profile?.firstName {
            .login("locked.greeting \(name)")
        } else {
            .login("locked.title")
        }
    }

    /// While the system prompt is up, a hint; after a failure, why.
    @ViewBuilder private var status: some View {
        if flow.isUnlocking, flow.biometricKind != .none {
            Text(LocalizedStringResource.login("locked.look-at-iphone"))
                .font(.text(14))
                .foregroundStyle(Color.muted)
        } else if let error = flow.unlockError {
            Text(error.text)
                .font(.text(14, weight: .medium))
                .foregroundStyle(Color.danger)
                .multilineTextAlignment(.center)
        }
    }

    private var unlockButton: some View {
        Button {
            Task { await flow.unlock() }
        } label: {
            Label {
                Text(unlockTitle)
            } icon: {
                if let unlockIcon { Image(systemName: unlockIcon) }
            }
        }
        .buttonStyle(PrimaryButtonStyle())
        .disabled(flow.isUnlocking)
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
