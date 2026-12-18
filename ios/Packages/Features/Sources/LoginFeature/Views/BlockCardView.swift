import Core
import DesignSystem
import SwiftUI

/// "04 · Bloquear tarjeta" and its result ("05"), reached from the sign-in screen's shortcuts.
struct BlockCardView: View {
    @Bindable var model: BlockCardModel
    let onSignIn: () -> Void
    let onClose: () -> Void

    var body: some View {
        if model.isDone {
            result
        } else {
            form
        }
    }

    private var form: some View {
        Form {
            Section {
                Label {
                    Text(LocalizedStringResource.login("block.only-block"))
                } icon: {
                    Image(systemName: "lock.shield")
                }
                .font(.text(14))
            }
            Section {
                TextField(text: $model.username) {
                    Text(LocalizedStringResource.login("login.username"))
                }
                .textContentType(.username)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                TextField(text: $model.last4) {
                    Text(LocalizedStringResource.login("block.last4"))
                }
                .keyboardType(.numberPad)
                .onChange(of: model.last4) { _, value in
                    model.last4 = String(value.filter(\.isNumber).prefix(4))
                }
            } footer: {
                Text(LocalizedStringResource.login("block.footnote"))
            }
            Section {
                if let error = model.error {
                    Text(error.text).foregroundStyle(Color.danger)
                }
                Button {
                    Task { await model.send() }
                } label: {
                    if model.isSending {
                        CoinFlipLoader(size: 24, foreground: .onAction)
                    } else {
                        Text(LocalizedStringResource.login("block.submit"))
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(!model.canSend)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            } footer: {
                Text(LocalizedStringResource.login("block.no-password")).frame(maxWidth: .infinity)
            }
        }
        .navigationTitle(Text(LocalizedStringResource.login("block.title")))
    }

    /// Neutral on purpose: the same screen whether or not the data matched.
    private var result: some View {
        VStack(spacing: Spacing.medium) {
            Spacer()
            Image(systemName: "lock.fill")
                .font(.system(size: 34, weight: .semibold))
                .foregroundStyle(Color.accent)
                .frame(width: 88, height: 88)
                .background(Color.hero, in: Circle())
                .accessibilityHidden(true)
            Text(LocalizedStringResource.login("block.result.title"))
                .font(.display(22, relativeTo: .title2))
            Text(LocalizedStringResource.login("block.result.message"))
                .font(.text(15))
                .foregroundStyle(Color.muted)
                .multilineTextAlignment(.center)
            Spacer()
            Button(LocalizedStringResource.login("block.result.sign-in"), action: onSignIn)
                .buttonStyle(PrimaryButtonStyle())
            Button(LocalizedStringResource.login("block.result.home"), action: onClose)
                .buttonStyle(SecondaryButtonStyle())
        }
        .padding(Spacing.large)
        .background(Color.background.ignoresSafeArea())
        .navigationBarBackButtonHidden()
    }
}
