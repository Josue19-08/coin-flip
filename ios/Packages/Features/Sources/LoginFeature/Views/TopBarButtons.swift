import DesignSystem
import SwiftUI
import UIKit

/// The language button of the design ("ES"/"EN"). It opens the app's own language setting in iOS
/// (Settings › Coin Flip › Language), so iOS keeps the choice and the whole app follows it.
struct LanguageButton: View {
    var onDark = false
    @Environment(\.openURL) private var openURL

    var body: some View {
        Button {
            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
        } label: {
            Text(verbatim: Self.currentCode)
                .font(.text(15, weight: .bold))
                .foregroundStyle(onDark ? Color.onHero : Color.ink)
                .frame(minWidth: TouchTarget.minimum, minHeight: TouchTarget.minimum)
                .padding(.horizontal, onDark ? 0 : Spacing.small)
                .background(onDark ? Color.clear : Color.surface, in: Capsule())
        }
        .accessibilityLabel(Text(LocalizedStringResource.login("common.language")))
        .accessibilityValue(Text(verbatim: Self.currentCode))
    }

    /// The language the app is showing right now, e.g. "ES".
    private static var currentCode: String {
        let code = Bundle.main.preferredLocalizations.first ?? "en"
        return String(code.prefix(2)).uppercased()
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
