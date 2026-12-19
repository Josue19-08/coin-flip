import SwiftUI

/// Labeled text field. With `isSecure` it hides the text and shows a reveal button.
/// `showsTitle: false` hides the caption above (the title stays as placeholder and spoken label).
public struct CoinFlipTextField: View {
    private let title: LocalizedStringResource
    private let systemImage: String?
    private let isSecure: Bool
    private let showsTitle: Bool
    @Binding private var text: String
    /// Lets a form move the keyboard from one field to the next, or close it after the last one.
    private let focus: Binding<Bool>?
    @State private var isRevealed = false
    @FocusState private var isFocused: Bool

    public init(
        _ title: LocalizedStringResource,
        text: Binding<String>,
        systemImage: String? = nil,
        isSecure: Bool = false,
        showsTitle: Bool = true,
        focus: Binding<Bool>? = nil
    ) {
        self.title = title
        self._text = text
        self.systemImage = systemImage
        self.isSecure = isSecure
        self.showsTitle = showsTitle
        self.focus = focus
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if showsTitle {
                Text(title)
                    .font(.text(12, weight: .semibold, relativeTo: .caption))
                    .foregroundStyle(Color.muted)
            }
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
                // The field being typed in gets a strong outline, as in the design.
                RoundedRectangle(cornerRadius: Radius.field)
                    .strokeBorder(isFocused ? Color.ink : Color.line, lineWidth: isFocused ? 2 : 1)
            }
            .contentShape(RoundedRectangle(cornerRadius: Radius.field))
            .onTapGesture { isFocused = true }
            .animation(.easeOut(duration: 0.15), value: isFocused)
        }
        .onChange(of: isFocused) { _, value in focus?.wrappedValue = value }
        .onChange(of: focus?.wrappedValue) { _, value in
            if let value, value != isFocused { isFocused = value }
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
        .focused($isFocused)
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
