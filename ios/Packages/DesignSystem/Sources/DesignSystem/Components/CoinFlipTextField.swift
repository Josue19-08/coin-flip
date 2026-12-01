import SwiftUI

/// Labeled text field. With `isSecure` it hides the text and shows a reveal button.
public struct CoinFlipTextField: View {
    private let title: LocalizedStringResource
    private let systemImage: String?
    private let isSecure: Bool
    @Binding private var text: String
    @State private var isRevealed = false

    public init(
        _ title: LocalizedStringResource,
        text: Binding<String>,
        systemImage: String? = nil,
        isSecure: Bool = false
    ) {
        self.title = title
        self._text = text
        self.systemImage = systemImage
        self.isSecure = isSecure
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.text(12, weight: .semibold, relativeTo: .caption))
                .foregroundStyle(Color.muted)
            HStack(spacing: 10) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .foregroundStyle(Color.muted)
                        .accessibilityHidden(true)
                }
                input
                if isSecure {
                    revealButton
                }
            }
            .padding(.horizontal, Spacing.medium)
            .frame(minHeight: TouchTarget.control)
            .background(Color.surface, in: RoundedRectangle(cornerRadius: Radius.field))
            .overlay {
                RoundedRectangle(cornerRadius: Radius.field)
                    .strokeBorder(Color.line, lineWidth: 1)
            }
        }
    }

    @ViewBuilder private var input: some View {
        Group {
            if isSecure && !isRevealed {
                SecureField(text: $text) { Text(title) }
            } else {
                TextField(text: $text) { Text(title) }
            }
        }
        .font(.text(16))
        .foregroundStyle(Color.ink)
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
    }

    private var revealButton: some View {
        Button {
            isRevealed.toggle()
        } label: {
            Image(systemName: isRevealed ? "eye.slash" : "eye")
                .foregroundStyle(Color.muted)
                .frame(minWidth: TouchTarget.minimum, minHeight: TouchTarget.minimum)
        }
        .accessibilityLabel(
            Text(isRevealed ? "common.password.hide" : "common.password.show", bundle: .module)
        )
    }
}

#Preview("Fields") {
    @Previewable @State var username = "daniela.rojas"
    @Previewable @State var password = "secret"
    VStack(spacing: Spacing.medium) {
        CoinFlipTextField("Username", text: $username, systemImage: "person")
        CoinFlipTextField("Password", text: $password, systemImage: "lock", isSecure: true)
    }
    .padding(Spacing.medium)
    .background(Color.background)
}
