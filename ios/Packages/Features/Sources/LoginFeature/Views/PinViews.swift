import AppSecurity
import Core
import DesignSystem
import SwiftUI

/// The layout shared by the PIN screens ("03 · Teclado PIN" in the mockups): title, dots,
/// message and the UIKit keypad.
struct PinLayout<Footer: View>: View {
    let title: LocalizedStringResource
    let subtitle: Text
    let input: PinInput
    let error: FeedbackMessage?
    @Environment(\.locale) private var locale
    /// The PIN is being checked or saved: the coin flips where messages go.
    var isBusy = false
    var biometricKind: BiometricKind = .none
    let onKey: (PinKey) -> Void
    @ViewBuilder var footer: Footer

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: Spacing.small) {
                Text(title)
                    .font(.display(22, relativeTo: .title2))
                    .foregroundStyle(Color.ink)
                    .accessibilityAddTraits(.isHeader)
                subtitle
                    .font(.text(14))
                    .foregroundStyle(Color.muted)
            }
            // The keypad cannot shrink, so with large text these lines do before they are cut.
            .minimumScaleFactor(0.5)
            .multilineTextAlignment(.center)
            .padding(.top, Spacing.large)
            PinDots(count: input.count, length: input.length, isError: error != nil)
                .padding(.top, Spacing.extraLarge)
            Group {
                if isBusy {
                    CoinFlipLoader(size: 24)
                } else if let error {
                    Text(error.text)
                        .font(.text(13, weight: .semibold))
                        .foregroundStyle(Color.danger)
                        .multilineTextAlignment(.center)
                }
            }
            .frame(minHeight: 40)
            .padding(.top, Spacing.small)
            Spacer(minLength: Spacing.medium)
            PinKeypad(
                biometricSymbol: biometricSymbol,
                biometricLabel: biometricLabel,
                onKey: onKey
            )
            footer
                .padding(.top, Spacing.small)
        }
        .padding(.horizontal, Spacing.large)
        .padding(.bottom, Spacing.medium)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.surface.ignoresSafeArea())
    }

    private var biometricSymbol: String? {
        switch biometricKind {
        case .faceID: "faceid"
        case .touchID: "touchid"
        case .none: nil
        }
    }

    private var biometricLabel: String? {
        switch biometricKind {
        case .faceID: LocalizedStringResource.login("pin.use-face-id").string(in: locale)
        case .touchID: LocalizedStringResource.login("pin.use-touch-id").string(in: locale)
        case .none: nil
        }
    }
}

/// Creating the PIN after the first sign-in.
public struct CreatePinView: View {
    private let model: CreatePinModel

    public init(model: CreatePinModel) {
        self.model = model
    }

    public var body: some View {
        PinLayout(
            title: model.isConfirming ? .login("pin.confirm.title") : .login("pin.create.title"),
            subtitle: Text(model.isConfirming ? .login("pin.confirm.subtitle") : .login("pin.create.subtitle")),
            input: model.input,
            error: model.error,
            isBusy: model.isSaving,
            onKey: { key in Task { await model.press(key) } },
            footer: { EmptyView() }
        )
    }
}

/// Unlocking with the PIN after Face ID did not get in.
struct PinEntryView: View {
    let flow: SessionFlow
    let model: PinUnlockModel

    var body: some View {
        PinLayout(
            title: .login("pin.enter.title"),
            subtitle: Text(LocalizedStringResource.login("pin.enter.subtitle")),
            input: model.input,
            error: model.error,
            isBusy: model.isChecking,
            biometricKind: model.biometricKind,
            onKey: { key in Task { await model.press(key) } },
            footer: {
                Button(LocalizedStringResource.login("pin.forgot")) {
                    Task { await flow.forgotPin() }
                }
                .font(.text(14, weight: .semibold))
                .foregroundStyle(Color.ink)
                .frame(minHeight: TouchTarget.minimum)
                .disabled(model.isChecking)
            }
        )
        .navigationBarBackButtonHidden()
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button(LocalizedStringResource.login("pin.cancel")) { flow.leaveUnlock() }
                    .disabled(model.isChecking)
            }
            ToolbarItem(placement: .principal) {
                Text(LocalizedStringResource.login("pin.nav-title"))
                    .font(.text(17, weight: .semibold))
            }
        }
    }
}
