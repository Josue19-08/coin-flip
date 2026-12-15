import Core
import DesignSystem
import SwiftUI

/// Native sign-in screen (ADR-009).
struct LoginView: View {
    @Bindable var model: LoginViewModel
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.large) {
                CoinFlipLogo()
                Text(LocalizedStringResource.login("login.title"))
                    .font(.display(40, relativeTo: .largeTitle))
                    .foregroundStyle(Color.ink)
                    .padding(.top, Spacing.extraLarge)
                form
            }
            .padding(Spacing.large)
        }
        .background(Color.background.ignoresSafeArea())
        // Coming back from Settings: the user may have just set a passcode.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { model.checkDevice() }
        }
    }

    private var form: some View {
        VStack(spacing: Spacing.medium) {
            if model.passcodeMissing {
                notice(.login("login.passcode-required"), color: .info)
            }
            CoinFlipTextField(.login("login.username"), text: $model.username, systemImage: "person")
                .textContentType(.username)
            CoinFlipTextField(
                .login("login.password"),
                text: $model.password,
                systemImage: "lock",
                isSecure: true
            )
            .textContentType(.password)
            if let error = model.error {
                notice(error.text, color: .danger)
            }
            Button {
                Task { await model.submit() }
            } label: {
                if model.isSubmitting {
                    ProgressView().tint(Color.onAction)
                } else {
                    Text(LocalizedStringResource.login("login.submit"))
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(!model.canSubmit)
        }
        .padding(Spacing.medium)
        .background(Color.surface, in: RoundedRectangle(cornerRadius: Radius.card))
    }

    private func notice(_ text: LocalizedStringResource, color: Color) -> some View {
        Text(text)
            .font(.text(14, weight: .medium))
            .foregroundStyle(color)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isStaticText)
    }
}
