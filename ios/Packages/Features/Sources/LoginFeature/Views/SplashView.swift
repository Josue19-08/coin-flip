import DesignSystem
import SwiftUI

/// Shown while the app decides where to go (`AppRoute.launching`).
public struct SplashView: View {
    private let flow: SessionFlow

    public init(flow: SessionFlow) {
        self.flow = flow
    }

    public var body: some View {
        ZStack {
            Color.hero.ignoresSafeArea()
            // The full logo, its coin flipping for as long as the app is getting ready.
            CoinFlipLoader(size: 56, foreground: .onHero, showsWordmark: true)
        }
        .task { await flow.start(minimumDuration: .milliseconds(1400)) }
    }
}
