import Core
import DesignSystem
import SwiftUI

/// The Face ID step ("02 · Desbloqueo" in the mockups), opened from the sign-in screen.
///
/// The system prompt starts as soon as the screen shows. If it does not get in (cancelled,
/// not recognised, offline), the screen says why and offers the PIN and a way back.
struct UnlockView: View {
    let flow: SessionFlow

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                CoinFlipLogo(height: 28, flipsOnce: true)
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
            if flow.unlockAttemptFailed {
                VStack(spacing: Spacing.small + 4) {
                    if flow.hasPin {
                        Button(LocalizedStringResource.login("locked.use-pin")) { flow.showPinEntry() }
                            .buttonStyle(PrimaryButtonStyle())
                    }
                    Button(LocalizedStringResource.login("common.back")) { flow.leaveUnlock() }
                        .buttonStyle(SecondaryButtonStyle())
                }
            }
        }
        .padding(.horizontal, Spacing.large)
        .padding(.bottom, Spacing.medium)
        .background(Color.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .task { await flow.unlock() }
    }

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

    /// While Face ID and the session are on their way, the coin flips with a hint; after a
    /// failure, why.
    @ViewBuilder private var status: some View {
        if let error = flow.unlockError {
            Text(error.text)
                .font(.text(14, weight: .medium))
                .foregroundStyle(Color.danger)
                .multilineTextAlignment(.center)
        } else if !flow.unlockAttemptFailed {
            VStack(spacing: Spacing.small + 4) {
                CoinFlipLoader(size: 28)
                Text(LocalizedStringResource.login(flow.isOpeningSession ? "locked.opening" : "locked.look-at-iphone"))
                    .font(.text(14))
                    .foregroundStyle(Color.muted)
            }
        }
    }
}
