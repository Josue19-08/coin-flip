import SwiftUI

/// Main action: graphite fill. One per screen.
public struct PrimaryButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        ControlButtonBody(
            configuration: configuration,
            foreground: .onAction,
            background: .action,
            weight: .bold
        )
    }
}

/// Secondary action: soft fill, same shape as the primary one.
public struct SecondaryButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        ControlButtonBody(
            configuration: configuration,
            foreground: .ink,
            background: .soft,
            weight: .semibold
        )
    }
}

/// Destructive action (block card, sign out): red text on a light red fill.
public struct DestructiveButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        ControlButtonBody(
            configuration: configuration,
            foreground: .danger,
            background: .dangerSurface,
            weight: .semibold
        )
    }
}

/// Shared look. Being a `View` lets it read `isEnabled` from the environment,
/// which a `ButtonStyle` cannot do directly.
private struct ControlButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let foreground: Color
    let background: Color
    let weight: TextWeight

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        configuration.label
            .font(.text(16, weight: weight))
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity, minHeight: TouchTarget.control)
            .background(background, in: RoundedRectangle(cornerRadius: Radius.button))
            .opacity(isEnabled ? (configuration.isPressed ? 0.85 : 1) : 0.4)
            .contentShape(RoundedRectangle(cornerRadius: Radius.button))
    }
}

#Preview("Buttons") {
    VStack(spacing: Spacing.medium) {
        Button("Primary") {}.buttonStyle(PrimaryButtonStyle())
        Button("Secondary") {}.buttonStyle(SecondaryButtonStyle())
        Button("Destructive") {}.buttonStyle(DestructiveButtonStyle())
        Button("Disabled") {}.buttonStyle(PrimaryButtonStyle()).disabled(true)
    }
    .padding(Spacing.medium)
    .background(Color.background)
}
