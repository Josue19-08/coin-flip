import DesignSystem
import SwiftUI

/// Shown while the app decides where to go (`AppRoute.launching`).
public struct SplashView: View {
    private let flow: SessionFlow

    public init(flow: SessionFlow) {
        self.flow = flow
    }

    public var body: some View {
        // The same logo, at the same size and place, as the system launch screen (a picture of it
        // on this background), so opening the app reads as one screen whose coin flips once.
        ZStack {
            Color.hero
            CoinFlipLogo(height: 56, foreground: .onHero, flipsOnce: true)
        }
        .ignoresSafeArea()
        .task { await flow.start(minimumDuration: .milliseconds(1400)) }
    }
}
