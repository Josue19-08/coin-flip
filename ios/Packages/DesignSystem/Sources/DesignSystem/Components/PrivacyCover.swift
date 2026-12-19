import SwiftUI

extension View {
    /// Covers the screen while the app is not active, so the snapshot iOS takes for the app
    /// switcher shows the logo instead of balances or card numbers.
    public func privacyCover() -> some View {
        modifier(PrivacyCoverModifier())
    }
}

/// The logo on the brand background: what the app switcher shows, and what sits behind the Face ID
/// prompt (the app is inactive while it is up). Same logo and place as the splash; the coin flips once.
public struct PrivacyCover: View {
    public init() {}

    public var body: some View {
        ZStack {
            Color.hero
            CoinFlipLogo(height: 56, foreground: .onHero, flipsOnce: true)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

private struct PrivacyCoverModifier: ViewModifier {
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content.overlay {
            // `.inactive` comes before `.background`, so the cover is on screen when iOS takes the
            // snapshot. No animation: a fade could still be half-transparent at that moment.
            if scenePhase != .active {
                PrivacyCover()
            }
        }
    }
}

#Preview("Privacy cover") {
    PrivacyCover()
}
