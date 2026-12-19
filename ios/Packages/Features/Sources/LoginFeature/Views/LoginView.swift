import AppSecurity
import Core
import DesignSystem
import SwiftUI

/// Native sign-in screen (ADR-009), laid out as the `login` mockup.
struct LoginView: View {
    @Bindable var model: LoginViewModel
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dismiss) private var dismiss
    /// Which field has the keyboard; nil closes it.
    @State private var field: Field?

    private enum Field { case username, password }

    private var usernameFocus: Binding<Bool> { focus(.username) }
    private var passwordFocus: Binding<Bool> { focus(.password) }

    private func focus(_ target: Field) -> Binding<Bool> {
        Binding(
            get: { field == target },
            set: { isFocused in
                if isFocused { field = target } else if field == target { field = nil }
            }
        )
    }

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                content
                    // At least one screen tall, so the shortcuts and the ticker sit at the bottom.
                    .frame(minHeight: proxy.size.height, alignment: .top)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(alignment: .top) {

            // The light grey of the header reaches the top edge; the rest is the page colour.
            VStack(spacing: 0) {
                Color.soft.frame(height: 400)
                Color.background
            }
            .ignoresSafeArea()
        }
        // The design has no navigation bar: the back button sits in the header row.
        .toolbar(.hidden, for: .navigationBar)
        // Coming back from Settings: the user may have just set a passcode.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { model.checkDevice() }
        }
    }

    private var content: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, Spacing.large)
                .padding(.bottom, Spacing.extraLarge + Spacing.large)
                .background(Color.soft)
            VStack(spacing: Spacing.large) {
                card
                    .padding(.top, -(Spacing.extraLarge + Spacing.medium))
                Spacer(minLength: Spacing.small)
                QuickActions()
                InfoTicker()
            }
            .padding(.horizontal, Spacing.medium)
            .padding(.bottom, Spacing.medium)
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: Spacing.large) {
            HStack(spacing: Spacing.small) {
                CircleIconButton(systemImage: "chevron.left", label: .login("common.back")) { dismiss() }
                CoinFlipLogo(height: 30, flipsOnce: true)
            }
            Text(title)
                .font(.display(40, relativeTo: .largeTitle))
                .foregroundStyle(Color.ink)
                .padding(.top, Spacing.extraLarge * 2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var title: LocalizedStringResource {
        if let name = model.greetingName {
            .login("login.title.named \(name)")
        } else {
            .login("login.title")
        }
    }

    // MARK: Card

    private var card: some View {
        VStack(spacing: Spacing.medium) {
            if model.passcodeMissing {
                notice(.login("login.passcode-required"), color: .info)
            }
            CoinFlipTextField(
                .login("login.username"),
                text: $model.username,
                systemImage: "person",
                showsTitle: false,
                focus: usernameFocus
            )
            .textContentType(.username)
            .submitLabel(.next)
            .onSubmit { field = .password }
            CoinFlipTextField(
                .login("login.password"),
                text: $model.password,
                systemImage: "lock",
                isSecure: true,
                showsTitle: false,
                focus: passwordFocus
            )
            .textContentType(.password)
            .submitLabel(.go)
            .onSubmit {
                // The last field: the keyboard closes and the sign-in starts.
                field = nil
                Task { await model.submit() }
            }
            HStack {
                Button(LocalizedStringResource.login("login.forgot-username")) {}
                Spacer()
                Button(LocalizedStringResource.login("login.forgot-password")) {}
            }
            .font(.text(14, weight: .semibold))
            .foregroundStyle(Color.ink)
            if let error = model.error {
                notice(error.text, color: .danger)
            }
            HStack(spacing: Spacing.small + 4) {
                submitButton
                if model.biometricKind != .none {
                    faceIDButton
                }
            }
        }
        .padding(Spacing.medium + 2)
        .background {
            RoundedRectangle(cornerRadius: Radius.card + 4)
                .fill(Color.surface)
                .shadow(color: .black.opacity(0.08), radius: 20, y: 8)
        }
    }

    private var submitButton: some View {
        Button {
            Task { await model.submit() }
        } label: {
            Group {
                if model.isSubmitting {
                    CoinFlipLoader(size: 24, foreground: .onAction)
                } else {
                    Text(LocalizedStringResource.login("login.submit"))
                        .font(.text(17, weight: .bold))
                }
            }
            .foregroundStyle(Color.onAction)
            .frame(maxWidth: .infinity, minHeight: TouchTarget.control)
            .background(Color.action, in: RoundedRectangle(cornerRadius: Radius.button + 2))
            .opacity(model.canSubmit || model.isSubmitting ? 1 : 0.4)
        }
        .disabled(!model.canSubmit)
    }

    /// Shown only when a session is saved: opens the Face ID unlock screen.
    private var faceIDButton: some View {
        Button {
            model.useBiometrics()
        } label: {
            Image(systemName: model.biometricKind == .touchID ? "touchid" : "faceid")
                .font(.system(size: 22, weight: .medium))
                .foregroundStyle(Color.ink)
                .frame(width: TouchTarget.control, height: TouchTarget.control)
                .background(Color.soft, in: RoundedRectangle(cornerRadius: Radius.button))
        }
        .disabled(model.isSubmitting)
        .accessibilityLabel(Text(LocalizedStringResource.login("login.face-id")))
    }

    private func notice(_ text: LocalizedStringResource, color: Color) -> some View {
        Text(text)
            .font(.text(14, weight: .medium))
            .foregroundStyle(color)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The four shortcuts under the sign-in card: icons floating over the page, no boxes.
/// "Open account", "ATMs" and "Help" (RF-15, RF-16): each pushes its screen onto the sign-in stack.
private struct QuickActions: View {
    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            item("person.badge.plus", "login.quick.open-account", .openAccount)
            item("mappin.and.ellipse", "login.quick.atms", nil)
            item("headphones", "login.quick.help", .help)
        }
    }

    @ViewBuilder private func item(
        _ systemImage: String, _ key: String.LocalizationValue, _ route: LoggedOutRoute?
    ) -> some View {
        let label = VStack(spacing: Spacing.small) {
            Image(systemName: systemImage)
                .font(.system(size: 22, weight: .regular))
                .frame(height: 28)
            Text(LocalizedStringResource.login(key))
                .font(.text(13, weight: .medium))
                .multilineTextAlignment(.center)
        }
        .foregroundStyle(Color.ink)
        .frame(maxWidth: .infinity, minHeight: TouchTarget.minimum)
        if let route {
            NavigationLink(value: route) { label }
        } else {
            label
        }
    }
}
