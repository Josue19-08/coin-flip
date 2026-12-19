import Core
import DesignSystem
import SwiftUI

/// The language button of the design ("ES"/"EN"). One tap swaps the language and the whole app
/// redraws in it, with no restart; the choice is remembered (and can also be set in Settings).
struct LanguageButton: View {
    var onDark = false
    @Environment(AppPreferences.self) private var preferences: AppPreferences?

    var body: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.2)) { preferences?.toggleLanguage() }
        } label: {
            Text(verbatim: code)
                .font(.text(15, weight: .bold))
                .foregroundStyle(onDark ? Color.onHero : Color.ink)
                .frame(minWidth: TouchTarget.minimum, minHeight: TouchTarget.minimum)
                .padding(.horizontal, onDark ? 0 : Spacing.small)
                .background(onDark ? Color.clear : Color.surface, in: Capsule())
        }
        .accessibilityLabel(Text(LocalizedStringResource.login("common.language")))
        .accessibilityValue(Text(verbatim: code))
    }

    /// The language the app is showing right now, e.g. "ES".
    private var code: String {
        preferences?.languageCode ?? String((Bundle.main.preferredLocalizations.first ?? "en").prefix(2)).uppercased()
    }
}

/// Round icon button on the light top bar (help).
struct CircleIconButton: View {
    let systemImage: String
    let label: LocalizedStringResource
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Color.ink)
                .frame(width: TouchTarget.minimum, height: TouchTarget.minimum)
                .background(Color.surface, in: Circle())
        }
        .accessibilityLabel(Text(label))
    }
}
