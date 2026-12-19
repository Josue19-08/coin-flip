import DesignSystem
import SwiftUI

/// One row of a Settings group: an icon tile, a title, a value and, if it opens something, a chevron.
struct SettingsRow: View {
    let systemImage: String
    let title: LocalizedStringResource
    let value: Text?
    /// A dark tile with a lime icon for security, a light one for preferences.
    var emphasized = false
    var showsChevron = false

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // With accessibility text sizes the value goes under the title, so nothing breaks mid-word.
        let layout =
            dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: Spacing.small + 4))
        HStack(spacing: Spacing.small + 4) {
            Image(systemName: systemImage)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(emphasized ? Color.accent : Color.ink)
                .frame(width: 40, height: 40)
                .background(emphasized ? Color.hero : Color.soft, in: RoundedRectangle(cornerRadius: 12))
                .accessibilityHidden(true)
            layout {
                Text(title)
                    .font(.text(17))
                    .foregroundStyle(Color.ink)
                if dynamicTypeSize.isAccessibilitySize == false { Spacer(minLength: Spacing.small) }
                value?
                    .font(.text(16))
                    .foregroundStyle(Color.muted)
            }
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color.muted)
                    .accessibilityHidden(true)
            }
        }
        .frame(minHeight: 56)
        .padding(.vertical, 2)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
