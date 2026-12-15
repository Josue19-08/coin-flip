import Core
import DesignSystem
import SwiftUI

/// Native sign-in screen (ADR-009), laid out as the `login` mockup.
struct LoginView: View {
    @Bindable var model: LoginViewModel
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                header
                    .padding(.horizontal, Spacing.large)
                    .padding(.bottom, Spacing.extraLarge + Spacing.large)
                    .background(Color.soft)
                VStack(spacing: Spacing.large) {
                    card
                        .padding(.top, -(Spacing.extraLarge + Spacing.medium))
                    Divider().overlay(Color.line)
                    QuickActions()
                    footnote
                }
                .padding(.horizontal, Spacing.medium)
                .padding(.bottom, Spacing.large)
            }
        }
        .scrollBounceBehavior(.basedOnSize)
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

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: Spacing.large) {
            HStack(spacing: Spacing.small) {
                CircleIconButton(systemImage: "chevron.left", label: .login("common.back")) { dismiss() }
                CoinFlipLogo(height: 30)
                Spacer()
                LanguageButton()
                CircleIconButton(systemImage: "questionmark", label: .login("common.help")) {}
            }
            Circle()
                .fill(Color.accent)
                .frame(width: 40, height: 40)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, Spacing.large)
                .accessibilityHidden(true)
            Text(LocalizedStringResource.login("login.title"))
                .font(.display(44, relativeTo: .largeTitle))
                .foregroundStyle(Color.ink)
                .padding(.top, Spacing.extraLarge)
            rate
        }
    }

    /// Sample exchange rate, as in the mockup (the footnote says it is an example).
    private var rate: some View {
        let buy = Text(LocalizedStringResource.login("login.rate.buy"))
        let sell = Text(LocalizedStringResource.login("login.rate.sell"))
        let buyPrice = Text(verbatim: "512.40").font(.text(15, weight: .bold))
        let sellPrice = Text(verbatim: "518.90").font(.text(15, weight: .bold))
        return HStack(spacing: Spacing.small) {
            Text(verbatim: "$")
                .font(.text(14, weight: .bold))
                .foregroundStyle(Color.ink)
                .frame(width: 26, height: 26)
                .background(Color.soft, in: Circle())
                .accessibilityHidden(true)
            Text(
                "\(buy) \(buyPrice) · \(sell) \(sellPrice)"
            )
            .font(.text(15))
            .foregroundStyle(Color.ink)
            .monospacedDigit()
        }
        .padding(.vertical, 6)
        .padding(.leading, 6)
        .padding(.trailing, Spacing.medium)
        .background(Color.surface, in: Capsule())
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
                showsTitle: false
            )
            .textContentType(.username)
            CoinFlipTextField(
                .login("login.password"),
                text: $model.password,
                systemImage: "lock",
                isSecure: true,
                showsTitle: false
            )
            .textContentType(.password)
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
                faceIDButton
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
            HStack {
                Text(LocalizedStringResource.login("login.submit"))
                    .font(.text(17, weight: .bold))
                Spacer()
                Group {
                    if model.isSubmitting {
                        ProgressView().tint(Color.onAccent)
                    } else {
                        Image(systemName: "arrow.right").font(.system(size: 16, weight: .bold))
                    }
                }
                .foregroundStyle(Color.onAccent)
                .frame(width: 42, height: 42)
                .background(Color.accent, in: RoundedRectangle(cornerRadius: 12))
                .accessibilityHidden(true)
            }
            .foregroundStyle(Color.onAction)
            .padding(.leading, Spacing.large - 4)
            .padding(.trailing, 6)
            .frame(maxWidth: .infinity, minHeight: TouchTarget.control)
            .background(Color.action, in: RoundedRectangle(cornerRadius: Radius.button + 2))
            .opacity(model.canSubmit || model.isSubmitting ? 1 : 0.4)
        }
        .disabled(!model.canSubmit)
    }

    /// Face ID sign-in arrives with the biometrics story; shown as in the design.
    private var faceIDButton: some View {
        Button {
        } label: {
            Image(systemName: "faceid")
                .font(.system(size: 22, weight: .medium))
                .foregroundStyle(Color.ink)
                .frame(width: TouchTarget.control, height: TouchTarget.control)
                .background(Color.soft, in: RoundedRectangle(cornerRadius: Radius.button))
        }
        .accessibilityLabel(Text(LocalizedStringResource.login("login.face-id")))
    }

    private var footnote: some View {
        Label {
            Text(LocalizedStringResource.login("login.footnote"))
        } icon: {
            Image(systemName: "checkmark.shield")
        }
        .font(.text(13))
        .foregroundStyle(Color.muted)
    }

    private func notice(_ text: LocalizedStringResource, color: Color) -> some View {
        Text(text)
            .font(.text(14, weight: .medium))
            .foregroundStyle(color)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The four shortcuts under the sign-in card. "Block card" stands out: it is urgent.
private struct QuickActions: View {
    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            item("person.badge.plus", "login.quick.open-account")
            item("mappin.and.ellipse", "login.quick.atms")
            item("exclamationmark.shield", "login.quick.block-card", highlighted: true)
            item("headphones", "login.quick.help")
        }
    }

    private func item(
        _ systemImage: String,
        _ key: String.LocalizationValue,
        highlighted: Bool = false
    ) -> some View {
        Button {
        } label: {
            VStack(spacing: Spacing.small) {
                Image(systemName: systemImage)
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(Color.ink)
                    .frame(width: 46, height: 46)
                    .background(
                        highlighted ? Color.accent.opacity(0.25) : Color.surface,
                        in: RoundedRectangle(cornerRadius: 14)
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: 14)
                            .strokeBorder(highlighted ? Color.accent : Color.line, lineWidth: 1)
                    }
                Text(LocalizedStringResource.login(key))
                    .font(.text(13, weight: .medium))
                    .foregroundStyle(Color.ink)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
        }
    }
}
